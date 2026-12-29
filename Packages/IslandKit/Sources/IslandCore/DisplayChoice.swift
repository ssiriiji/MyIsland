/// A connected display. The id stays the same after unplugging and restarting.
public struct DisplayInfo: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let hasNotch: Bool

    public init(id: String, name: String, hasNotch: Bool) {
        self.id = id
        self.name = name
        self.hasNotch = hasNotch
    }
}

public enum DisplayChoice {
    /// The stored value meaning "choose for me".
    public static let automatic = ""

    /// The chosen display if it is connected, otherwise the one with a notch, otherwise the first.
    public static func resolve(_ chosenID: String, among displays: [DisplayInfo]) -> DisplayInfo? {
        displays.first { $0.id == chosenID } ?? displays.first { $0.hasNotch } ?? displays.first
    }
}
