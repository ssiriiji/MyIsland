import Foundation

public struct CalendarEvent: Equatable, Sendable {
    public let title: String
    public let start: Date
    public let end: Date
    public let isAllDay: Bool
    /// The color of its calendar.
    public let color: RGB

    public init(title: String, start: Date, end: Date, isAllDay: Bool = false, color: RGB) {
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.color = color
    }
}

/// The events of one day.
public struct Agenda: Equatable, Sendable {
    private let day: DateInterval
    private let events: [CalendarEvent]

    /// - Parameter events: May include others, which are left out.
    public init(day: DateInterval, events: [CalendarEvent]) {
        self.day = day
        self.events = events.filter { $0.start < day.end && ($0.end > day.start || $0.start >= day.start) }
            .sorted { ($0.start, $0.end, $0.title) < ($1.start, $1.end, $1.title) }
    }

    public enum Content: Equatable, Sendable {
        /// `others` is how many more are still to come today.
        case event(CalendarEvent, others: Int)
        case nothingToday
        case nothingLeft
    }

    /// The event going on or coming next. One with a time goes before one that lasts all day.
    /// Nil on another day, when the events aren't known yet.
    public func content(at now: Date) -> Content? {
        guard day.start <= now, now < day.end else { return nil }
        let left = events.filter { $0.isAllDay || $0.end > now }
        guard let next = left.first(where: { !$0.isAllDay }) ?? left.first else { return events.isEmpty ? .nothingToday : .nothingLeft }
        return .event(next, others: left.count - 1)
    }
}
