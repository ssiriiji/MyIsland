import AppKit
import EventKit
import IslandCore

/// Reads today's events from the Mac's calendars, for the date on the Home page. They stay in memory only.
final class CalendarService {
    /// Nil when the events can't be read or aren't wanted.
    var onChange: ((Agenda?) -> Void)?
    private let reader = CalendarReader()
    private var isOn = false
    private var isAsking = false
    private var task: Task<Void, Never>?

    init() {
        for name in [Notification.Name.EKEventStoreChanged, .NSCalendarDayChanged] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    static var isDenied: Bool { [.denied, .restricted, .writeOnly].contains(EKEventStore.authorizationStatus(for: .event)) }

    func use(isOn: Bool) {
        guard isOn != self.isOn else { return }
        self.isOn = isOn
        refresh()
    }

    /// The date has come into view. The first time, macOS asks for permission.
    func dateAppeared() {
        guard isOn, !isAsking, EKEventStore.authorizationStatus(for: .event) == .notDetermined else { return refresh() }
        isAsking = true
        Task {
            await reader.askForAccess()
            isAsking = false
            refresh()
        }
    }

    private func refresh() {
        task?.cancel()
        guard isOn, EKEventStore.authorizationStatus(for: .event) == .fullAccess else { onChange?(nil); return }
        task = Task { [weak self, reader] in
            let agenda = await reader.today()
            if !Task.isCancelled { self?.onChange?(agenda) }
        }
    }
}

extension Agenda {
    /// For previews. It never holds real events.
    static var sample: Agenda? {
        guard let day = Calendar.current.dateInterval(of: .day, for: .now) else { return nil }
        return Agenda(day: day, events: [CalendarEvent(title: "ประชุมทีม", start: day.end - 5400, end: day.end - 1800, color: RGB(0.2, 0.5, 0.95))])
    }
}

/// Keeps the reading, which can be slow, off the main thread.
private actor CalendarReader {
    private lazy var store = EKEventStore()

    func askForAccess() async {
        _ = try? await EKEventStore().requestFullAccessToEvents()
        store = EKEventStore() // One made before the permission sees nothing.
    }

    func today() -> Agenda? {
        guard let day = Calendar.current.dateInterval(of: .day, for: .now) else { return nil }
        let found = store.events(matching: store.predicateForEvents(withStart: day.start, end: day.end, calendars: nil))
        return Agenda(day: day, events: found.compactMap { event -> CalendarEvent? in
            let isDeclined = event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } == true
            guard event.status != .canceled, !isDeclined, let start = event.startDate, let end = event.endDate else { return nil }
            let color = event.calendar?.color.usingColorSpace(.sRGB) ?? NSColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1)
            return CalendarEvent(title: event.title ?? "", start: start, end: end, isAllDay: event.isAllDay,
                                 color: RGB(color.redComponent, color.greenComponent, color.blueComponent))
        })
    }
}
