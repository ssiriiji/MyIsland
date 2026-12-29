import Foundation

public enum MusicApp: String, CaseIterable, Sendable {
    case appleMusic = "com.apple.Music"
    case spotify = "com.spotify.client"
}

/// A track, and where it was at one moment.
public struct NowPlaying: Equatable, Sendable {
    /// Separates the fields in a script's reply. It doesn't occur in titles.
    public static let separator: Character = "\u{1F}"

    public let app: MusicApp
    public let trackID: String
    public let title: String
    public let artist: String
    public let duration: TimeInterval
    public private(set) var position: TimeInterval
    public let isPlaying: Bool
    public let artworkURL: URL?
    /// Nil when the app cannot mark favorites.
    public private(set) var isFavorite: Bool?
    /// Nil when the app can't play what is on in random order.
    public private(set) var isShuffling: Bool?
    /// When `position` was read.
    public private(set) var readAt: Date

    /// Reads "state, id, title, artist, duration, position, artwork address, favorite, shuffling". The last may be left out. Nil when nothing is loaded.
    public init?(reply: String, app: MusicApp, readAt: Date) {
        let fields = reply.trimmingCharacters(in: .newlines)
            .split(separator: Self.separator, omittingEmptySubsequences: false).map(String.init)
        guard (8...9).contains(fields.count), !fields[2].isEmpty else { return nil }
        // Some regions write decimals with a comma.
        func number(_ text: String) -> Double { Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        self.app = app
        isPlaying = fields[0] == "playing"
        trackID = fields[1]
        title = fields[2]
        artist = fields[3]
        // Spotify counts the length in milliseconds.
        duration = app == .spotify ? number(fields[4]) / 1000 : number(fields[4])
        position = number(fields[5])
        artworkURL = URL(string: fields[6])
        isFavorite = Bool(fields[7])
        isShuffling = fields.count > 8 ? Bool(fields[8]) : nil
        self.readAt = readAt
    }

    public func position(at date: Date) -> TimeInterval {
        let moved = isPlaying ? max(0, date.timeIntervalSince(readAt)) : 0
        let now = max(0, position + moved)
        return duration > 0 ? min(now, duration) : now
    }

    /// The same track after jumping to another point.
    public func moved(to position: TimeInterval, at date: Date) -> NowPlaying {
        var copy = self
        copy.position = min(max(0, position), duration)
        copy.readAt = date
        return copy
    }

    /// The same track after random order was switched.
    public func shuffled(_ on: Bool) -> NowPlaying {
        var copy = self
        copy.isShuffling = on
        return copy
    }

    /// The same track after it was liked, or once that is known.
    public func favorited(_ on: Bool?) -> NowPlaying {
        var copy = self
        copy.isFavorite = on
        return copy
    }

    /// Announces the next song. Starting the app or resuming a song is not worth a notice.
    public func notice(after old: NowPlaying?) -> IslandNotice? {
        guard isPlaying, let old, (old.app, old.trackID) != (app, trackID) else { return nil }
        return IslandNotice(id: "song", priority: 2, text: artist.isEmpty ? title : "\(title) · \(artist)",
                            symbol: "music.note", duration: .milliseconds(2500))
    }

    public static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    /// What to show after one app reports. A paused app doesn't replace another one.
    public static func choose(current: NowPlaying?, report: NowPlaying?, from app: MusicApp) -> NowPlaying? {
        if let report, report.isPlaying || current == nil { return report }
        return current?.app == app ? report : current
    }
}
