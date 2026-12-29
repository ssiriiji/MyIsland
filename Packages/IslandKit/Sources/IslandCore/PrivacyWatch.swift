import Foundation

/// Notices when the screen starts and stops being recorded, from looks at regular times.
public struct ScreenWatch: Sendable {
    /// When it began. Nil while nobody records.
    public private(set) var since: Date?
    private var firstSeen: Date?

    public init() {}

    /// - Returns: True when `since` changed. A single look isn't enough, because a screenshot also counts for a moment.
    public mutating func look(isWatched: Bool, at now: Date) -> Bool {
        let before = since
        if !isWatched {
            (since, firstSeen) = (nil, nil)
        } else if let firstSeen {
            since = since ?? firstSeen
        } else {
            firstSeen = now
        }
        return since != before
    }
}

public enum MicrophoneUse {
    /// The app behind an audio process, or nil for the Mac's own listening for "Hey Siri" and dictation.
    /// Browsers and chat apps use the microphone in a helper, which has a longer name.
    public static func app(ofProcess id: String) -> String? {
        let ignored = ["com.apple.CoreSpeech", "com.apple.corespeechd", "com.apple.Siri", "com.apple.siri", "com.apple.assistant", "com.apple.SpeechRecognitionCore"]
        guard !id.isEmpty, !ignored.contains(where: id.hasPrefix) else { return nil }
        guard let helper = id.range(of: ".helper", options: .caseInsensitive) else { return id }
        return String(id[..<helper.lowerBound])
    }
}
