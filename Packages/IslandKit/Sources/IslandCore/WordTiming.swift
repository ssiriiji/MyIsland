import Foundation

public struct LyricWord: Equatable, Sendable {
    public let time: TimeInterval
    /// Includes the space after it.
    public let text: String

    public init(time: TimeInterval, text: String) {
        self.time = time
        self.text = text
    }
}

extension LyricLine {
    /// How much of the line has been sung, from 0 to 1. Estimated when the words have no times.
    public func progress(at position: TimeInterval, nextLine: TimeInterval?) -> Double {
        guard !text.isEmpty, position > time else { return 0 }
        let limit = nextLine ?? .infinity
        guard words.count > 1 else {
            return min(1, (position - time) / estimatedLength(nextLine: nextLine))
        }
        let total = Double(words.reduce(0) { $0 + $1.text.count })
        var sung = 0.0
        for (index, word) in words.enumerated() {
            guard position > word.time else { break }
            let end = index + 1 < words.count ? words[index + 1].time : min(limit, word.time + 0.6)
            sung += Double(word.text.count) * min(1, (position - word.time) / max(0.05, end - word.time))
        }
        return min(1, sung / total)
    }
}

extension LyricLine {
    /// The times where `progress` changes speed. Between them it moves evenly.
    public func progressSteps(nextLine: TimeInterval?) -> [TimeInterval] {
        guard words.count > 1, let last = words.last else { return [time, time + estimatedLength(nextLine: nextLine)] }
        return words.map(\.time) + [max(last.time + 0.05, min(nextLine ?? .infinity, last.time + 0.6))]
    }

    private func estimatedLength(nextLine: TimeInterval?) -> TimeInterval {
        min(max(1, Double(text.count) * 0.16), max(0.3, (nextLine ?? .infinity) - time))
    }
}

extension Lyrics {
    /// Turns LRCLIB's word-timed file into LRC with word times, "[00:01.00]<00:01.00>one <00:01.50>two".
    /// The file is YAML, but always in the same simple layout. Nil when it looks different.
    public static func wordTimedLRC(from file: String) -> String? {
        struct Entry { var text = ""; var start: Double?; var end: Double?; var words: [Entry] = [] }
        var lines: [Entry] = []
        var isInLines = false, isInWord = false
        for row in file.split(whereSeparator: \.isNewline).map(String.init) {
            if !isInLines { isInLines = row == "lines:"; continue }
            if let first = row.first, first != " ", first != "-" { break } // The next section, a plain copy.
            if row.hasPrefix("- text:") {
                lines.append(Entry(text: scalar(row.dropFirst(7))))
                isInWord = false
            } else if row.hasPrefix("  - text:"), !lines.isEmpty {
                lines[lines.count - 1].words.append(Entry(text: scalar(row.dropFirst(9))))
                isInWord = true
            } else if let match = row.wholeMatch(of: /\s+(start|end)_ms: (\d+)/), !lines.isEmpty, let ms = Double(match.2) {
                let last = lines.count - 1
                if isInWord, match.1 == "start" {
                    lines[last].words[lines[last].words.count - 1].start = ms / 1000
                } else if !isInWord {
                    if match.1 == "start" { lines[last].start = ms / 1000 } else { lines[last].end = ms / 1000 }
                }
            } else if row.wholeMatch(of: /\s+words:.*/) == nil, row.wholeMatch(of: /\s+end_ms:.*/) == nil {
                return nil // Text folded over several rows.
            }
        }
        var output: [String] = []
        for (index, line) in lines.enumerated() {
            guard let start = line.start else { return nil }
            let words = line.words.filter { $0.start != nil }
            let body = words.count > 1 ? words.map { "<\(stamp($0.start!))>\($0.text)" }.joined() : line.text
            output.append("[\(stamp(start))]\(body)")
            // An empty line marks a long break.
            if let end = line.end, index + 1 < lines.count, let next = lines[index + 1].start, next - end > 4 {
                output.append("[\(stamp(end))]")
            }
        }
        return output.isEmpty ? nil : output.joined(separator: "\n")
    }

    static func stamp(_ seconds: Double) -> String {
        let hundredths = Int((seconds * 100).rounded())
        return String(format: "%02d:%02d.%02d", hundredths / 6000, hundredths / 100 % 60, hundredths % 100)
    }

    private static func scalar(_ raw: Substring) -> String {
        let text = raw.hasPrefix(" ") ? raw.dropFirst() : raw
        if text.count >= 2, text.first == "'", text.last == "'" {
            return text.dropFirst().dropLast().replacingOccurrences(of: "''", with: "'")
        }
        if text.count >= 2, text.first == "\"", text.last == "\"" {
            return (try? JSONDecoder().decode(String.self, from: Data(text.utf8))) ?? String(text.dropFirst().dropLast())
        }
        return String(text)
    }
}
