import AppKit
import SwiftUI

/// Shows the player on the lock screen while a song is loaded.
final class LockScreenController {
    /// Never covered, so the password field stays clickable. The card stays above the user's picture while that shows.
    private static let reservedBottom: CGFloat = 190 - LockScreenView.drop
    private static let cardSize = CGSize(width: LockScreenView.cardWidth + 2 * LockScreenView.margin,
                                         height: 300 + LockScreenView.drop)

    /// The backdrop reaches past the top of the screen, in case macOS moves it down a little while locked.
    private static let extraTop: CGFloat = 60

    var isOn = false {
        didSet { if !isOn { hide() } }
    }
    private let model: IslandModel
    private var panel: IslandPanel?
    private var backdropPanel: IslandPanel?
    private var space: FixedSpace?
    private var shrinkTask: Task<Void, Never>?
    private var keyTask: Task<Void, Never>?

    init(model: IslandModel) {
        self.model = model
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.show() }
        }
        center.addObserver(forName: Notification.Name("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
    }

    func show() {
        guard isOn, panel == nil, let screen = NSScreen.screens.first else { return }
        model.showsFullArt = false
        space = space ?? FixedSpace(.aboveLockScreen)
        guard let space else { return }
        let backdropPanel = IslandPanel()
        backdropPanel.ignoresMouseEvents = true // The password field is under it.
        var backdropFrame = screen.frame
        backdropFrame.size.height += Self.extraTop
        let backdropHost = NSHostingView(rootView: LockBackdrop(model: model, screen: backdropFrame.size))
        backdropHost.sizingOptions = []
        backdropHost.safeAreaRegions = []
        backdropPanel.contentView = backdropHost
        backdropPanel.setFrame(backdropFrame, display: true)
        backdropPanel.orderFrontRegardless()
        space.add(backdropPanel)
        self.backdropPanel = backdropPanel

        let panel = IslandPanel()
        let host = LockScreenHostingView(rootView: LockScreenView(model: model) { [weak self] in self?.toggleFullArt() })
        host.sizingOptions = []
        host.safeAreaRegions = []
        panel.contentView = host
        panel.setFrame(Self.frame(isFull: false, on: screen.frame), display: true)
        panel.orderFrontRegardless()
        space.add(panel)
        self.panel = panel
    }

    private static func frame(isFull: Bool, on screen: CGRect) -> CGRect {
        let bottom = screen.minY + reservedBottom
        return isFull
            ? CGRect(x: screen.minX, y: bottom, width: screen.width, height: screen.maxY - bottom)
            : CGRect(x: screen.midX - cardSize.width / 2, y: bottom, width: cardSize.width, height: cardSize.height)
    }

    /// The window grows before the art appears, and shrinks once it is gone.
    private func toggleFullArt() {
        guard let panel, let screen = NSScreen.screens.first?.frame else { return }
        shrinkTask?.cancel()
        if !model.showsFullArt {
            panel.setFrame(Self.frame(isFull: true, on: screen), display: true)
            model.showsPasswordField = false
            model.showsFullArt = true
            watchKeys()
            return
        }
        keyTask?.cancel()
        model.showsFullArt = false
        shrinkTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            if Task.isCancelled { return }
            self?.panel?.setFrame(Self.frame(isFull: false, on: screen), display: true)
        }
    }

    /// Shows the password field once a key is pressed, and hides it again after a while without any.
    /// macOS only gives a count of key presses here, never which key. Runs only while the art is full.
    private func watchKeys() {
        keyTask?.cancel()
        keyTask = Task { [weak self] in
            func count() -> UInt32 { CGEventSource.counterForEventType(.hidSystemState, eventType: .keyDown) }
            var last = count()
            var pressedAt = Date.distantPast
            while true {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                let new = count()
                if new != last {
                    last = new
                    // Shortcuts such as a screenshot are not someone typing a password.
                    if !CGEventSource.flagsState(.hidSystemState).contains(.maskCommand) { pressedAt = .now }
                }
                let shows = Date.now.timeIntervalSince(pressedAt) < 15
                if self.model.showsPasswordField != shows { self.model.showsPasswordField = shows }
            }
        }
    }

    /// Closing the windows also stops their animations.
    func hide() {
        shrinkTask?.cancel()
        keyTask?.cancel()
        model.showsFullArt = false
        model.showsPasswordField = false
        for window in [panel, backdropPanel] {
            window?.orderOut(nil)
            window?.contentView = nil
        }
        panel = nil
        backdropPanel = nil
    }
}

private final class LockScreenHostingView: NSHostingView<LockScreenView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
