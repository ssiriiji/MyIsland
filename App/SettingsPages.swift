import IslandCore
import ServiceManagement
import SwiftUI

struct GeneralSettings: View {
    @AppStorage(SettingsKey.display) private var displayID = DisplayChoice.automatic
    @AppStorage(SettingsKey.openAfter) private var openAfter = 0.0
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.hotKey) private var hotKey = false
    @State private var displays = NSScreen.screens.map(\.displayInfo)
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?

    var body: some View {
        Section {
            Picker("แสดงเกาะบนจอ", selection: $displayID) {
                Text("อัตโนมัติ (จอที่มีรอยบากก่อน)").tag(DisplayChoice.automatic)
                ForEach(displays) { Text($0.name).tag($0.id) }
                if displayID != DisplayChoice.automatic, !displays.contains(where: { $0.id == displayID }) {
                    Text("จอที่เลือกไว้ (ไม่ได้เชื่อมต่อ)").tag(displayID)
                }
            }
            Picker("เปิดเกาะเมื่อ", selection: $openAfter) {
                Text("ชี้ที่ครึ่งบนของรอยบากทันที").tag(0.0)
                Text("หยุดเมาส์ที่รอยบาก 0.3 วินาที").tag(0.3)
                Text("หยุดเมาส์ที่รอยบาก 0.6 วินาที").tag(0.6)
                Text("คลิกที่รอยบาก").tag(-1.0)
            }
            Toggle(isOn: $hotKey) {
                Text("กด ⌥Space เพื่อเปิดหรือปิดเกาะ")
                Text("เปิดแบบนี้หรือจากเมนูแล้วใช้ลูกศร Return และ Esc ได้")
            }
            Toggle("สั่นที่ trackpad ตอนเกาะขยาย", isOn: $haptics)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            displays = NSScreen.screens.map(\.displayInfo)
        }
        // The login item can also be changed in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginStatus = SMAppService.mainApp.status
        }
        Section {
            Toggle("เปิดอัตโนมัติตอนล็อกอิน", isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: setOpensAtLogin))
            if loginStatus == .requiresApproval {
                LabeledContent("ต้องอนุญาตใน System Settings ก่อน") {
                    Button("เปิด System Settings") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            if let loginError { Text(loginError).foregroundStyle(.red) }
        }
    }

    private func setOpensAtLogin(_ on: Bool) {
        loginError = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            loginError = "ตั้งค่าไม่สำเร็จ: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
    }
}

struct AppearanceSettings: View {
    @AppStorage(SettingsKey.theme) private var theme = Theme.glass
    @AppStorage(SettingsKey.glassShade) private var shade = LiquidGlass.shade
    @AppStorage(SettingsKey.accent) private var accent = AccentChoice.theme
    @AppStorage(SettingsKey.roundsCorners) private var roundsCorners = true

