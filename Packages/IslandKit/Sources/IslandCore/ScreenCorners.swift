import CoreGraphics

/// Where the rounded bottom corners go on one screen, in AppKit coordinates.
public struct ScreenCorners: Equatable, Sendable {
    public static let radius: CGFloat = 22

    public let left: CGRect
    public let right: CGRect

    public init(screenFrame: CGRect) {
        let size = CGSize(width: Self.radius, height: Self.radius)
        left = CGRect(origin: screenFrame.origin, size: size)
        right = CGRect(origin: CGPoint(x: screenFrame.maxX - Self.radius, y: screenFrame.minY), size: size)
    }
}
