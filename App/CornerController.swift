import AppKit
import IslandCore

/// Rounds the bottom corners of every display with small windows that ignore the mouse.
final class CornerController {
    private var panels: [NSPanel] = []
    private var shown: [CGRect]?

    init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        update()
    }

    /// Matches the windows to the connected displays and the setting.
    func update() {
        let wanted = UserDefaults.standard.bool(forKey: SettingsKey.roundsCorners) ? NSScreen.screens.map(\.frame) : []
        guard wanted != shown else { return }
        shown = wanted
        panels.forEach { $0.orderOut(nil) }
        panels = []
        for frame in wanted {
            let corners = ScreenCorners(screenFrame: frame)
            for (frame, isLeft) in [(corners.left, true), (corners.right, false)] {
                let panel = IslandPanel()
                panel.ignoresMouseEvents = true
                panel.contentView = CornerView(isLeft: isLeft)
                panel.setFrame(frame, display: true)
                panel.orderFrontRegardless()
                panels.append(panel)
            }
        }
    }
}