    var body: some View {
        IslandPreview()
        Section {
            Picker("ธีม", selection: $theme) {
                ForEach(Theme.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            if theme == .glass {
                Slider(value: $shade, in: LiquidGlass.shades) { Text("ความทึบของกระจก") } minimumValueLabel: { Text("โปร่ง") } maximumValueLabel: { Text("ทึบ") }
                    .disabled(Energy.shared.isSaving)
            }
            LabeledContent("สีเน้น") {
                HStack(spacing: 8) { ForEach(AccentChoice.allCases, id: \.self, content: swatch) }
            }
        } footer: {
            if theme == .glass {
                Text(Energy.shared.isSaving ? "ตอนนี้ประหยัดพลังงานอยู่ กระจกจึงเป็นสีทึบ" : "ยิ่งโปร่ง ตัวหนังสือยิ่งอ่านยากบนพื้นหลังสว่าง")
            }
        }
        Section { Toggle("มุมล่างจอโค้ง", isOn: $roundsCorners) }
        ResetButton(keys: [SettingsKey.theme, SettingsKey.glassShade, SettingsKey.accent, SettingsKey.roundsCorners])
    }

    private func swatch(_ choice: AccentChoice) -> some View {
        Button { accent = choice } label: {
            Circle()
                .fill(choice.color.map(AnyShapeStyle.init) ?? AnyShapeStyle(AngularGradient(colors: [.white, .gray, .white], center: .center)))
                .frame(width: 18, height: 18)
                .padding(3)
                .overlay { Circle().strokeBorder(.primary, lineWidth: accent == choice ? 2 : 0) }
        }
        .buttonStyle(.plain)
        .help(choice.name)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(accent == choice ? .isSelected : [])
    }
}

struct LayoutSettings: View {
    @AppStorage(SettingsKey.tabs) private var storedTabs = ""
    @AppStorage(SettingsKey.tabNames) private var tabNames = true
    @AppStorage(SettingsKey.homeTiles) private var storedTiles = ""
    @AppStorage(SettingsKey.calendar) private var calendar = true
    @AppStorage(SettingsKey.mirror) private var mirror = true
    @AppStorage(SettingsKey.music) private var music = true
    @AppStorage(SettingsKey.files) private var files = true
    @AppStorage(SettingsKey.shelf) private var shelf = true
    @AppStorage(SettingsKey.clipboard) private var clipboard = false
    @AppStorage(SettingsKey.agents) private var agents = true

    var body: some View {
        let tabs = Arrangement<IslandPage>(stored: storedTabs)
        let pages = tabs.items.filter { !$0.hasIcon }
        IslandPreview()
        Section("แท็บ") {
            Toggle("แสดงชื่อทุกแท็บ", isOn: $tabNames)
            ForEach(pages, id: \.self) { page in
                HStack {
                    Label(page.title, systemImage: page.symbol)
                    if !isOn(page) { Text("ฟีเจอร์ปิดอยู่").foregroundStyle(.secondary) }
                    Spacer()
                    arrow("chevron.up", "เลื่อน \(page.title) ขึ้น", page, -1, pages)
                    arrow("chevron.down", "เลื่อน \(page.title) ลง", page, 1, pages)
                    Toggle("แสดง \(page.title)", isOn: Binding(get: { page == .home || tabs.shows(page) }, set: { shows in
                        var tabs = tabs
                        tabs.set(page, isShown: shows)
                        storedTabs = tabs.stored
                    }))
                    .labelsHidden()
                    .disabled(page == .home)
                }
            }
        }
        Section("แผ่นในหน้าหลัก") {
            ForEach(HomeTile.allCases, id: \.self) { tile in
                Toggle(isOn: Binding(get: { Arrangement<HomeTile>(stored: storedTiles).shows(tile) }, set: { shows in
                    var tiles = Arrangement<HomeTile>(stored: storedTiles)
                    tiles.set(tile, isShown: shows)
                    storedTiles = tiles.stored
                })) { Label(tile.title, systemImage: tile.symbol) }
            }
        }
        Section {
            Toggle("ไอคอนกระจกกล้อง", isOn: $mirror)
        } footer: {
            Text("กล้องเปิดเฉพาะตอนอยู่ในหน้ากระจก ไม่บันทึกและไม่ส่งออก")
        }
        Section {
            Toggle("แสดงกิจกรรมจากปฏิทินในแผ่นวันที่", isOn: $calendar)
            if calendar, CalendarService.isDenied {
                LabeledContent("ยังไม่ได้อนุญาตให้อ่านปฏิทิน") {
                    Button("เปิดการตั้งค่าระบบ…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                    }
                }
            }
        } footer: {
            Text("แสดงกิจกรรมที่กำลังจะถึงของวันนี้ ในธีม Liquid Glass อ่านจากแอปปฏิทินในเครื่องเท่านั้น ไม่บันทึกและไม่ส่งออก")
        }
        ResetButton(keys: [SettingsKey.tabs, SettingsKey.tabNames, SettingsKey.homeTiles, SettingsKey.calendar, SettingsKey.mirror])
    }

    private func isOn(_ page: IslandPage) -> Bool {
        switch page {
        case .media: music
        case .files: files
        case .shelf: shelf
        case .clipboard: clipboard
        case .agents: agents
        case .home, .timer, .mirror: true
        }
    }

    /// Swaps with the neighbor that is on the list, so the timer in between is stepped over.
    private func arrow(_ symbol: String, _ label: String, _ page: IslandPage, _ step: Int, _ pages: [IslandPage]) -> some View {
        let isLast = page == (step < 0 ? pages.first : pages.last)
        return Button {
            guard let index = pages.firstIndex(of: page), pages.indices.contains(index + step) else { return }
            let neighbor = pages[index + step]
            var tabs = Arrangement<IslandPage>(stored: storedTabs)
            repeat { tabs.move(page, by: step) } while (tabs.items.firstIndex(of: page)! - tabs.items.firstIndex(of: neighbor)!) * step < 0
            storedTabs = tabs.stored
        } label: { Image(systemName: symbol).frame(width: 20, height: 20).contentShape(.rect) }
            .buttonStyle(.borderless)
            .disabled(isLast)
            .accessibilityLabel(label)
    }
}

struct MusicSettings: View {
    @AppStorage(SettingsKey.music) private var music = true
    @AppStorage(SettingsKey.musicSource) private var source = MusicSource.automatic
    @AppStorage(SettingsKey.musicWings) private var musicWings = true
    @AppStorage(SettingsKey.songNotice) private var songNotice = true
    @AppStorage(SettingsKey.lyrics) private var lyrics = false
    @AppStorage(SettingsKey.coverGlow) private var glow = CoverGlow.standard

    var body: some View {
        if music { IslandPreview(page: .media) }
        Section {
            Toggle("แสดงและควบคุมเพลง", isOn: $music)
            if music {
                Picker("เพลงจาก", selection: $source) {
                    ForEach(MusicSource.allCases, id: \.self) { Text($0.name).tag($0) }
                }
            }
        } footer: {
            if music { Text("อัตโนมัติจะแสดงแอปที่กำลังเล่นอยู่ ถ้าเพลงไม่ขึ้น ให้อนุญาต MyIsland ใน System Settings > Privacy & Security > Automation") }
        }
        if music {
            Section {
                Slider(value: $glow, in: CoverGlow.range) { Text("แสงนีออนรอบปกเพลง") } minimumValueLabel: { Text("ปิด") } maximumValueLabel: { Text("สว่าง") }
            }
            Section {
                Toggle("แสดงปกเพลงข้างรอยบากตอนเล่น", isOn: $musicWings)
                Toggle("บอกชื่อเพลงตอนเปลี่ยนเพลง", isOn: $songNotice)
                Toggle("เนื้อเพลงตามเวลา", isOn: $lyrics)
            } footer: {
                Text("เนื้อเพลงจะส่งชื่อเพลงและศิลปินไปค้นที่ LRCLIB")
            }
            SpotifySettings()
            ResetButton(keys: [SettingsKey.musicSource, SettingsKey.coverGlow, SettingsKey.musicWings, SettingsKey.songNotice, SettingsKey.lyrics])
        }
    }
}

/// Signing in to Spotify with the user's own developer app, which Spotify requires for liking songs.
private struct SpotifySettings: View {
    @AppStorage(SettingsKey.spotifyClientID) private var clientID = ""
    private let account = SpotifyAccount.shared

    var body: some View {
        Section {
            if account.isConnected {
                LabeledContent("เชื่อมต่อแล้ว") { Button("ยกเลิกการเชื่อมต่อ", action: account.disconnect) }
            } else {
                LabeledContent("1. สร้างแอปใน Spotify Dashboard และเลือก Web API") {
                    Button("เปิด Dashboard…") { NSWorkspace.shared.open(URL(string: "https://developer.spotify.com/dashboard")!) }
                }
                LabeledContent {
                    Button("คัดลอก") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(SpotifyLibrary.redirect, forType: .string)
                    }
                } label: {
                    Text("2. ใส่ Redirect URI นี้")
                    Text(SpotifyLibrary.redirect).textSelection(.enabled)
                }
                TextField("3. วาง Client ID", text: $clientID, prompt: Text("ตัวอักษร 32 ตัว"))
                    .onChange(of: clientID) { clientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines) }
                LabeledContent("4. ลงชื่อเข้าใช้") {
                    Button(account.isConnecting ? "กำลังเชื่อมต่อ…" : "เชื่อมต่อ Spotify", action: account.connect)
                        .disabled(account.isConnecting || !SpotifyLibrary.isClientID(clientID))
                }
            }
            if let problem = account.problem { Text(problem).foregroundStyle(.red) }
        } header: {
            Text("ปุ่มถูกใจสำหรับ Spotify")
        } footer: {
            Text("Spotify กำหนดให้ใช้แอปของตัวเองและต้องมี Premium แอปขอแค่สิทธิ์ดูและแก้เพลงที่ถูกใจ เก็บการเข้าใช้ไว้ในพวงกุญแจของ Mac และต้องเชื่อมต่อใหม่ทุก 6 เดือน")
        }
    }
}

struct FilesSettings: View {
    @AppStorage(SettingsKey.files) private var files = true
    @AppStorage(SettingsKey.shelf) private var shelf = true

