import AppKit

/// Paints the area outside a rounded bottom screen corner black.
final class CornerView: NSView {
    private let isLeft: Bool

    init(isLeft: Bool) {
        self.isLeft = isLeft
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.width
        let path = NSBezierPath()
        path.move(to: NSPoint(x: isLeft ? 0 : radius, y: 0))
        path.appendArc(withCenter: NSPoint(x: isLeft ? radius : 0, y: radius), radius: radius,
                       startAngle: 270, endAngle: isLeft ? 180 : 360, clockwise: isLeft)
        path.close()
        NSColor.black.setFill()
        path.fill()
    }
}
