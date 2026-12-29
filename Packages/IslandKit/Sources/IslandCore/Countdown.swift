import Foundation

/// A timer that counts down and can be paused.
public struct Countdown: Equatable, Sendable {
    public private(set) var duration: TimeInterval = 0
    /// Nil while paused or not in use.
    public private(set) var endsAt: Date?
    private var left: TimeInterval = 0

    public init() {}

    public var isRunning: Bool { endsAt != nil }
    public var isActive: Bool { isRunning || left > 0 }

    public mutating func start(_ duration: TimeInterval, at now: Date) {
        guard duration > 0 else { return }
        self.duration = duration
        left = duration
        endsAt = now + duration
    }

    public mutating func pause(at now: Date) {
        guard isRunning else { return }
        left = remaining(at: now)
        endsAt = nil
    }

    public mutating func resume(at now: Date) {
        guard !isRunning, left > 0 else { return }
        endsAt = now + left
    }

    public mutating func add(_ seconds: TimeInterval, at now: Date) {
        guard isActive else { return }
        duration += seconds
        if let endsAt { self.endsAt = endsAt + seconds } else { left += seconds }
    }

    public mutating func cancel() { self = Countdown() }

    public func remaining(at now: Date) -> TimeInterval {
        endsAt.map { max(0, $0.timeIntervalSince(now)) } ?? left
    }
}
