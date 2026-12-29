import IslandCore
import SwiftUI

enum IslandPage: String, CaseIterable {
    case media, home, files, shelf, clipboard, agents, timer, mirror

    var title: String {
        switch self {
        case .media: "สื่อ"
        case .home: "หน้าหลัก"
        case .files: "ไฟล์"
        case .shelf: "พักไฟล์"
        case .clipboard: "คลิปบอร์ด"
        case .agents: "AI"
        case .timer: "จับเวลา"
        case .mirror: "กระจก"
        }
    }

    var symbol: String {
        switch self {
        case .media: "play"
        case .home: "house"
        case .files: "folder"
        case .shelf: "tray"
        case .clipboard: "clipboard"
        case .agents: "terminal"
        case .timer: "timer"
        case .mirror: "web.camera"
        }
    }
}

extension IslandPage {
    /// Opened with an icon on the right instead of a named tab.
    var hasIcon: Bool { self == .timer || self == .mirror }
}

/// What sits beside the notch while the island is closed.
enum Wing: Equatable {
    case agent(AgentSession)
    case recording(since: Date)
    case timer(end: Date)
    case music
    case microphone
}

/// Where a file dragged over the island would go.
enum DropZone {
    case shelf, airDrop
}

@Observable
final class IslandModel {
    var state = IslandState.collapsed
    /// Shown beside the notch while the island is open.
    var notice: IslandNotice?
    var collapsedSize = NotchGeometry.fallbackSize
    var page = IslandPage.home
    /// The order of the tabs and which are hidden.
    var tabs = Arrangement<IslandPage>()
    let shelf = ShelfStore()
    var files = FilesStore()
    var clipboard = ClipboardStore()
    let timer = TimerStore()
    let keepAwake = KeepAwake()
    var isMusicOn = false
    var isFilesOn = false
    var isShelfOn = false
    var isClipboardOn = false
    var isAgentsOn = false
    var agents: [AgentSession] = [] { didSet { pets.update(agents.map(\.id)) } }
    private(set) var pets = PetHouse()
    var usage = AgentUsage.Summary()
    /// Set while a file from another app is dragged over the island.
    var dropZone: DropZone?
    /// Nil when there is no battery or the feature is off.
    var power: PowerStatus?
    /// Nil until it is known, or when the feature is off.
    var weather: Weather?
    /// Nil until it is known, without permission, or when the feature is off.
    var agenda: Agenda?
    /// Nil when the output has no volume of its own or the feature is off.
    var volume: VolumeStatus?
    /// When the screen began to be recorded or shared.
    var recordingSince: Date?
    var isMicrophoneUsed = false
    var track: NowPlaying?
    var artwork: NSImage?
    var accent = RGB.white
    /// The album art fills the lock screen.
    var showsFullArt = false
    /// The full art opens up around the password field, after a key was pressed.
    var showsPasswordField = false
    /// Empty when the song has none or the feature is off.
    var lyrics: [LyricLine] = []
    /// The lyrics button on the media page.
    var showsLyrics = UserDefaults.standard.bool(forKey: SettingsKey.showsLyrics) {
        didSet { UserDefaults.standard.set(showsLyrics, forKey: SettingsKey.showsLyrics) }
    }
    /// Album art and sound bars beside the notch while collapsed.
    var showsMusicWings = false
    /// A song paused for a while gives its place back to the clock.
    var showsPlayer = false

    /// Stays open when the pointer leaves.
    var isPinned = false { didSet { if isPinned != oldValue { onHoldChange() } } }
    /// A search field has the keyboard.
    var isTyping = false { didSet { if isTyping != oldValue { onHoldChange() } } }

    /// Opened with a shortcut or the menu, so the keys go to the island until it closes or another window is clicked.
    var usesKeyboard = false { didSet { if usesKeyboard != oldValue { onHoldChange() } } }

    @ObservationIgnored var onHoldChange: () -> Void = {}
    @ObservationIgnored var onDateAppeared: () -> Void = {}
    @ObservationIgnored var onMusicCommand: (MusicScripts.Command) -> Void = { _ in }
    @ObservationIgnored var onSeek: (TimeInterval) -> Void = { _ in }
    @ObservationIgnored var onFavorite: () -> Void = {}
    @ObservationIgnored var onShuffle: () -> Void = {}
    @ObservationIgnored var onVolume: (Double) -> Void = { _ in }
    @ObservationIgnored var onMute: () -> Void = {}

    /// The most important thing beside the notch.
    var wing: Wing? {
        let agent = agents.first.flatMap { $0.status == .done ? nil : $0 }
        if let agent, agent.status == .waiting { return .agent(agent) }
        if let recordingSince { return .recording(since: recordingSince) }
        if let end = timer.countdown.endsAt { return .timer(end: end) }
        if showsMusicWings { return .music }
        if let agent { return .agent(agent) }
        return isMicrophoneUsed ? .microphone : nil
    }

    var showsWings: Bool { wing != nil }

    /// The named tabs.
    var pages: [IslandPage] {
        tabs.items.filter { page in
            guard page == .home || tabs.shows(page) else { return false } // Home is where a missing page falls back to.
            return switch page {
            case .media: isMusicOn
            case .home: true
            case .files: isFilesOn
            case .shelf: isShelfOn
            case .timer, .mirror: false
            case .clipboard: isClipboardOn
            case .agents: isAgentsOn
            }
        }
    }

    /// The page to show, even when the chosen one was just turned off.
    var visiblePage: IslandPage { page.hasIcon || pages.contains(page) ? page : .home }

    var layout: ExpandedLayout {
        switch visiblePage {
        case .home: track == nil || !showsPlayer ? .home : .homeWithMusic
        case .media: track == nil ? .noMedia : lyrics.isEmpty || !showsLyrics ? .media : .mediaWithLyrics
        case .files: .files
        case .shelf: .shelf
        case .clipboard: .clipboard
        case .agents: agents.isEmpty ? .agentsIdle : .agents
        case .timer: .timer
        case .mirror: .mirror
        }
    }

    /// The whole open island, with the notch.
    var expandedSize: CGSize { layout.size(notchHeight: collapsedSize.height) }

    /// Moves to the tab beside the current one.
    func turnPage(by step: Int) -> Bool {
        guard state == .expanded, !isTyping, let index = pages.firstIndex(of: visiblePage),
              pages.indices.contains(index + step) else { return false }
        page = pages[index + step]
        return true
    }
}
