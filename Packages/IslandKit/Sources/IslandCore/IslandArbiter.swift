/// What the island is showing.
public enum IslandState: Equatable, Sendable {
    case collapsed
    case notice(IslandNotice)
    case expanded
}

/// A short message a feature asks the island to show.
public struct IslandNotice: Equatable, Sendable, Identifiable {
    public let id: String
    public let priority: Int
    public let text: String
    /// An SF Symbol name.
    public let symbol: String
    /// From 0 to 1, shown as a bar. Nil for a plain message.
    public let level: Double?
    /// How long it stays, counted from when it is shown rather than posted.
    public let duration: Duration

    public init(id: String, priority: Int, text: String, symbol: String,
                level: Double? = nil, duration: Duration = .seconds(3)) {
        self.id = id
        self.priority = priority
        self.text = text
        self.symbol = symbol
        self.level = level
        self.duration = duration
    }
}

/// Decides what the island shows when several things happen at once.
/// Hovering, a pin or typing keeps it open. Otherwise the highest priority notice shows, oldest first among equals.
public struct IslandArbiter: Sendable {
    public private(set) var isHovering = false
    /// Stays open without the pointer.
    public var isPinned = false
    /// The keyboard is in use, so moving the pointer away must not close it.
    public var isTyping = false
    private var notices: [IslandNotice] = []

    public init() {}

    public var state: IslandState {
        if isHovering || isPinned || isTyping { return .expanded }
        return notice.map(IslandState.notice) ?? .collapsed
    }

    /// The most important notice. The open island shows it beside the notch.
    public var notice: IslandNotice? {
        // max(by:) keeps the first of equal elements, which is the oldest.
        notices.max { $0.priority < $1.priority }
    }

    public mutating func setHovering(_ hovering: Bool) {
        isHovering = hovering
    }

    /// Adds a notice. One with the same id replaces the old one in place.
    public mutating func post(_ notice: IslandNotice) {
        if let index = notices.firstIndex(where: { $0.id == notice.id }) {
            notices[index] = notice
        } else {
            notices.append(notice)
        }
    }

    public mutating func dismiss(id: String) {
        notices.removeAll { $0.id == id }
    }
}
