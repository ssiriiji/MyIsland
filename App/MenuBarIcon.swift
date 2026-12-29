import AppKit

/// A vinyl record in one color: the grooves catch the light on two sides, with a label and a hole in the middle.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let center = NSPoint(x: 9, y: 9)
            func circle(_ radius: CGFloat) -> NSBezierPath {
                NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            }
            NSColor.black.set()
            circle(8).fill()
            // Everything below is cut out of the disc, except the label.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            for start in [20.0, 200.0] {
                let groove = NSBezierPath()
                groove.appendArc(withCenter: center, radius: 5.75, startAngle: start, endAngle: start + 50)
                groove.lineWidth = 1.25
                groove.lineCapStyle = .round
                groove.stroke()
            }
            circle(3.5).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            circle(2.25).fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            circle(0.75).fill()
            return true
        }
        image.isTemplate = true // macOS colors it to suit the menu bar.
        image.accessibilityDescription = "MyIsland"
        return image
    }()
}
