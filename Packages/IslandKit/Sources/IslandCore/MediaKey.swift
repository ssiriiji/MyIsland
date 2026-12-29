/// The keyboard's volume and brightness keys, which the Mac sends as system events and not as typing.
public enum MediaKey: Int, Sendable {
    case volumeUp = 0, volumeDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7

    /// - Parameter data: The event's `data1`: the key in the upper half, then 0xA for down or 0xB for up.
    public static func read(_ data: Int) -> (key: MediaKey, isDown: Bool)? {
        MediaKey(rawValue: (data >> 16) & 0xFFFF).map { ($0, (data >> 8) & 0xFF == 0xA) }
    }

    /// One press further, on the same 16 steps as macOS, or a quarter of one.
    public static func step(from level: Double, up: Bool, isFine: Bool = false) -> Double {
        let steps = isFine ? 64.0 : 16.0, position = level * steps
        // A little slack, because the Mac rounds what it stores.
        let next = up ? (position + 0.05).rounded(.down) + 1 : (position - 0.05).rounded(.up) - 1
        return min(max(next / steps, 0), 1)
    }
}

public enum Brightness {
    /// - Parameter level: From 0 to 1.
    public static func notice(_ level: Double) -> IslandNotice {
        let percent = Int((min(max(level, 0), 1) * 100).rounded())
        return IslandNotice(id: "brightness", priority: 8, text: "\(percent)%", symbol: percent < 50 ? "sun.min.fill" : "sun.max.fill",
                            level: Double(percent) / 100, duration: .milliseconds(1500))
    }
}
