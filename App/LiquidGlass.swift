import IslandCore
import SwiftUI

/// The island's body in the Liquid Glass theme. Regular glass, because Apple keeps
/// clear glass for panels with little text over photos and videos.
struct LiquidGlass: View {
    /// How dark the glass is, unless changed in Settings. Small text needs this much over a white window.
    static let shade = 0.25
    static let shades = 0.0...0.55
    /// Content waits this long, so the shape is on its way first.
    static let revealDelay = 0.08

    let isCollapsed: Bool
    let shape: IslandShape
    @AppStorage(SettingsKey.glassShade) private var shade = Self.shade
    @Environment(\.accessibilityReduceTransparency) private var reducesTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let isSolid = reducesTransparency || contrast == .increased
        ZStack {
            // Always there, so it grows with the shape. One that is added later starts at its full size.
            Color.clear.glassEffect(isCollapsed ? .identity : .regular, in: shape.unflared)
            // One even dark layer, so text is as readable at the bottom as at the top.
            shape.fill(.black.opacity(isCollapsed ? 1 : isSolid ? 0.88 : min(max(shade, Self.shades.lowerBound), Self.shades.upperBound)))
            // Fades out toward the top, where the panel meets the screen's edge.
            // Gradients seen through a line, which the GPU draws. A line drawn with a gradient would be made anew for every size.
            LitEdge.light
                .mask { LinearGradient(colors: [.clear, .white], startPoint: .top, endPoint: .center) }
                .mask { shape.unflared.stroke(.white, lineWidth: 1) }
                .opacity(isCollapsed ? 0 : 1)
        }
        .environment(\.colorScheme, .dark)
    }
}

/// The cover beside the notch, on the media page and on Home as one view, so it moves between them.
struct TravelingCover: View {
    @AppStorage(SettingsKey.coverGlow) private var glowStrength = CoverGlow.standard
    @AppStorage(SettingsKey.homeTiles) private var homeTiles = ""
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    let model: IslandModel

    var body: some View {
        let place = place
        let glow = Color(red: model.accent.red, green: model.accent.green, blue: model.accent.blue)
            .opacity(!place.isLarge ? 0 : CoverGlow.opacity(glowStrength, isPlaying: model.track?.isPlaying == true))
        CoverView(artwork: model.artwork, size: place.size, cornerRadius: place.radius)
            .overlay { RoundedRectangle(cornerRadius: place.radius, style: .continuous).strokeBorder(glow, lineWidth: 1) }
            .shadow(color: glow, radius: 14, y: 3)
            .offset(x: place.x, y: place.y)
            .opacity(place.isVisible ? 1 : 0)
            // With Reduce Motion each page has a cover of its own, so they fade instead of moving.
            .id(reducesMotion ? model.visiblePage : nil)
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private struct Place {
        var x: CGFloat, y: CGFloat, size: CGFloat, radius: CGFloat
        var isLarge = false
        var isVisible = true
    }

    /// Must match where the pages leave room for it.
    private var place: Place {
        let notch = model.collapsedSize.height
        let page = notch + ExpandedLayout.tabsHeight + ExpandedLayout.gap
        guard model.state == .expanded else {
            let isShown = model.state == .collapsed && model.wing == .music
            return Place(x: 13, y: (notch - 22) / 2, size: 22, radius: 6, isVisible: isShown)
        }
        let isFree = model.dropZone == nil && model.track != nil
        if model.visiblePage == .home {
            return Place(x: ExpandedLayout.margin + HomeView.padding, y: page + HomeView.padding, size: HomeView.coverSize, radius: 8, isVisible: isFree && model.showsPlayer && Arrangement<HomeTile>(stored: homeTiles).shows(.song))
        }
        return Place(x: ExpandedLayout.margin, y: page + (model.layout.contentHeight - MediaView.coverSize) / 2, size: MediaView.coverSize, radius: Theme.cardRadius, isLarge: true,
                     isVisible: isFree && model.visiblePage == .media)
    }
}

extension AnyTransition {
    /// Comes in once the shape is on its way, and leaves at once.
    static let reveal = AnyTransition.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.22).delay(LiquidGlass.revealDelay)),
                                                 removal: .opacity.animation(.easeOut(duration: 0.1)))
}
