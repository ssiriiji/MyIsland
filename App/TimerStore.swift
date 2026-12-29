import AppKit
import IslandCore

/// Runs the countdown, and says when it is over.
@Observable
final class TimerStore {
    private(set) var countdown = Countdown()
    @ObservationIgnored var onFinish: () -> Void = {}
    @ObservationIgnored private var task: Task<Void, Never>?

    func start(minutes: Int) { change { $0.start(TimeInterval(minutes * 60), at: .now) } }
    func addMinute() { change { $0.add(60, at: .now) } }
    func cancel() { change { $0.cancel() } }

    func togglePause() {
        change { if $0.isRunning { $0.pause(at: .now) } else { $0.resume(at: .now) } }
    }

    private func change(_ edit: (inout Countdown) -> Void) {
        edit(&countdown)
        task?.cancel()
        guard countdown.isRunning else { return }
        let left = countdown.remaining(at: .now)
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(left)) // Counts on while the Mac sleeps.
            guard !Task.isCancelled, let self else { return }
            self.countdown.cancel()
            self.onFinish()
        }
    }
}

/// Keeps the Mac and its display from sleeping on their own. Off again when the app quits.
@Observable
final class KeepAwake {
    @ObservationIgnored private var activity: NSObjectProtocol?
    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            if isOn {
                activity = ProcessInfo.processInfo.beginActivity(
                    options: [.idleDisplaySleepDisabled, .idleSystemSleepDisabled], reason: "Keep Awake in MyIsland")
            } else if let activity {
                ProcessInfo.processInfo.endActivity(activity)
                self.activity = nil
            }
        }
    }
}
