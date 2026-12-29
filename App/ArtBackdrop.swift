import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins

enum Backdrop {
    /// The art cropped to fill the screen, softly blurred, more so toward the edges, with richer color.
    /// Made once per song, so nothing is left to do per frame.
    @concurrent
    nonisolated static func make(from source: CGImage, filling screen: CGSize) async -> CGImage? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        let art = CIImage(cgImage: source)
        let target = CGRect(origin: .zero, size: screen)
        let scale = max(target.width / art.extent.width, target.height / art.extent.height)
        let large = art.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let centered = large.transformed(by: CGAffineTransform(translationX: (target.width - large.extent.width) / 2,
                                                               y: (target.height - large.extent.height) / 2))
        let edges = CIFilter.radialGradient()
        edges.center = CGPoint(x: target.midX, y: target.midY)
        edges.radius0 = Float(target.height * 0.42)
        edges.radius1 = Float(target.width * 0.56)
        edges.color0 = CIColor(red: 0.4, green: 0.4, blue: 0.4) // The middle gets 40% of the blur.
        edges.color1 = .white
        let blur = CIFilter.maskedVariableBlur()
        blur.inputImage = centered.clampedToExtent()
        blur.mask = edges.outputImage?.cropped(to: target)
        blur.radius = 36
        guard let output = blur.outputImage?.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 1.25]) else { return nil }
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(output, from: target)
    }
}
