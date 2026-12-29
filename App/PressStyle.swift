import SwiftUI

/// Buttons shrink and light up while pressed, as on iPhone. With Reduce Motion they only light up.
struct PressStyle: ButtonStyle {
    /// Lights up a circle. Without it the symbol dims instead.
    var hasCircle = true
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.primary.opacity(configuration.isPressed && hasCircle ? 0.1 : 0), in: .circle.scale(1.1))
            .opacity(configuration.isPressed && !hasCircle ? 0.6 : 1)
            .scaleEffect(configuration.isPressed && !reducesMotion ? 0.86 : 1)
            .animation(reducesMotion ? .easeOut(duration: 0.1) : .spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

/// A setting's name with a colored icon, as in iOS Settings.
struct SettingsLabel: View {
    let title: String
    let symbol: String
    let color: Color

    init(_ title: String, _ symbol: String, _ color: Color) {
        (self.title, self.symbol, self.color) = (title, symbol, color)
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(color.gradient, in: .rect(cornerRadius: 6, style: .continuous))
            Text(title)
        }
    }
}
