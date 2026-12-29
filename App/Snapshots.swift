#if DEBUG
import IslandCore
import SwiftUI

/// Draws every page with sample data into PNG files: `MyIsland --snapshots <folder>`. Glass comes out clear.
enum Snapshots {
    static var folder: URL? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshots"), arguments.indices.contains(index + 1) else { return nil }
        return URL(filePath: arguments[index + 1])
    }

    static func write(to folder: URL) async {
        for theme in [Theme.neon, .black, .light] {
            // Only in this process, so the saved setting stays as it is.
            UserDefaults.standard.setVolatileDomain([SettingsKey.theme: theme.rawValue, SettingsKey.showsLyrics: true], forName: UserDefaults.argumentDomain)
            for page in IslandPage.allCases where theme == .neon || page == .media || page == .home {
                await write(model(page), "\(theme.rawValue)-\(page)", to: folder)
            }
        }
    }

    private static func write(_ model: IslandModel, _ name: String, to folder: URL) async {
        let size = model.expandedSize
        let frame = CGRect(x: -3000, y: 0, width: size.width + 56, height: size.height + 28)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = NSHostingView(rootView: IslandView(model: model).background(Color(white: 0.3)))
        view.sizingOptions = []
        window.contentView = view
        window.orderFrontRegardless()
        try? await Task.sleep(for: .milliseconds(700))
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: image)
        try? image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: name + ".png"))
        window.close()
    }

    static func model(_ page: IslandPage) -> IslandModel {
        let model = IslandModel()
        (model.isMusicOn, model.isFilesOn, model.isShelfOn, model.isClipboardOn, model.isAgentsOn, model.showsPlayer) = (true, true, true, true, true, true)
        model.collapsedSize = CGSize(width: 180, height: 32)
        model.state = .expanded
        model.page = page
        if page == .timer { model.timer.start(minutes: 25) }
        model.track = NowPlaying(reply: ["playing", "1", "เพลงตัวอย่างยามค่ำคืน", "ศิลปินทดสอบ", "208", "73", "", "true", "true"]
            .joined(separator: "\u{1F}"), app: .appleMusic, readAt: .now)
        model.power = PowerStatus(percent: 82, isPluggedIn: page == .files, isCharging: false)
        model.weather = Weather(temperature: 21, code: 2, isDay: false, high: 28, low: 19)
        model.agenda = .sample
        model.accent = RGB(0.55, 0.5, 1)
        model.volume = VolumeStatus(level: 0.6, isMuted: false)
        model.lyrics = page == .media ? [LyricLine(time: 0, text: "บรรทัดที่กำลังร้อง"), LyricLine(time: 150, text: "บรรทัดถัดไป")] : []
        func file(_ name: String) -> RecentFile { RecentFile(url: URL(filePath: "/sample/\(name)"), bytes: 2_400_000, date: .now) }
        model.files = .sample(["รายงาน.pdf", "Photo.png", "Video.mov", "Archive.zip"].map(file), (1...5).map { file("Capture \($0).png") })
        model.clipboard = .sample([.text("https://example.com"), .files([URL(filePath: "/sample/รายงาน.pdf")]), .image(Data()), .text("swift build -c release")])
        model.notice = VolumeStatus(level: 0.6, isMuted: false).notice
        let reset = Int(Date.now.timeIntervalSince1970) + 7200
        model.usage = AgentUsage.Summary(["claude", "codex"].compactMap { agent in
            try? JSONDecoder().decode(AgentUsage.self, from: Data(
                #"{"agent":"\#(agent)","session":"a","context":42,"limits":[{"minutes":300,"used":\#(agent == "codex" ? 92 : 12),"resets":\#(reset)},{"minutes":10080,"used":14,"resets":\#(reset + 300000)}]}"#.utf8))
        }, at: .now)
        return model
    }
}
#endif
