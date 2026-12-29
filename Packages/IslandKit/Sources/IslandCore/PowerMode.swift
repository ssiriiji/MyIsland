/// How much the island may do for its looks.
public enum PowerMode: String, CaseIterable, Sendable {
    /// Saves only while the Mac itself is in Low Power Mode.
    case automatic
    case saving, full

    public func saves(isLowPowerMode: Bool) -> Bool {
        switch self {
        case .automatic: isLowPowerMode
        case .saving: true
        case .full: false
        }
    }
}
