import SwiftUI

extension EnvironmentValues {
    /// The island was opened with a shortcut or the menu, so its controls take the keyboard.
    /// SwiftUI's buttons only do that when Keyboard Navigation is on in System Settings.
    @Entry var usesKeyboard = false
}

extension View {
    /// Can be reached with Tab and pressed with Return or Space.
    func keyboardControl(_ action: @escaping () -> Void) -> some View {
        modifier(KeyboardControl { key in
            guard key == .return || key == .space else { return false }
            action()
            return true
        })
    }

    /// Can be reached with Tab and changed with the left and right arrows. The step is -1 or 1.
    func keyboardSlider(_ change: @escaping (Double) -> Void) -> some View {
        modifier(KeyboardControl { key in
            guard key == .leftArrow || key == .rightArrow else { return false }
            change(key == .rightArrow ? 1 : -1)
            return true
        })
    }
}

private struct KeyboardControl: ViewModifier {
    /// Says whether it used the key.
    let onKey: (KeyEquivalent) -> Bool
    @Environment(\.usesKeyboard) private var usesKeyboard
    @Environment(\.isEnabled) private var isEnabled
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        content
            .focusable(usesKeyboard && isEnabled)
            .focused($isFocused)
            // The system's blue ring is too dim on the dark panel.
            .focusEffectDisabled()
            .overlay { if usesKeyboard, isFocused { FocusRing().stroke(.primary, lineWidth: 2).padding(-2).allowsHitTesting(false) } }
            .onKeyPress(phases: [.down, .repeat]) { onKey($0.key) ? .handled : .ignored }
    }
}

/// Round on small controls, and a rounded box on rows and tiles.
private struct FocusRing: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        let radius = rect.height > 48 ? 16 : rect.width > rect.height * 5 && rect.height > 24 ? 12 : rect.height / 2
        return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
    }
}

/// The island's buttons, which also work from the keyboard.
struct IslandButtonStyle: PrimitiveButtonStyle {
    /// Shrinks while pressed.
    var shrinks = false
    /// Lights up a circle while pressed.
    var hasCircle = true

    func makeBody(configuration: Configuration) -> some View {
        Group {
            if shrinks { Button(configuration).buttonStyle(PressStyle(hasCircle: hasCircle)) } else { Button(configuration).buttonStyle(.plain) }
        }
        .focusable(false) // Otherwise Keyboard Navigation would stop at it twice.
        .keyboardControl { configuration.trigger() }
    }
}

extension PrimitiveButtonStyle where Self == IslandButtonStyle {
    static var island: IslandButtonStyle { IslandButtonStyle() }
    static var press: IslandButtonStyle { IslandButtonStyle(shrinks: true) }
    static var pressPlain: IslandButtonStyle { IslandButtonStyle(shrinks: true, hasCircle: false) }
}
