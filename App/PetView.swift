import AppKit
import IslandCore
import SwiftUI

/// A pet that walks while its agent works, hops while it waits for an answer and sleeps when it is done.
/// Drawn by the system's animation server, so the app itself stays idle.
struct PetView: NSViewRepresentable {
    let pet: Pet
    let status: AgentSession.Status

    func makeNSView(context: Context) -> PetLayerView { PetLayerView() }

    func updateNSView(_ view: PetLayerView, context: Context) {
        view.update(pet, status, moves: !context.environment.savesPower)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PetLayerView, context: Context) -> CGSize? { PetLayerView.size }
}

final class PetLayerView: NSView {
    /// Each pixel is 1.5pt, exactly 3 on a Retina display.
    static let size = CGSize(width: CGFloat(Pet.columns) * 1.5, height: CGFloat(Pet.rows) * 1.5)
    private let body = CALayer()
    private var shown: (pet: Pet, status: AgentSession.Status, moves: Bool)?

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        wantsLayer = true
        body.frame = bounds
        body.magnificationFilter = .nearest
        layer?.addSublayer(body)
        setAccessibilityElement(false) // The status is written beside it.
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(_ pet: Pet, _ status: AgentSession.Status, moves: Bool) {
        if let shown, shown == (pet, status, moves) { return }
        shown = (pet, status, moves)
        animate()
    }

    // Animations are dropped when a view leaves its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        animate()
    }

    private func animate() {
        guard let shown else { return }
        body.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body.contents = Self.image(shown.pet, shown.status == .done ? .asleep : .leftStep)
        CATransaction.commit()
        guard shown.moves, window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let animation: CAKeyframeAnimation
        switch shown.status {
        case .done: return
        case .working:
            animation = CAKeyframeAnimation(keyPath: "contents")
            animation.values = [Pet.Pose.leftStep, .rightStep].compactMap { Self.image(shown.pet, $0) }
            animation.duration = 0.5
        case .waiting:
            animation = CAKeyframeAnimation(keyPath: "transform.translation.y")
            animation.values = [0, 3, 0, 3, 0, 0]
            animation.keyTimes = [0, 0.1, 0.2, 0.3, 0.4, 1]
            animation.duration = 1.4
        }
        if shown.status == .working { animation.calculationMode = .discrete }
        animation.repeatCount = .infinity
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 30, preferred: shown.status == .working ? 8 : 24)
        body.add(animation, forKey: "move")
    }

    private static func image(_ pet: Pet, _ pose: Pet.Pose) -> CGImage? {
        let bytes = pet.pixels(pose).joined().flatMap { color -> [UInt8] in
            guard let color else { return [0, 0, 0, 0] }
            return [color.red, color.green, color.blue, 1].map { UInt8(($0 * 255).rounded()) }
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: Pet.columns, height: Pet.rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: Pet.columns * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: data, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)
    }
}
