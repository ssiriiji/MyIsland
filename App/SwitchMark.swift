import SwiftUI

/// The symbol of everything that can be switched on, as in Control Center: blue in a white circle while it is on.
/// What is only chosen, like a tab or a filter, has a faint fill instead.
struct SwitchMark: View {
    let symbol: String
    let isOn: Bool
    var size: CGFloat = 36
    var font = Font.title3.weight(.medium)
    /// Of the symbol while it is off.
    var tint = AnyShapeStyle(.primary)
    /// A faint circle while it is off.
    var hasPlate = true
    @Environment(\.isOnGlass) private var isOnGlass
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(systemName: symbol)
            .font(font)
            .foregroundStyle(isOn ? AnyShapeStyle(Self.blue) : tint)
            .contentTransition(.symbolEffect(.replace))
            .frame(width: size, height: size)
            .background {
                if isOn {
                    // Softer on glass, where pure white seems to glow. On white only a shadow shows where the circle is.
                    Circle().fill(.white.opacity(isOnGlass ? 0.75 : 1))
                        .shadow(color: .black.opacity(colorScheme == .light ? 0.3 : 0), radius: 1.5, y: 0.5)
                } else if hasPlate {
                    Circle().fill(.primary.opacity(0.14))
                }
            }
            .compositingGroup() // One flat picture, or the glass theme's shadow would also blur around the symbol.
    }

    /// Deeper than the system's, so it reads on the softer circle and doesn't look lit.
    private static let blue = Color(red: 0, green: 0.34, blue: 0.84)
}
