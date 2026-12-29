import Foundation

public struct LyricLine: Equatable, Sendable {
    public let time: TimeInterval
    /// Empty during a break without singing.
    public let text: String
    /// Empty when only the whole line has a time.
    public let words: [LyricWord]

    public init(time: TimeInterval, text: String, words: [LyricWord] = []) {
        self.words = words
        self.time = time
        self.text = text
    }
}

public enum Lyrics {
    /// Reads the LRC format, "[01:23.45] words". One line can carry several times.
    public static func parse(_ lrc: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for row in lrc.split(whereSeparator: \.isNewline) {
            var rest = row[...]
            var times: [TimeInterval] = []
            while let match = rest.prefixMatch(of: /\s*\[(\d+):(\d+(?:[.:]\d+)?)\]/) {
                let seconds = Double(match.2.replacingOccurrences(of: ":", with: ".")) ?? 0
                times.append((Double(match.1) ?? 0) * 60 + seconds)
                rest = rest[match.range.upperBound...]
            }
            let words = rest.matches(of: /<(\d+):(\d+(?:\.\d+)?)>([^<]*)/).map {
                LyricWord(time: (Double($0.1) ?? 0) * 60 + (Double($0.2) ?? 0), text: String($0.3))
            }
            let text = (words.isEmpty ? String(rest) : words.map(\.text).joined()).trimmingCharacters(in: .whitespaces)
            lines += times.map { LyricLine(time: $0, text: text, words: words) }
        }
        return lines.sorted { $0.time < $1.time }
    }

    /// The line being sung, or nil before the first one.
    public static func index(at position: TimeInterval, in lines: [LyricLine]) -> Int? {
        lines.lastIndex { $0.time <= position }
    }

    /// Picks the synced version closest in length from LRCLIB's search reply, preferring one with word times
    /// when it is about as close. A version that differs more would run out of step.
    public static func best(from data: Data, duration: TimeInterval) throws -> String? {
        struct Match: Decodable {
            let duration: Double?
            let syncedLyrics: String?
            let hasWordSync: Bool?
            let lyricsfile: String?
        }
        func distance(_ match: Match) -> Double { abs((match.duration ?? .infinity) - duration) }
        let matches = try JSONDecoder().decode([Match].self, from: data)
            .filter { $0.syncedLyrics?.isEmpty == false && distance($0) <= 3 }
            .sorted { distance($0) < distance($1) }
        guard let closest = matches.first else { return nil }
        let wordTimed = matches.lazy.filter { $0.hasWordSync == true && distance($0) <= distance(closest) + 1 }
            .compactMap { $0.lyricsfile.flatMap(wordTimedLRC) }.first { $0.contains("<") }
        return wordTimed ?? closest.syncedLyrics
    }

    /// Removes extras that keep a search from matching, such as "(feat. X)" and "- Remastered 2011".
    public static func searchTitle(_ title: String) -> String {
        let cleaned = title
            .replacing(/(?i)\s*[\(\[](feat|ft|with|prod|remaster|from|official)[^\)\]]*[\)\]]/, with: "")
            .replacing(/(?i)\s+-\s+[^-]*(remaster|version|edit|mix|live|from)[^-]*$/, with: "")
            .trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? title : cleaned
    }

    /// The first artist, since services list the others differently.
    public static func searchArtist(_ artist: String) -> String {
        artist.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? artist
    }
}
