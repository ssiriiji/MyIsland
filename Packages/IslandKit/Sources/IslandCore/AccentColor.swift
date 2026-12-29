/// A color with parts from 0 to 1.
public struct RGB: Equatable, Sendable {
    public var red, green, blue: Double

    public init(_ red: Double, _ green: Double, _ blue: Double) {
        (self.red, self.green, self.blue) = (red, green, blue)
    }

    public static let white = RGB(1, 1, 1)

    /// The strongest color of a picture, light enough to read on black. White for gray pictures.
    public static func accent(of pixels: [RGB]) -> RGB {
        var sum = RGB(0, 0, 0), total = 0.0
        for pixel in pixels {
            let high = max(pixel.red, pixel.green, pixel.blue), low = min(pixel.red, pixel.green, pixel.blue)
            // Vivid pixels count the most, gray and dark ones hardly at all.
            let weight = (high - low) * (high - low)
            sum.red += pixel.red * weight
            sum.green += pixel.green * weight
            sum.blue += pixel.blue * weight
            total += weight
        }
        guard total > 0.005 * Double(max(pixels.count, 1)) else { return .white }
        let high = max(sum.red, sum.green, sum.blue)
        // Full brightness, with a little white mixed in so that deep blue stays visible.
        func lift(_ part: Double) -> Double { part / high * 0.75 + 0.25 }
        return RGB(lift(sum.red), lift(sum.green), lift(sum.blue))
    }
}