    var body: some View {
        Section { Toggle("ไฟล์ดาวน์โหลดและภาพแคปล่าสุด", isOn: $files) }
        Section {
            Toggle("ที่พักไฟล์และ AirDrop", isOn: $shelf)
        } footer: {
            Text("ลากไฟล์มาวางที่รอยบากเพื่อพักไว้หรือส่งต่อ ที่พักจำแค่ตำแหน่งไฟล์ ไม่คัดลอกและไม่ลบไฟล์จริง")
        }
    }
}

struct ClipboardSettings: View {
    @AppStorage(SettingsKey.clipboard) private var clipboard = false

    var body: some View {
        Section {
            Toggle("ประวัติคลิปบอร์ด", isOn: $clipboard)
        } footer: {
            Text("ประวัติอยู่ในหน่วยความจำและหายไปเมื่อปิดแอป เฉพาะรายการที่ปักหมุดจะบันทึกลงเครื่องแบบไม่เข้ารหัส ข้ามรหัสผ่านจากแอปที่ทำเครื่องหมายไว้เท่านั้น รหัสผ่านที่คัดลอกจากที่อื่นยังถูกจำได้")
        }
    }
}

struct PowerSettings: View {
    @AppStorage(SettingsKey.battery) private var battery = true
    @AppStorage(SettingsKey.volume) private var volume = true
    @AppStorage(SettingsKey.microphone) private var microphone = true
    @AppStorage(SettingsKey.recording) private var recording = true
    @AppStorage(SettingsKey.captureNotice) private var captureNotice = true
    @AppStorage(SettingsKey.mediaKeys) private var mediaKeys = false
    @AppStorage(SettingsKey.powerMode) private var powerMode = PowerMode.automatic

