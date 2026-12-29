import IslandCore
import SwiftUI

enum Theme: String, CaseIterable, Identifiable {
    case glass, neon, black, light

    var id: Self { self }

    var name: String {
        switch self {
        case .black: "ดำ"
        case .glass: "Liquid Glass"
        case .neon: "นีออน"
        case .light: "สว่าง"
        }
    }

    /// Marks what is selected or switched on.
    var accent: Color {
        switch self {
        case .neon: Self.ice
        case .light: .blue
        case .glass, .black: .white
        }
    }

    static let cardFill = 0.1
    static let chosenFill = 0.18
    /// A card is one margin from the panel's edge, so its corner runs parallel to the panel's.
    static let panelRadius: CGFloat = 38
    static let cardRadius: CGFloat = panelRadius - ExpandedLayout.margin

    static let ice = Color(red: 0.42, green: 0.86, blue: 1)
    static let violet = Color(red: 0.6, green: 0.42, blue: 1)
}

extension EnvironmentValues {
    @Entry var islandAccent = Color.white
}

extension View {
    /// A main piece of a page: a faint box with light along its edge. It isn't glass, since the panel already is.
    func tile() -> some View {
        background(.primary.opacity(Theme.cardFill), in: .rect(cornerRadius: Theme.cardRadius, style: .continuous))
            .litEdge(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    /// Only the faint box, for rows, fields and small buttons. An edge on each of many would be noise.
    func card(cornerRadius: CGFloat = 12) -> some View {
        background(.primary.opacity(Theme.cardFill), in: .rect(cornerRadius: cornerRadius, style: .continuous))
            .modifier(ContrastEdge(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), light: nil))
    }

    /// Behind what is chosen or switched on. It replaces the card, because both together are too bright for white text.
    @ViewBuilder func chosen(_ isOn: Bool, _ tint: Color, cornerRadius: CGFloat) -> some View {
        if isOn { background(tint.opacity(Theme.chosenFill), in: .rect(cornerRadius: cornerRadius, style: .continuous)) } else { card(cornerRadius: cornerRadius) }
    }
}

extension View {
    /// A thin line of light, brightest at the top left and bottom right, as on glass in Control Center.
    func litEdge(_ shape: some InsettableShape) -> some View {
        modifier(ContrastEdge(shape: shape, light: LitEdge.light))
    }
}

/// The lit edge, or a clear outline for people who turned on Increase Contrast.
private struct ContrastEdge<S: InsettableShape>: ViewModifier {
    let shape: S
    let light: LinearGradient?
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.overlay {
            if contrast == .increased {
                shape.strokeBorder(.primary.opacity(0.6), lineWidth: 1).allowsHitTesting(false)
            } else if let light {
                shape.strokeBorder(light, lineWidth: 0.75).allowsHitTesting(false)
            }
        }
    }
}

enum LitEdge {
    static let light = LinearGradient(stops: [.init(color: .white.opacity(0.75), location: 0),
                                              .init(color: .white.opacity(0.2), location: 0.35),
                                              .init(color: .white.opacity(0.12), location: 0.65),
                                              .init(color: .white.opacity(0.55), location: 1)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// The island's body. It is always black while collapsed, to match the notch.
/// Gradients are plain layers cut to shape, so the GPU does the work while the size changes.
struct IslandBackground: View {
    let theme: Theme
    let isCollapsed: Bool
    let savesPower: Bool
    let shape: IslandShape

    var body: some View {
        ZStack {
            shadow
            shape.fill(base)
            // It fades at its full size, so it is cut to the island's size of the moment.
            Color.clear
                .overlay { if !isCollapsed { ZStack { open }.transition(.opacity) } }
                .clipShape(shape.bounds)
                .padding(.horizontal, shape.topRadius) // Without the flares beside the notch.
        }
    }

    /// Its edge can show around the layer above, so it has the same color.
    private var base: Color { theme == .light && !isCollapsed ? Self.white : .black }
    private static let white = Color(white: 0.97)

    @ViewBuilder private var shadow: some View {
        if !savesPower {
            if theme == .neon {
                // The glow stays within the window's margin.
                shape.fill(.black)
                    .shadow(color: Theme.ice.opacity(isCollapsed ? 0 : 0.3), radius: 9, x: -3, y: 3)
                    .shadow(color: Theme.violet.opacity(isCollapsed ? 0 : 0.35), radius: 9, x: 3, y: 3)
            } else {
                shape.fill(base)
                    .shadow(color: .black.opacity(isCollapsed ? 0 : theme == .black ? 0.35 : 0.22), radius: 10, y: 4)
            }
        }
    }

    @ViewBuilder private var open: some View {
        switch theme {
        case .glass: // Only while saving power. Otherwise it is LiquidGlass.
            shape.fill(Color(white: 0.05))
            edge([.white, .white], opacity: 0.25)
        case .neon:
            // Ink that starts black at the notch, with a lit edge.
            LinearGradient(stops: [.init(color: .black, location: 0),
                                   .init(color: Color(red: 0.035, green: 0.05, blue: 0.085), location: 0.3),
                                   .init(color: Color(red: 0.075, green: 0.05, blue: 0.125), location: 1)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(shape)
            edge([Theme.ice, Theme.violet], opacity: 0.8)
        case .black: shape.fill(.black)
        case .light: shape.fill(Self.white)
        }
    }

    /// Light along the outline, stronger toward the bottom.
    private func edge(_ colors: [Color], opacity: Double) -> some View {
        LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
            .mask { shape.stroke(.white, lineWidth: 1.2) }
            .mask(LinearGradient(colors: [.clear, .white.opacity(opacity)], startPoint: .top, endPoint: .bottom))
    }
}
