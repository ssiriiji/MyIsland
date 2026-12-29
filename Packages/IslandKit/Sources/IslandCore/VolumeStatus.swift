/// How loud the Mac is at one moment.
public struct VolumeStatus: Equatable, Sendable {
    /// From 0 to 100.
    public let percent: Int
    public let isMuted: Bool

    public init(level: Double, isMuted: Bool) {
        percent = Int((min(max(level, 0), 1) * 100).rounded())
        self.isMuted = isMuted
    }

    public var symbol: String {
        if isMuted { return "speaker.slash.fill" }
        switch percent {
        case 0: return "speaker.fill"
        case ..<34: return "speaker.wave.1.fill"
        case ..<67: return "speaker.wave.2.fill"
        default: return "speaker.wave.3.fill"
        }
    }

    /// Above a charger notice, below a low battery warning. All share one id, so the bar moves in place.
    public var notice: IslandNotice {
        IslandNotice(id: "volume", priority: 8, text: isMuted ? "ปิดเสียง" : "\(percent)%", symbol: symbol,
                     level: isMuted ? 0 : Double(percent) / 100, duration: .milliseconds(1500))
    }
}
