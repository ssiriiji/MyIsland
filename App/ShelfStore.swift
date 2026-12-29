import AppKit
import IslandCore

enum Undo {
    /// How long something removed can be put back.
    static let time = Duration.seconds(10)
}

/// Keeps the shelf between launches. Bookmarks follow files that are renamed or moved.
@Observable
final class ShelfStore {
    private(set) var shelf = Shelf()
    private(set) var isZipping = false
    private(set) var zipError: String?
    private(set) var missing: Set<URL> = []
    @ObservationIgnored private var bookmarks: [URL: Data] = [:]
    /// What "remove all" just took away, with the bookmarks that find it again.
    private(set) var removed: [URL] = []
    @ObservationIgnored private var removedBookmarks: [URL: Data] = [:]
    @ObservationIgnored private var forgetTask: Task<Void, Never>?
    private var isLoaded = false
    @ObservationIgnored private var lookTask: Task<Void, Never>?

    /// Loads on first use, because macOS may ask about folder access when old files are looked up.
    /// Files that can't be found stay, since their disk may only be disconnected.
    /// Looks away from the main thread, because a network disk that is gone can take long to answer.
    func load() {
        guard lookTask == nil else { return }
        lookTask = Task {
            if !isLoaded { restore(await Self.read(Self.saved)) }
            let found = await Self.look(for: shelf.files, bookmarks)
            for (old, new) in found.moved where shelf.files.contains(old) {
                shelf.move(old, to: new)
                bookmarks[new] = bookmarks.removeValue(forKey: old)
            }
            missing = found.missing.intersection(shelf.files)
            lookTask = nil
        }
    }

    private static var saved: [Data] { UserDefaults.standard.array(forKey: SettingsKey.shelfFiles) as? [Data] ?? [] }

    /// Does nothing the second time, when files were added while the old ones were still being read.
    private func restore(_ files: [(URL, Data)]) {
        guard !isLoaded else { return }
        isLoaded = true
        for (url, bookmark) in files {
            shelf.add([url])
            bookmarks[url] = bookmark
        }
    }

    @concurrent
    private nonisolated static func read(_ saved: [Data]) async -> [(URL, Data)] { resolveAll(saved) }

    private nonisolated static func resolveAll(_ saved: [Data]) -> [(URL, Data)] {
        saved.compactMap { bookmark in
            // Without its disk a bookmark can't be followed, but it still knows the path.
            (resolve(bookmark) ?? lastPath(of: bookmark)).map { ($0.standardizedFileURL, bookmark) }
        }
    }

    @concurrent
    private nonisolated static func look(for files: [URL], _ bookmarks: [URL: Data]) async -> (moved: [(URL, URL)], missing: Set<URL>) {
        var moved: [(URL, URL)] = [], missing: Set<URL> = []
        for file in files where !exists(file) {
            if let new = bookmarks[file].flatMap(resolve)?.standardizedFileURL, new != file, exists(new) {
                moved.append((file, new))
            } else {
                missing.insert(file)
            }
        }
        return (moved, missing)
    }

    /// The files that can be sent or packed now.
    var available: [URL] { shelf.files.filter { !missing.contains($0) } }

    private nonisolated static func exists(_ file: URL) -> Bool { FileManager.default.fileExists(atPath: file.path) }

    private nonisolated static func resolve(_ bookmark: Data) -> URL? {
        var isStale = false
        return try? URL(resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting], bookmarkDataIsStale: &isStale)
    }

    private nonisolated static func lastPath(of bookmark: Data) -> URL? {
        URL.resourceValues(forKeys: [.pathKey], fromBookmarkData: bookmark)?.path.map { URL(filePath: $0) }
    }

    func add(_ urls: [URL]) {
        if !isLoaded { restore(Self.resolveAll(Self.saved)) } // Or saving would drop the old ones.
        shelf.add(urls)
        save()
    }

    func remove(_ url: URL) {
        shelf.remove(url)
        save()
    }

    func removeAll() {
        guard !shelf.files.isEmpty else { return }
        removed = shelf.files + removed.filter { !shelf.files.contains($0) }
        removedBookmarks.merge(bookmarks) { $1 }
        shelf.removeAll()
        save()
        forgetTask?.cancel()
        forgetTask = Task { [weak self] in
            try? await Task.sleep(for: Undo.time)
            if !Task.isCancelled { self?.forgetRemoved() }
        }
    }

    func undoRemoveAll() {
        shelf.restore(removed)
        bookmarks.merge(removedBookmarks) { current, _ in current }
        save()
        forgetRemoved()
    }

    private func forgetRemoved() {
        forgetTask?.cancel()
        (removed, removedBookmarks) = ([], [:])
    }

    func airDrop(_ files: [URL]) {
        guard let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: files) else { return }
        NSApp.activate()
        service.perform(withItems: files)
    }

    func chooseAndAirDrop() {
        let picker = NSOpenPanel()
        picker.allowsMultipleSelection = true
        picker.canChooseDirectories = true
        picker.prompt = "ส่งด้วย AirDrop"
        NSApp.activate()
        picker.begin { [weak self] answer in
            if answer == .OK { self?.airDrop(picker.urls) }
        }
    }

    /// Packs copies of all files into a new archive in Downloads, and adds that to the shelf.
    func zip() {
        let files = available
        guard !isZipping, !files.isEmpty else { return }
        (isZipping, zipError) = (true, nil)
        let names = Shelf.uniqueNames(for: files)
        Task {
            let archive = await Self.archive(files, names: names)
            isZipping = false
            if let archive { add([archive]) } else { zipError = "บีบอัดไม่สำเร็จ ตรวจว่าไฟล์ยังอยู่และดิสก์มีที่ว่าง" }
        }
    }

    @concurrent
    private nonisolated static func archive(_ files: [URL], names: [String]) async -> URL? {
        let manager = FileManager.default
        // Links with the final names. The originals are only read.
        let staging = manager.temporaryDirectory.appending(path: "MyIsland-zip-\(UUID().uuidString)")
        defer { try? manager.removeItem(at: staging) }
        let stamp = Date.now.formatted(.verbatim("\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)).\(minute: .twoDigits).\(second: .twoDigits)",
                                                 timeZone: .current, calendar: Calendar(identifier: .gregorian)))
        let archive = URL.downloadsDirectory.appending(path: "MyIsland \(stamp).zip")
        do {
            try manager.createDirectory(at: staging, withIntermediateDirectories: true)
            for (file, name) in Swift.zip(files, names) {
                try manager.createSymbolicLink(at: staging.appending(path: name), withDestinationURL: file)
            }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
            // -H follows only the links made above, not ones inside folders.
            process.arguments = ["-a", "-H", "-cf", archive.path, "-C", staging.path] + names.map { "./" + $0 }
            process.environment = ["LC_ALL": "en_US.UTF-8"] // Keeps Thai names readable.
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                try? manager.removeItem(at: archive) // Only the unfinished archive made here.
                return nil
            }
            return archive
        } catch { return nil }
    }

    private func save() {
        // A missing file keeps the bookmark it had.
        bookmarks = Dictionary(uniqueKeysWithValues: shelf.files.compactMap { file in
            ((try? file.bookmarkData()) ?? bookmarks[file]).map { (file, $0) }
        })
        UserDefaults.standard.set(shelf.files.compactMap { bookmarks[$0] }, forKey: SettingsKey.shelfFiles)
    }
}
