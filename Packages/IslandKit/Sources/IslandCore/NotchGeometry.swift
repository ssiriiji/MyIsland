import CoreGraphics

/// Where the island goes on one screen, in AppKit coordinates (origin at bottom left).
public struct NotchGeometry: Equatable, Sendable {
    public static let fallbackSize = CGSize(width: 180, height: 32)
    /// How far the collapsed island reaches past each side of the notch while a song plays.
    public static let wingWidth: CGFloat = 40

    /// How far a notice reaches past the collapsed island. Its text sits below the notch.
    public static let noticeExtraSize = CGSize(width: 80, height: 34)

    /// Room around the expanded island, so the spring can overshoot and the shadow isn't cut off.
    public static let overshootMargin: CGFloat = 28

    public let screenFrame: CGRect
    public let hasNotch: Bool
    public let collapsedFrame: CGRect
    public let noticeFrame: CGRect
    /// The collapsed island with album art and sound bars beside the notch.
    public let wingsFrame: CGRect
    /// The window while showing a notice, with the same margin.
    public let noticePanelFrame: CGRect

    /// - Parameters:
    ///   - safeAreaTop: `NSScreen.safeAreaInsets.top`, 0 without a notch.
    ///   - leftArea: `NSScreen.auxiliaryTopLeftArea`.
    ///   - rightArea: `NSScreen.auxiliaryTopRightArea`.
    public init(screenFrame: CGRect, safeAreaTop: CGFloat, leftArea: CGRect?, rightArea: CGRect?) {
        self.screenFrame = screenFrame

        var size = Self.fallbackSize
        var midX = screenFrame.midX
        var hasNotch = false
        if safeAreaTop > 0, let leftArea, let rightArea {
            let width = screenFrame.width - leftArea.width - rightArea.width
            if width > 0 {
                size = CGSize(width: width, height: safeAreaTop)
                midX = screenFrame.minX + leftArea.width + width / 2
                hasNotch = true
            }
        }
        self.hasNotch = hasNotch

        func topAligned(_ size: CGSize) -> CGRect {
            CGRect(x: midX - size.width / 2, y: screenFrame.maxY - size.height,
                   width: size.width, height: size.height)
        }
        collapsedFrame = topAligned(size)
        let noticeSize = CGSize(width: size.width + Self.noticeExtraSize.width,
                                height: size.height + Self.noticeExtraSize.height)
        noticeFrame = topAligned(noticeSize)

        wingsFrame = topAligned(CGSize(width: size.width + 2 * Self.wingWidth, height: size.height))
        noticePanelFrame = topAligned(Self.withMargin(noticeSize))
    }

    private static func withMargin(_ size: CGSize) -> CGSize {
        CGSize(width: size.width + 2 * overshootMargin, height: size.height + overshootMargin)
    }

    /// Where the pointer opens the island at once: the upper half of the closed island. The lower half is left out, because
    /// a pointer on its way to a browser's address bar often strays into it.
    public func openingArea(showsWings: Bool) -> CGRect {
        let closed = showsWings ? wingsFrame : collapsedFrame
        return CGRect(x: closed.minX, y: closed.midY, width: closed.width, height: closed.height / 2)
    }

    /// The window for a state.
    public func panelFrame(for state: IslandState, layout: ExpandedLayout = .home, showsWings: Bool = false) -> CGRect {
        switch state {
        case .collapsed: return showsWings ? wingsFrame : collapsedFrame
        case .notice: return noticePanelFrame
        case .expanded:
            let size = Self.withMargin(layout.size(notchHeight: collapsedFrame.height))
            return CGRect(x: collapsedFrame.midX - size.width / 2, y: screenFrame.maxY - size.height,
                          width: size.width, height: size.height)
        }
    }
}
