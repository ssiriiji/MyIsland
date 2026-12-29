import AppKit
import IslandCore
import SwiftUI

/// Moving bars, drawn by the system's animation server so the app itself stays idle.
struct SoundBars: NSViewRepresentable {
    let color: RGB
    let isPlaying: Bool

    func makeNSView(context: Context) -> SoundBarsView { SoundBarsView() }

    func updateNSView(_ view: SoundBarsView, context: Context) {
        // Darker on a light island, where bright colors would be hard to see.
        let shade = context.environment.colorScheme == .light ? 0.6 : 1
        view.update(color: RGB(color.red * shade, color.green * shade, color.blue * shade), isPlaying: isPlaying,
                    moves: !context.environment.savesPower)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SoundBarsView, context: Context) -> CGSize? {
        SoundBarsView.size
    }
}

final class SoundBarsView: NSView {
    static let size = CGSize(width: 22, height: 16)
    private static let barWidth: CGFloat = 2.4
    private static let gap: CGFloat = 2.5
    private static let heights: [[Double]] = [
        [0.35, 0.8, 0.45, 1, 0.35], [0.7, 0.3, 1, 0.5, 0.7], [1, 0.55, 0.8, 0.3, 1], [0.4, 0.9, 0.35, 0.7, 0.4],
        [0.3, 0.55, 0.8, 0.4, 0.3],
    ]
    private static let durations = [1.1, 0.9, 1.25, 1.0, 1.15]

    private let bars = heights.map { _ in CALayer() }
    private var isPlaying = false
    private var moves = true

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        wantsLayer = true
        for (index, bar) in bars.enumerated() {
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: Self.size.height)
            bar.position = CGPoint(x: Self.barWidth / 2 + CGFloat(index) * (Self.barWidth + Self.gap), y: Self.size.height / 2)
            bar.cornerRadius = Self.barWidth / 2
            bar.transform = CATransform3DMakeScale(1, 0.3, 1)
            layer?.addSublayer(bar)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(color: RGB, isPlaying: Bool, moves: Bool) {
        let color = CGColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: isPlaying ? 1 : 0.4)
        bars.forEach { $0.backgroundColor = color }
        guard isPlaying != self.isPlaying || moves != self.moves else { return }
        (self.isPlaying, self.moves) = (isPlaying, moves)
        animate()
    }

    // Animations are dropped when a view leaves its window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        animate()
    }

    private func animate() {
        for (index, bar) in bars.enumerated() {
            bar.removeAllAnimations()
            // Uneven while playing, so it still looks like sound when it doesn't move.
            bar.transform = CATransform3DMakeScale(1, isPlaying && !moves ? Self.heights[index][1] : 0.3, 1)
        }
        guard isPlaying, moves, window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        for (index, bar) in bars.enumerated() {
            let animation = CAKeyframeAnimation(keyPath: "transform.scale.y")
            animation.values = Self.heights[index]
            animation.duration = Self.durations[index]
            animation.repeatCount = .infinity
            animation.calculationMode = .cubic
            // Small bars don't need the full frame rate.
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: 20, preferred: 15)
            bar.add(animation, forKey: "bounce")
        }
    }
}

extension NSImage {
    /// Looks at a tiny copy, which is enough to find the main color.
    var accent: RGB {
        let side = 16
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        guard let image = cgImage(forProposedRect: nil, context: nil, hints: nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return .white }
        let drawn = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return .white }
        return .accent(of: stride(from: 0, to: bytes.count, by: 4).map {
            RGB(Double(bytes[$0]) / 255, Double(bytes[$0 + 1]) / 255, Double(bytes[$0 + 2]) / 255)
        })
    }
}
