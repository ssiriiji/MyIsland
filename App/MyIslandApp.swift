import IslandCore
import SwiftUI

@main
struct MyIslandApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            IslandButton(delegate: delegate)
            SettingsButton()
            #if DEBUG
            Button("ทดสอบแจ้งเตือน") { delegate.postSampleNotices() }
            Divider()
            #endif
            Button("ออกจาก MyIsland") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            MenuBarLabel()
        }
        Settings {
            SettingsView()
                .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                    delegate.settingsChanged()
                }
        }
    }
}

/// The icon is always there, so it can also open Settings for the island.
private struct MenuBarLabel: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Image(nsImage: MenuBarIcon.image)
            .onReceive(NotificationCenter.default.publisher(for: .openIslandSettings)) { _ in
                NSApp.activate()
                openSettings()
            }
    }
}

/// Opens the island for people who don't use the pointer.
private struct IslandButton: View {
    let delegate: AppDelegate

    var body: some View {
        Button(delegate.isIslandOpen ? "ปิดเกาะ" : "เปิดเกาะ") { delegate.toggleIsland() }
    }
}

private struct SettingsButton: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("ตั้งค่า…") {
            // The app has no Dock icon, so the window would otherwise open behind others.
            NSApp.activate()
            openSettings()
        }
        .keyboardShortcut(",")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var island: IslandController?
    private var corners: CornerController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        SettingsKey.registerDefaults()
        #if DEBUG
        if GlassDemo.isRequested { return GlassDemo.open() }
        if let folder = Snapshots.folder {
            Task {
                await Snapshots.write(to: folder)
                NSApp.terminate(nil)
            }
            return
        }
        #endif
        island = IslandController()
        corners = CornerController()
    }

    var isIslandOpen: Bool { island?.isOpen ?? false }

    /// After the menu has closed, which would otherwise take the keyboard back.
    func toggleIsland() { Task { island?.toggle() } }

    /// Each part does nothing when its own setting is the same.
    func settingsChanged() {
        island?.updateFeatures()
        corners?.update()
    }

    #if DEBUG
    /// The second notice is more important, so it interrupts the first, which then comes back.
    func postSampleNotices() {
        island?.post(IslandNotice(id: "sample.low", priority: 1, text: "แจ้งเตือนทั่วไป", symbol: "bell.fill"))
        Task {
            try? await Task.sleep(for: .seconds(1))
            island?.post(IslandNotice(id: "sample.high", priority: 5, text: "แจ้งเตือนสำคัญ",
                                      symbol: "exclamationmark.triangle.fill"))
        }
    }
    #endif
}
