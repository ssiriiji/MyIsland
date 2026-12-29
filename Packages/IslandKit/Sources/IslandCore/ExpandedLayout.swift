import CoreGraphics

/// What fills the open island, and how large that makes it.
/// The height is that of the notch, the tabs and what the page needs, so no page has an empty strip.
public enum ExpandedLayout: CaseIterable, Sendable {
    case home, homeWithMusic, noMedia, media, mediaWithLyrics, files, shelf, clipboard, agents, timer, agentsIdle, mirror

    public static let width: CGFloat = 668
    /// The same on the left, the right and the bottom.
    public static let margin: CGFloat = 16
    public static let tabsHeight: CGFloat = 40
    /// Between the tabs and the page.
    public static let gap: CGFloat = 12

    public func size(notchHeight: CGFloat) -> CGSize {
        CGSize(width: Self.width, height: notchHeight + Self.tabsHeight + Self.gap + contentHeight + Self.margin)
    }

    public var contentHeight: CGFloat {
        switch self {
        case .home, .homeWithMusic, .media, .timer: 124
        case .noMedia: 80
        case .mediaWithLyrics: 168
        case .files, .clipboard, .mirror: 232
        case .shelf: 176
        case .agentsIdle: 136
        case .agents: 208
        }
    }
}