    var body: some View {
        Section {
            Toggle("แบตเตอรี่และการชาร์จ", isOn: $battery)
            Toggle("ระดับเสียงตอนปรับ", isOn: $volume)
            Toggle("แอปใช้ไมค์", isOn: $microphone)
            Toggle("กำลังอัดหรือแชร์หน้าจอ", isOn: $recording)
            Toggle("แคปหน้าจอสำเร็จ", isOn: $captureNotice)
        }
        Section {
            Toggle("ใช้เกาะแทนแถบเสียงและแสงของระบบ", isOn: $mediaKeys)
                .onChange(of: mediaKeys) { if mediaKeys, !MediaKeys.isAllowed { MediaKeys.askForAccess() } }
            if mediaKeys { MediaKeysAccess() }
        } footer: {
            Text("เกาะจะรับปุ่มเสียงและแสงแทน macOS แถบของระบบจึงไม่ขึ้นซ้ำ ต้องอนุญาตการช่วยการเข้าถึง แอปรับเฉพาะปุ่มพิเศษ ไม่เห็นสิ่งที่พิมพ์")
        }
        Section {
            Picker("การใช้พลังงานของเกาะ", selection: $powerMode) {
                Text("อัตโนมัติ").tag(PowerMode.automatic)
                Text("ประหยัดพลังงาน").tag(PowerMode.saving)
                Text("เต็มระบบ").tag(PowerMode.full)
            }
        } footer: {
            Text("ประหยัดพลังงานจะปิดแสงเรือง เงา และกระจกใส หยุดแท่งเสียงกับชื่อเพลงที่เลื่อน และตรวจคลิปบอร์ดห่างขึ้น อัตโนมัติจะประหยัดเฉพาะตอนที่ Mac เปิดโหมดประหยัดพลังงาน")
        }
    }
}

/// Shown until the permission is given.
private struct MediaKeysAccess: View {
    @State private var isAllowed = MediaKeys.isAllowed

    var body: some View {
        Group {
            if !isAllowed {
                LabeledContent("ยังไม่ได้อนุญาตการช่วยการเข้าถึง") {
                    Button("เปิดการตั้งค่าระบบ…") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }
                }
            }
        }
        .task {
            while !isAllowed, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                isAllowed = MediaKeys.isAllowed
            }
        }
    }
}

struct AgentSettings: View {
    @AppStorage(SettingsKey.pets) private var pets = true
    @AppStorage(SettingsKey.agents) private var agents = true

