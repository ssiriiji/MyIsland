import AppKit
import IslandCore

/// Remembers what was copied. History stays in memory, and only pinned items are written to disk.
@Observable
final class ClipboardStore {
    enum Access { case allowed, needsPermission }

    private(set) var history = ClipboardHistory()
    private(set) var access = Access.allowed
    var isPaused = false {
        didSet {
            guard isPaused != oldValue, isOn else { return }
            if isPaused { timer?.invalidate() } else { watch() }
        }
    }

    private nonisolated static let file = URL.applicationSupportDirectory.appending(path: "MyIsland/PinnedClipboard.json")
    private static let largestImage = 20_000_000
    private static let largestRawImage = 120_000_000
    @ObservationIgnored private var isOn = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastChange = 0
    /// Goes up when the history is emptied, so a picture still being packed isn't added afterwards.
    @ObservationIgnored private var generation = 0
    /// What was just cleared. It is kept only for a moment, so it can be put back.
    private(set) var cleared: [ClipboardItem] = []
    @ObservationIgnored private var forgetTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    func start() {
        guard !isOn else { return }
        isOn = true
        let saved = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode([ClipboardItem].self, from: $0) }
        history = ClipboardHistory(pinned: saved ?? [])
        watch()
        checkAccess()
    }

    private func watch() {
        lastChange = NSPasteboard.general.changeCount // Skips what was copied while it was off or paused.
        pace()
    }

    /// Starts the checks again at the speed for the power mode.
    func pace() {
        guard isOn, !isPaused else { return }
        timer?.invalidate()
        // macOS doesn't announce copies. Comparing one number is cheap, and doesn't read the contents.
        let timer = Timer(timeInterval: Energy.shared.isSaving ? 3 : 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = timer.timeInterval / 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Forgets the history. Pinned items stay on disk for when it is turned on again.
    func stop() {
        guard isOn else { return }
        isOn = false
        timer?.invalidate()
        timer = nil
        generation += 1
        history = ClipboardHistory()
        forgetCleared()
        isPaused = false
    }

    func checkAccess() {
        // Before the first question macOS reports `default`, and reading is what makes it ask.
        // On `ask` it would ask again at every copy, so nothing is read then.
        switch NSPasteboard.general.accessBehavior {
        case .ask, .alwaysDeny: access = .needsPermission
        default: access = .allowed
        }
    }

    func copy(_ item: ClipboardItem) {
        let board = NSPasteboard.general
        board.clearContents()
        switch item.content {
        case .text(let text): board.setString(text, forType: .string)
        case .image(let data): board.setData(data, forType: Self.isPNG(data) ? .png : .tiff)
        case .files(let urls): board.writeObjects(urls as [NSURL])
        }
        lastChange = board.changeCount
        history.add(item.content, at: .now)
    }

    func togglePin(_ item: ClipboardItem) {
        history.togglePin(item.id)
        save()
    }

    func remove(_ item: ClipboardItem) {
        history.remove(item.id)
        if item.isPinned { save() }
    }

    func clear() {
        generation += 1
        let removed = history.clear()
        guard !removed.isEmpty else { return }
        cleared += removed
        forgetTask?.cancel()
        forgetTask = Task { [weak self] in
            try? await Task.sleep(for: Undo.time)
            if !Task.isCancelled { self?.forgetCleared() }
        }
    }

    func undoClear() {
        history.restore(cleared)
        forgetCleared()
    }

    private func forgetCleared() {
        forgetTask?.cancel()
        cleared = []
    }

    private func check() {
        let board = NSPasteboard.general
        guard !isPaused, board.changeCount != lastChange else { return }
        lastChange = board.changeCount
        checkAccess()
        let types = board.types ?? []
        guard access == .allowed, ClipboardHistory.privateTypes.isDisjoint(with: types.map(\.rawValue)) else { return }
        switch Self.read(board, types) {
        case .image(let data) where !Self.isPNG(data):
            // Uncompressed pictures are many times larger.
            Task { [generation] in
                guard let png = await Self.pack(data), generation == self.generation else { return }
                history.add(.image(png), at: .now)
            }
        case let content?: history.add(content, at: .now)
        case nil: break
        }
        checkAccess() // The answer to the first question.
    }

    private static func read(_ board: NSPasteboard, _ types: [NSPasteboard.PasteboardType]) -> ClipboardItem.Content? {
        if types.contains(.fileURL) {
            let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
            return urls.isEmpty ? nil : .files(urls)
        }
        let text = types.contains(.string) ? board.string(forType: .string) : nil
        if ClipboardHistory.prefersImage(over: text), let type = [NSPasteboard.PasteboardType.png, .tiff].first(where: types.contains),
           let data = board.data(forType: type), data.count <= (type == .png ? largestImage : largestRawImage) {
            return .image(data)
        }
        return text.map { .text($0) }
    }

    private static func isPNG(_ data: Data) -> Bool { data.starts(with: [0x89, 0x50, 0x4E, 0x47]) }

    @concurrent
    private nonisolated static func pack(_ tiff: Data) async -> Data? {
        guard let source = CGImageSourceCreateWithData(tiff as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        guard CGImageDestinationFinalize(target), output.length <= 20_000_000 else { return nil }
        return output as Data
    }

    /// One write after another, so an older one can't replace a newer one.
    private func save() {
        saveTask = Task { [pinned = history.pinned, previous = saveTask] in
            await previous?.value
            await Self.write(pinned)
        }
    }

    /// Only this user can read the file.
    @concurrent
    private nonisolated static func write(_ pinned: [ClipboardItem]) async {
        let files = FileManager.default
        try? files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(pinned) else { return }
        if !files.fileExists(atPath: file.path) {
            files.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600])
        }
        try? data.write(to: file, options: .atomic)
        try? files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }

    #if DEBUG
    static func sample(_ contents: [ClipboardItem.Content]) -> ClipboardStore {
        let store = ClipboardStore()
        contents.forEach { store.history.add($0, at: .now) }
        store.history.togglePin(store.history.items[0].id)
        return store
    }
    #endif
}
