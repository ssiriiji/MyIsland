import AppKit

enum Haptics {
    /// Two quick taps, because a single one is easy to miss. Felt only with a finger on the trackpad.
    static func tap() {
        let performer = NSHapticFeedbackManager.defaultPerformer
        performer.perform(.levelChange, performanceTime: .now)
        Task {
            try? await Task.sleep(for: .milliseconds(60))
            performer.perform(.levelChange, performanceTime: .now)
        }
    }
}
