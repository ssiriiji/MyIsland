import AppKit
import SwiftUI

/// One line of text that scrolls when it doesn't fit. The system's animation server moves it, not the app.
struct Marquee: NSViewRepresentable {
    let text: String
    let size: CGFloat
    let weight: NSFont.Weight

    func makeNSView(context: Context) -> MarqueeView { MarqueeView() }

    func updateNSView(_ view: MarqueeView, context: Context) {
        view.show(text, font: .systemFont(ofSize: size, weight: weight),
                  color: context.environment.colorScheme == .light ? .black : .white, moves: !context.environment.savesPower)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MarqueeView, context: Context) -> CGSize? {
        CGSize(width: min(proposal.width ?? .infinity, nsView.textSize.width), height: nsView.textSize.height)
    }
}

final class MarqueeView: NSView {
    private static let gap: CGFloat = 40
    private static let speed: CGFloat = 28
    private static let fade: CGFloat = 12

    private(set) var textSize = CGSize.zero
    private let strip = NSView()
    private let labels = [LineView(), LineView()]
    private var laidOutWidth: CGFloat?
    private var moves = true

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        strip.wantsLayer = true
        addSubview(strip)
        labels.forEach(strip.addSubview)
        labels[0].setAccessibilityElement(true) // The second is only the same text again.
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ text: String, font: NSFont, color: NSColor, moves: Bool) {
        if moves != self.moves {
            self.moves = moves
            animate()
        }
        let isSame = text == labels[0].text && font == labels[0].font
        labels.forEach { $0.show(text, font: font, color: color) }
        guard !isSame else { return }
        textSize = labels[0].textSize
        laidOutWidth = nil
        invalidateIntrinsicContentSize()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard laidOutWidth != bounds.width else { return }
        laidOutWidth = bounds.width
        let step = textSize.width + Self.gap
        strip.frame = CGRect(x: 0, y: 0, width: step + textSize.width, height: textSize.height)
        labels[0].setFrameOrigin(CGPoint(x: 0, y: -LineView.headroom))
        labels[1].setFrameOrigin(CGPoint(x: step, y: -LineView.headroom))
        animate()
    }

    // Animations are dropped when a view leaves its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        animate()
    }

    private func animate() {
        strip.layer?.removeAllAnimations()
        let scrolls = textSize.width > bounds.width + 1
        labels[1].isHidden = !scrolls
        layer?.mask = scrolls ? edgeFade() : nil
        guard scrolls, moves, window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let step = textSize.width + Self.gap
        let travel = Double(step / Self.speed), rest = 2.0
        let animation = CAKeyframeAnimation(keyPath: "transform.translation.x")
        animation.values = [0, 0, -step]
        animation.keyTimes = [0, NSNumber(value: rest / (rest + travel)), 1]
        animation.duration = rest + travel
        animation.repeatCount = .infinity
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        strip.layer?.add(animation, forKey: "scroll")
    }

    private func edgeFade() -> CALayer {
        let fade = CAGradientLayer()
        fade.frame = bounds.insetBy(dx: 0, dy: -LineView.headroom) // Only the sides are cut.
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
        fade.colors = [NSColor.black.cgColor, NSColor.black.cgColor, NSColor.clear.cgColor]
        fade.locations = [0, NSNumber(value: 1 - Double(Self.fade / max(bounds.width, 1))), 1]
        return fade
    }
}

/// One drawn line. A plain label cuts off Thai tone marks that sit above a vowel, so this leaves room around the text.
private final class LineView: NSView {
    static let headroom: CGFloat = 6

    private(set) var text = ""
    private(set) var font: NSFont?
    private(set) var textSize = CGSize.zero
    private var color: NSColor?
    private var line = NSAttributedString()

    func show(_ text: String, font: NSFont, color: NSColor) {
        guard text != self.text || font != self.font || color != self.color else { return }
        (self.text, self.font, self.color) = (text, font, color)
        line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let size = line.size()
        textSize = CGSize(width: ceil(size.width), height: ceil(size.height))
        setFrameSize(CGSize(width: textSize.width, height: textSize.height + 2 * Self.headroom))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) { line.draw(at: CGPoint(x: 0, y: Self.headroom)) }
    override func accessibilityRole() -> NSAccessibility.Role? { .staticText }
    override func accessibilityValue() -> Any? { text }
}