    var body: some View {
        Section {
            Toggle("สถานะและโควตา Claude Code และ Codex", isOn: $agents)
        } footer: {
            Text("เก็บเฉพาะเหตุการณ์ เซสชัน ชื่อโฟลเดอร์ เวลา และโควตา ไม่เก็บข้อความที่พิมพ์หรือคำสั่ง")
        }
        Section {
            Toggle("สัตว์เลี้ยงบอกสถานะ", isOn: $pets)
        } footer: {
            Text("งานละหนึ่งตัว เดินตอนกำลังทำงาน กระโดดตอนรออนุมัติ และหลับเมื่อเสร็จ")
        }
        .disabled(!agents)
    }
}

struct LockScreenSettings: View {
    @AppStorage(SettingsKey.lockScreen) private var lockScreen = false

    var body: some View {
        Section {
            Toggle("เพลงบนหน้าล็อกจอ (ทดลอง)", isOn: $lockScreen)
        } footer: {
            Text("ใช้ API ภายในของ macOS จึงอาจหยุดทำงานหลังอัปเดต คนที่เห็นหน้าจอล็อกจะเห็นชื่อเพลงและกดปุ่มเพลงได้")
        }
    }
}

struct AboutSettings: View {
    var body: some View {
        Section {
            LabeledContent("MyIsland", value: "เวอร์ชัน \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")")
        }
        Section("ข้อมูลที่ส่งออกจากเครื่อง") {
            LabeledContent("สภาพอากาศ", value: AppleWeather.isAvailable ? "ตำแหน่งโดยประมาณ ไปที่ Apple" : "พิกัดเมืองที่เลือก ไปที่ Open-Meteo")
            LabeledContent("เนื้อเพลง", value: "ชื่อเพลงและศิลปิน ไปที่ LRCLIB")
            LabeledContent("ปกเพลง Spotify", value: "โหลดรูปจาก Spotify")
            LabeledContent("ถูกใจเพลง Spotify", value: "รหัสเพลง ไปที่ Spotify เมื่อเชื่อมต่อไว้")
        }
    }
}

/// Puts only these settings back, so nothing the user has stored is lost.
private struct ResetButton: View {
    let keys: [String]

    var body: some View {
        Section {
            Button("คืนค่าเริ่มต้นของหน้านี้") { keys.forEach(UserDefaults.standard.removeObject) }
        }
    }
}

/// The open island with sample content, drawn with the current settings.
private struct IslandPreview: View {
    @AppStorage(SettingsKey.tabs) private var tabs = ""
    @State private var model: IslandModel
    private static let scale = 0.66

    init(page: IslandPage = .home) { _model = State(initialValue: Self.sample(page)) }

    var body: some View {
        let size = model.expandedSize
        IslandView(model: model)
            .frame(width: size.width, height: size.height + 20)
            .scaleEffect(Self.scale, anchor: .top)
            .frame(width: size.width * Self.scale, height: (size.height + 20) * Self.scale, alignment: .top)
            .frame(maxWidth: .infinity)
            .background {
                LinearGradient(colors: [.orange, .pink, .indigo, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .listRowInsets(EdgeInsets())
            .clipShape(.rect(cornerRadius: 10, style: .continuous))
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("ตัวอย่างเกาะ")
            .onChange(of: tabs, initial: true) { model.tabs = Arrangement(stored: tabs) }
    }

    private static func sample(_ page: IslandPage) -> IslandModel {
        let model = IslandModel()
        model.page = page
        model.accent = RGB(1, 0.4, 0.55)
        let isOn = UserDefaults.standard.bool
        (model.isMusicOn, model.isFilesOn, model.isShelfOn) = (isOn(SettingsKey.music), isOn(SettingsKey.files), isOn(SettingsKey.shelf))
        (model.isClipboardOn, model.isAgentsOn, model.showsPlayer) = (isOn(SettingsKey.clipboard), isOn(SettingsKey.agents), true)
        model.track = NowPlaying(reply: [page == .media ? "playing" : "paused", "1", "ชื่อเพลง", "ศิลปิน", "208", "73", "", "true"].joined(separator: "\u{1F}"),
                                 app: .appleMusic, readAt: .now)
        model.power = PowerStatus(percent: 82, isPluggedIn: false, isCharging: false)
        model.weather = Weather(temperature: 28, code: 2, isDay: true, high: 33, low: 24)
        if isOn(SettingsKey.calendar) { model.agenda = .sample }
        model.state = .expanded
        return model
    }
}
