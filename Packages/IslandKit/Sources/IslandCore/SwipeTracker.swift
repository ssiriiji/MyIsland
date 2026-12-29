/// Turns two-finger scrolling into at most one sideways swipe per gesture.
public struct SwipeTracker: Sendable {
    public enum Direction: Sendable { case left, right }

    private static let distance = 20.0
    private var x = 0.0, y = 0.0
    private var isDone = true

    public init() {}

    public mutating func begin() { (x, y, isDone) = (0, 0, false) }
    public mutating func end() { isDone = true }

    /// Returns a direction once, as soon as the fingers have clearly moved sideways.
    public mutating func move(x dx: Double, y dy: Double) -> Direction? {
        guard !isDone else { return nil }
        x += dx
        y += dy
        guard abs(x) >= Self.distance, abs(x) > abs(y) * 1.5 else { return nil }
        isDone = true
        return x < 0 ? .left : .right
    }
}
