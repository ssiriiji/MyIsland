import CryptoKit
import Foundation
import IslandCore

/// Gets synced lyrics from LRCLIB and keeps them on disk, so each song is asked for once.
enum LyricsService {
    private static let retryMissingAfter: TimeInterval = 7 * 24 * 60 * 60

    /// Empty when the song has no synced lyrics. Throws when offline.
    static func lines(for track: NowPlaying) async throws -> [LyricLine] {
        let title = Lyrics.searchTitle(track.title), artist = Lyrics.searchArtist(track.artist)
        let file = cacheFile(title, artist, track.duration)
        if let saved = saved(file) { return Lyrics.parse(saved) }

        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [URLQueryItem(name: "track_name", value: title),
                                 URLQueryItem(name: "artist_name", value: artist)]
        // URLComponents leaves "+" alone, which servers read as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: components.url!, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let lrc = try Lyrics.best(from: data, duration: track.duration) ?? ""

        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data(lrc.utf8).write(to: file, options: .atomic)
        return Lyrics.parse(lrc)
    }

    /// An empty file means nothing was found. That is believed for a week.
    private static func saved(_ file: URL) -> String? {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        if !text.isEmpty { return text }
        let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        return Date.now.timeIntervalSince(date) < retryMissingAfter ? text : nil
    }

    private static func cacheFile(_ title: String, _ artist: String, _ duration: TimeInterval) -> URL {
        let key = "\(title)\n\(artist)\n\(Int(duration.rounded()))".lowercased()
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return URL.cachesDirectory.appending(path: "MyIsland/WordLyrics/\(name).lrc")
    }
}
