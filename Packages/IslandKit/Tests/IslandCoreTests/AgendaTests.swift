import Foundation
import Testing
@testable import IslandCore

private let midnight = Date(timeIntervalSince1970: 1_800_000_000)
private func at(_ hour: Double) -> Date { midnight.addingTimeInterval(hour * 3600) }
private func event(_ title: String, _ start: Double, _ end: Double, isAllDay: Bool = false) -> CalendarEvent {
    CalendarEvent(title: title, start: at(start), end: at(end), isAllDay: isAllDay, color: RGB(1, 0, 0))
}
private func agenda(_ events: CalendarEvent...) -> Agenda { Agenda(day: DateInterval(start: at(0), end: at(24)), events: events) }

@Test func showsTheCurrentThenTheNextEvent() {
    let first = event("a", 9, 10), second = event("b", 13, 14), day = agenda(second, first)
    #expect(day.content(at: at(8)) == .event(first, others: 1))
    #expect(day.content(at: at(9.5)) == .event(first, others: 1))
    #expect(day.content(at: at(10)) == .event(second, others: 0))
    #expect(day.content(at: at(14)) == .nothingLeft)
}

@Test func timedEventsGoBeforeAllDayOnes() {
    let holiday = event("holiday", 0, 24, isAllDay: true), meeting = event("meeting", 9, 10), day = agenda(holiday, meeting)
    #expect(day.content(at: at(8)) == .event(meeting, others: 1))
    #expect(day.content(at: at(11)) == .event(holiday, others: 0))
}

@Test func keepsOnlyEventsThatTouchTheDay() {
    let trip = event("trip", -20, 40)
    #expect(agenda(event("yesterday", -3, 0), event("tomorrow", 24, 25), trip).content(at: at(8)) == .event(trip, others: 0))
    #expect(agenda().content(at: at(8)) == .nothingToday)
}

@Test func anotherDayIsUnknown() {
    #expect(agenda().content(at: at(24)) == nil)
    #expect(agenda().content(at: at(-1)) == nil)
}
