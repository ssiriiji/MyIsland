/// The battery at one moment.
public struct PowerStatus: Equatable, Sendable {
    public static let lowLevels = [10, 20]

    public let percent: Int
    public let isPluggedIn: Bool
    public let isCharging: Bool

    public init(percent: Int, isPluggedIn: Bool, isCharging: Bool) {
        self.percent = percent
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
    }

    public var isFull: Bool { isPluggedIn && percent >= 100 }

    public var symbol: String {
        if isPluggedIn { return "battery.100percent.bolt" }
        switch percent {
        case ..<13: return "battery.0percent"
        case ..<38: return "battery.25percent"
        case ..<63: return "battery.50percent"
        case ..<88: return "battery.75percent"
        default: return "battery.100percent"
        }
    }

    public var label: String {
        if isFull { return "ชาร์จเต็มแล้ว" }
        if isCharging { return "กำลังชาร์จ" }
        return isPluggedIn ? "เสียบปลั๊กอยู่" : "ใช้แบตเตอรี่"
    }

    /// The notice for a change, or nil if it isn't worth interrupting for.
    /// All share one id, so plugging in replaces a low battery warning.
    public func notice(after old: PowerStatus) -> IslandNotice? {
        func make(_ text: String, priority: Int = 5) -> IslandNotice {
            IslandNotice(id: "battery", priority: priority, text: text, symbol: symbol)
        }
        if isPluggedIn != old.isPluggedIn {
            // Charging can start a moment after plugging in, so this doesn't claim it has.
            return make(isPluggedIn ? "เสียบปลั๊กแล้ว \(percent)%" : "ถอดปลั๊กแล้ว \(percent)%")
        }
        if isFull, !old.isFull { return make("ชาร์จเต็มแล้ว") }
        if !isPluggedIn, Self.lowLevels.contains(where: { percent <= $0 && old.percent > $0 }) {
            return make("แบตเหลือ \(percent)%", priority: 10)
        }
        return nil
    }
}
