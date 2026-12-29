import AppKit
import IslandCore
import SwiftUI

/// Connects the arbiter to the panel. The panel is only as large as what is visible,
/// so it never blocks clicks on the menu bar while collapsed.
final class IslandController {
    private let panel = IslandPanel()
    private let model = IslandModel()
    private let container = HoverView()
    private let battery = BatteryMonitor()
    private let volume = VolumeMonitor()
    private let weather = WeatherService()
    private let calendar = CalendarService()
    private let music = MusicService()
    private let agents = AgentMonitor()
    private lazy var hotKey = HotKey { [weak self] in self?.toggle() }
    private lazy var lockScreen = LockScreenController(model: model)
    private var lyricsTask: Task<Void, Never>?
    /// The song the lyrics belong to.
    private var lyricsTrackID: String?
    private var pausedAt: Date?
    private static let keepPausedFor: TimeInterval = 5 * 60
    private var arbiter = IslandArbiter()
    private var geometry: NotchGeometry?
    /// Without it macOS takes the island away with the old screen when switching to another full-screen app.
    private let space = FixedSpace(.desktop)
    private var placedDisplay: String?
    private var openTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var shrinkTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?

    init() {
        let host = IslandHostingView(rootView: IslandView(model: model))
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        panel.onSwipe = { [weak self] in self?.swiped($0) }
        panel.onKey = { [weak self] in self?.pressed($0) }
        container.addSubview(host)
        panel.contentView = container
        container.onHover = { [weak self] in self?.hoverChanged($0) }
        container.onFileDrag = { [weak self] in self?.fileDragChanged($0) }
        container.onFileDrop = { [weak self] files, zone in
            guard let self else { return }
            self.model.dropZone = nil
            switch zone {
            case .shelf:
                self.model.shelf.add(files)
                self.model.page = .shelf
            case .airDrop: self.model.shelf.airDrop(files)
            }
            self.hoverChanged(false) // Stays open while the pointer is inside.
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.placeOnScreen() }
        }
        // A click in another window ends the search and gives the keyboard back.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.model.isTyping = false
                self?.model.usesKeyboard = false
            }
        }
        placeOnScreen()

        battery.onChange = { [weak self] old, new in
            guard let self else { return }
            self.model.power = new
            if let old, let new, let notice = new.notice(after: old) { self.post(notice) }
        }
        volume.onChange = { [weak self] status, announces in
            guard let self else { return }
            self.model.volume = status
            // The media page has a volume bar of its own.
            let isShown = self.model.state == .expanded && self.model.visiblePage == .media
            if announces, !isShown, let status { self.post(status.notice) }
        }
        model.onVolume = { [weak self] in self?.volume.set($0) }
        model.onMute = { [weak self] in self?.volume.toggleMute() }
        model.onFavorite = { [weak self] in self?.music.toggleFavorite() }
        model.onHoldChange = { [weak self] in self?.holdChanged() }
        model.onMusicCommand = { [weak self] in self?.music.send($0) }
        model.onSeek = { [weak self] in self?.music.seek(to: $0) }
        music.onChange = { [weak self] in self?.musicChanged($0, $1) }
        agents.onChange = { [weak self] sessions, usage, notices in
            self?.model.agents = sessions
            self?.model.usage = usage
            notices.forEach { self?.post($0) }
        }
        model.timer.onFinish = { [weak self] in
            NSSound(named: "Glass")?.play()
            self?.post(IslandNotice(id: "timer", priority: 9, text: "หมดเวลาแล้ว", symbol: "timer", duration: .seconds(8)))
        }
        weather.onChange = { [weak self] in self?.model.weather = $0 }
        calendar.onChange = { [weak self] in if self?.model.agenda != $0 { self?.model.agenda = $0 } }
        model.onDateAppeared = { [weak self] in self?.calendar.dateAppeared() }
        Energy.shared.onChange = { [weak self] in self?.model.clipboard.pace() }
        updateFeatures()
        followLayout()
    }

    /// Resizes the window when the open island shows something else.
    private func followLayout() {
        withObservationTracking { _ = (model.layout, model.showsWings) } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.resizePanel()
                self.followLayout()
            }
        }
    }

    var isOpen: Bool { model.state == .expanded }

    /// From the shortcut or the menu. It opens pinned, because the pointer may be elsewhere, and takes the keyboard.
    func toggle() {
        guard !isOpen else { return close() }
        model.isPinned = true
        model.usesKeyboard = true
    }

    private func close() {
        model.isTyping = false
        model.isPinned = false
        arbiter.setHovering(false)
        render()
    }

    /// Keys that no control in the island used.
    private func pressed(_ key: IslandPanel.Key) {
        switch key {
        case .escape: if model.isTyping { model.isTyping = false } else { close() }
        case .left: _ = model.turnPage(by: -1)
        case .right: _ = model.turnPage(by: 1)
        }
    }

    private func swiped(_ direction: SwipeTracker.Direction) {
        guard model.turnPage(by: direction == .left ? 1 : -1) else { return }
        if UserDefaults.standard.bool(forKey: SettingsKey.haptics) { Haptics.tap() }
    }

    private func fileDragChanged(_ zone: DropZone?) {
        guard zone != model.dropZone else { return }
        let wasOver = model.dropZone != nil
        model.dropZone = zone
        if wasOver != (zone != nil) { hoverChanged(zone != nil, holdsWhilePressed: false) }
    }

    /// Pinning and typing keep the island open without the pointer.
    private func holdChanged() {
        arbiter.isPinned = model.isPinned
        arbiter.isTyping = model.isTyping
        panel.setTyping(model.isTyping || model.usesKeyboard)
        render()
    }

    /// Starts or stops features to match Settings.
    func updateFeatures() {
        Energy.shared.update()
        let display = UserDefaults.standard.string(forKey: SettingsKey.display) ?? DisplayChoice.automatic
        if display != placedDisplay { placeOnScreen() }
        if UserDefaults.standard.bool(forKey: SettingsKey.battery) { battery.start() } else { battery.stop() }
        if UserDefaults.standard.bool(forKey: SettingsKey.volume) { volume.start() } else { volume.stop() }
        if UserDefaults.standard.bool(forKey: SettingsKey.music) {
            music.use((UserDefaults.standard.string(forKey: SettingsKey.musicSource).flatMap(MusicSource.init) ?? .automatic).apps)
        } else {
            music.use([])
        }
        let tabs = Arrangement<IslandPage>(stored: UserDefaults.standard.string(forKey: SettingsKey.tabs) ?? "")
        if tabs != model.tabs { model.tabs = tabs }
        updateShowsWings()
        updateLyrics()
        model.isMusicOn = UserDefaults.standard.bool(forKey: SettingsKey.music)
        hotKey.isOn = UserDefaults.standard.bool(forKey: SettingsKey.hotKey)
        model.isFilesOn = UserDefaults.standard.bool(forKey: SettingsKey.files)
        model.isClipboardOn = UserDefaults.standard.bool(forKey: SettingsKey.clipboard)
        if model.isClipboardOn { model.clipboard.start() } else { model.clipboard.stop() }
        model.isShelfOn = UserDefaults.standard.bool(forKey: SettingsKey.shelf)
        container.acceptsFiles = model.isShelfOn
        lockScreen.isOn = UserDefaults.standard.bool(forKey: SettingsKey.lockScreen)
        model.isAgentsOn = UserDefaults.standard.bool(forKey: SettingsKey.agents)
        if model.isAgentsOn { agents.start() } else { agents.stop() }
        let city = City(stored: UserDefaults.standard.string(forKey: SettingsKey.city) ?? "")
        weather.use(city, isOn: UserDefaults.standard.bool(forKey: SettingsKey.weather))
        calendar.use(isOn: UserDefaults.standard.bool(forKey: SettingsKey.calendar))
    }

    private func musicChanged(_ track: NowPlaying?, _ artwork: NSImage?) {
        if track?.isPlaying == false { pausedAt = pausedAt ?? .now } else { pausedAt = nil }
        if model.state != .expanded, UserDefaults.standard.bool(forKey: SettingsKey.songNotice),
           let notice = track?.notice(after: model.track) { post(notice) }
        model.track = track
        if artwork !== model.artwork {
            model.artwork = artwork
            model.accent = artwork?.accent ?? .white
        }
        updateShowsPlayer()
        updateShowsWings()
        updateLyrics()
    }

    private func updateLyrics() {
        let isOn = UserDefaults.standard.bool(forKey: SettingsKey.lyrics)
        let track = isOn ? model.track : nil
        let id = track.map { $0.app.rawValue + $0.trackID }
        guard id != lyricsTrackID else { return }
        lyricsTrackID = id
        lyricsTask?.cancel()
        setLyrics([])
        guard let track, track.duration > 0 else { return }
        lyricsTask = Task { [weak self] in
            let lines = try? await LyricsService.lines(for: track)
            guard !Task.isCancelled, let self else { return }
            // Offline. Forget the song, so opening the island tries again.
            guard let lines else { return self.lyricsTrackID = nil }
            self.setLyrics(lines)
        }
    }

    private func setLyrics(_ lines: [LyricLine]) {
        guard lines != model.lyrics else { return }
        model.lyrics = lines
    }

    private func updateShowsWings() {
        let shows = model.track?.isPlaying == true && UserDefaults.standard.bool(forKey: SettingsKey.musicWings)
        if shows != model.showsMusicWings { model.showsMusicWings = shows }
    }

    private func targetFrame(in geometry: NotchGeometry) -> CGRect {
        geometry.panelFrame(for: model.state, layout: model.layout, showsWings: model.showsWings)
    }

    private func updateShowsPlayer() {
        let pausedLongAgo = pausedAt.map { Date.now.timeIntervalSince($0) > Self.keepPausedFor } ?? false
        let shows = model.track != nil && !pausedLongAgo
        guard shows != model.showsPlayer else { return }
        model.showsPlayer = shows
    }

    /// Moves the island to the display chosen in Settings.
    func placeOnScreen() {
        let chosenID = UserDefaults.standard.string(forKey: SettingsKey.display) ?? DisplayChoice.automatic
        placedDisplay = chosenID
        let target = DisplayChoice.resolve(chosenID, among: NSScreen.screens.map(\.displayInfo))
        guard let screen = NSScreen.screens.first(where: { $0.displayInfo.id == target?.id })
        else { return panel.orderOut(nil) }

        let geometry = NotchGeometry(
            screenFrame: screen.frame, safeAreaTop: screen.safeAreaInsets.top,
            leftArea: screen.auxiliaryTopLeftArea, rightArea: screen.auxiliaryTopRightArea)
        self.geometry = geometry
        model.collapsedSize = geometry.collapsedFrame.size
        panel.setFrame(targetFrame(in: geometry), display: true)
        panel.orderFrontRegardless()
        space?.add(panel)
    }

    /// Shows a short notice, or queues it behind a more important one.
    func post(_ notice: IslandNotice) {
        arbiter.post(notice)
        if model.notice == notice {
            scheduleExpiry() // Posted again unchanged, so give it its full time.
        }
        render()
    }

    /// - Parameter holdsWhilePressed: Stay open while the mouse is down, for drags that began on the island.
    private func hoverChanged(_ inside: Bool, holdsWhilePressed: Bool = true) {
        collapseTask?.cancel()
        collapseTask = nil
        openTask?.cancel()
        // A dragged file opens it at once.
        let delay = UserDefaults.standard.double(forKey: SettingsKey.openDelay)
        if inside, delay > 0, holdsWhilePressed, model.state != .expanded {
            openTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self, self.pointerIsInside else { return }
                self.arbiter.setHovering(true)
                self.render()
            }
            return
        }
        if inside {
            arbiter.setHovering(true)
            render()
            return
        }
        collapseTask = Task { [weak self] in
            // Wait a moment, and keep waiting while the pointer sits on the very top edge,
            // which AppKit can report as outside, or while dragging the time bar.
            repeat {
                try? await Task.sleep(for: .milliseconds(250))
                if Task.isCancelled { return }
            } while self?.pointerIsInside == true || (holdsWhilePressed && NSEvent.pressedMouseButtons != 0)
            self?.arbiter.setHovering(false)
            self?.render()
        }
    }

    private var pointerIsInside: Bool {
        panel.frame.insetBy(dx: 0, dy: -1).contains(NSEvent.mouseLocation)
    }

    private func render() {
        if arbiter.notice != model.notice {
            model.notice = arbiter.notice
            scheduleExpiry()
        }
        guard arbiter.state != model.state else { return }
        if arbiter.state == .expanded {
            updateShowsPlayer()
            model.page = model.showsPlayer ? .media : .home
            if model.isShelfOn { model.shelf.load() }
        }
        model.state = arbiter.state
        if !isOpen { model.usesKeyboard = false } // A closed island must never keep the keyboard.
        if model.state == .expanded {
            weather.refreshIfNeeded()
            music.refreshCurrent()
            updateLyrics()
        }
        if model.state == .expanded, UserDefaults.standard.bool(forKey: SettingsKey.haptics) {
            Haptics.tap()
        }
        resizePanel()
    }

    /// Keeps the window large enough for both sizes until the spring settles.
    private func resizePanel() {
        guard let geometry else { return }
        shrinkTask?.cancel()
        let target = targetFrame(in: geometry)
        panel.setFrame(panel.frame.union(target), display: true)
        guard panel.frame != target else { return }
        shrinkTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }
            guard let self, let current = self.geometry else { return }
            self.panel.setFrame(self.targetFrame(in: current), display: true)
        }
    }

    /// Counts down while a notice is visible, which includes beside the notch in the open island.
    private func scheduleExpiry() {
        expiryTask?.cancel()
        expiryTask = nil
        guard let notice = model.notice else { return }
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: notice.duration)
            if Task.isCancelled { return }
            self?.arbiter.dismiss(id: notice.id)
            self?.render()
        }
    }
}
