import IslandCore
import ServiceManagement
import SwiftUI

enum SettingsKey {
    static let display = "displayID"
    static let roundsCorners = "roundsCorners"
    static let haptics = "haptics"
    /// Seconds the pointer rests on the notch, 0 to open at once at its upper half, or a negative number to open with a click.
    static let openAfter = "openAfter"
    static let pets = "pets"
    static let battery = "battery"
    static let volume = "volume"
    static let weather = "weather"
    static let mirror = "mirror"
    static let mediaKeys = "mediaKeys"
    static let microphone = "microphone"
    static let recording = "recording"
    static let captureNotice = "captureNotice"
    static let calendar = "calendar"
    static let music = "music"
    static let musicWings = "musicWings"
    static let lyrics = "lyrics"
    static let songNotice = "songNotice"
    static let hotKey = "hotKey"
    static let showsLyrics = "showsLyrics"
    static let files = "files"
    static let shelf = "shelf"
    static let clipboard = "clipboard"
    static let agents = "agents"
    static let theme = "theme"
    static let powerMode = "powerMode"
    static let lockScreen = "lockScreen"
    static let shelfFiles = "shelfFiles"
    static let city = "weatherCity"
    static let tabs = "tabs"
    static let tabNames = "tabNames"
    static let homeTiles = "homeTiles"
    static let glassShade = "glassShade"
    static let accent = "accent"
    static let musicSource = "musicSource"
    static let coverGlow = "coverGlow"
    static let settingsPage = "settingsPage"
    static let spotifyClientID = "spotifyClientID"
    static let spotifyConnected = "spotifyConnected"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [roundsCorners: true, haptics: true, battery: true, volume: true, weather: true, mirror: true, microphone: true, recording: true, captureNotice: true, calendar: true, music: true, musicWings: true, songNotice: true, showsLyrics: true, tabNames: true, files: true, shelf: true, agents: true, pets: true, openAfter: 0.0])
    }
}

extension NSScreen {
    var displayInfo: DisplayInfo {
        let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
        let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue()
        let id = uuid.flatMap { CFUUIDCreateString(nil, $0) as String? } ?? String(number)
        return DisplayInfo(id: id, name: localizedName, hasNotch: safeAreaInsets.top > 0)
    }
}

enum SettingsPage: String, CaseIterable, Identifiable {
    case general, appearance, layout, music, files, clipboard, power, weather, agents, lockScreen, about

    var id: Self { self }

    var title: String {
        switch self {
        case .general: "ทั่วไป"
        case .appearance: "หน้าตา"
        case .layout: "แท็บและหน้าหลัก"
        case .music: "เพลง"
        case .files: "ไฟล์"
        case .clipboard: "คลิปบอร์ด"
        case .power: "แจ้งเตือนและพลังงาน"
        case .weather: "สภาพอากาศ"
        case .agents: "AI"
        case .lockScreen: "หน้าล็อกจอ"
        case .about: "เกี่ยวกับ"
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .appearance: "paintbrush.fill"
        case .layout: "rectangle.3.group.fill"
        case .music: "music.note"
        case .files: "folder.fill"
        case .clipboard: "clipboard.fill"
        case .power: "bell.badge.fill"
        case .weather: "cloud.sun.fill"
        case .agents: "terminal.fill"
        case .lockScreen: "lock.fill"
        case .about: "info.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .general, .agents, .about: .gray
        case .appearance: .indigo
        case .layout: .blue
        case .music: .pink
        case .files: .teal
        case .clipboard: .brown
        case .power: .green
        case .weather: .cyan
        case .lockScreen: .black
        }
    }

    /// Other words for what is on the page, for the search field.
    private var keywords: String {
        switch self {
        case .general: "จอ รอยบาก trackpad สั่น ชี้ค้าง คลิก เปิดเกาะ บัง คีย์ลัด option space ล็อกอิน เปิดอัตโนมัติ"
        case .appearance: "ธีม กระจก โปร่ง liquid glass นีออน ดำ สว่าง สีเน้น มุมจอ"
        case .layout: "แท็บ ชื่อแท็บ เรียง ซ่อน กระจก กล้อง แผ่น หน้าหลัก วันที่"
        case .music: "สื่อ apple music spotify ถูกใจ หัวใจ like client id เนื้อเพลง ปก นีออน แสง เรือง"
        case .files: "ดาวน์โหลด ภาพแคป พักไฟล์ airdrop zip"
        case .clipboard: "คัดลอก ประวัติ ปักหมุด clipboard"
        case .power: "ประหยัดพลังงาน ชาร์จ แบตเตอรี่ ระดับเสียง ความสว่าง แสง ไมค์ อัดหน้าจอ แคป battery volume brightness"
        case .weather: "อากาศ จังหวัด เมือง อุณหภูมิ weather"
        case .agents: "claude code codex โควตา สัตว์เลี้ยง pet"
        case .lockScreen: "ล็อก lock screen ปกเพลง"
        case .about: "เวอร์ชัน ความเป็นส่วนตัว ข้อมูล"
        }
    }

    func matches(_ search: String) -> Bool {
        let search = search.trimmingCharacters(in: .whitespaces)
        return search.isEmpty || (title + " " + keywords).localizedStandardContains(search)
    }
}

/// Pages in a sidebar, like System Settings.
struct SettingsView: View {
    @State private var page: SettingsPage?
    @State private var search = ""

    /// Opens at the page that was used last.
    init(page: SettingsPage? = nil) {
        let last = UserDefaults.standard.string(forKey: SettingsKey.settingsPage).flatMap(SettingsPage.init)
        _page = State(initialValue: page ?? last ?? .general)
    }

    var body: some View {
        let pages = SettingsPage.allCases.filter { $0.matches(search) }
        NavigationSplitView {
            List(pages, selection: $page) { page in
                SettingsLabel(page.title, page.symbol, page.color).tag(page)
            }
            .overlay { if pages.isEmpty { Text("ไม่พบการตั้งค่า").foregroundStyle(.secondary) } }
            .searchable(text: $search, placement: .sidebar, prompt: "ค้นหา")
            .toolbar(removing: .sidebarToggle)
            .frame(minWidth: 205)
            .navigationSplitViewColumnWidth(min: 205, ideal: 205, max: 205)
        } detail: {
            Form { content }
                .formStyle(.grouped)
                .navigationTitle((page ?? .general).title)
        }
        .frame(width: 760, height: 580)
        .onChange(of: page) { if let page { UserDefaults.standard.set(page.rawValue, forKey: SettingsKey.settingsPage) } }
        // The first match shows at once.
        .onChange(of: search) { if let first = pages.first, page.map({ !pages.contains($0) }) ?? true { page = first } }
    }

    @ViewBuilder private var content: some View {
        switch page ?? .general {
        case .general: GeneralSettings()
        case .appearance: AppearanceSettings()
        case .layout: LayoutSettings()
        case .music: MusicSettings()
        case .files: FilesSettings()
        case .clipboard: ClipboardSettings()
        case .power: PowerSettings()
        case .weather: WeatherSettings()
        case .agents: AgentSettings()
        case .lockScreen: LockScreenSettings()
        case .about: AboutSettings()
        }
    }
}
