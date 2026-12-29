import Foundation
import Testing
@testable import IslandCore

@Test func readsLRC() {
    let lines = Lyrics.parse("[ar:ศิลปิน]\n[00:10.40] บรรทัดแรก\r\n[01:05.5][00:20.00]ซ้ำ\n[00:15.00]\nไม่มีเวลา")
    #expect(lines == [LyricLine(time: 10.4, text: "บรรทัดแรก"), LyricLine(time: 15, text: ""),
                      LyricLine(time: 20, text: "ซ้ำ"), LyricLine(time: 65.5, text: "ซ้ำ")])
}

@Test func findsTheCurrentLine() {
    let lines = [LyricLine(time: 10, text: "a"), LyricLine(time: 20, text: "b")]
    #expect(Lyrics.index(at: 5, in: lines) == nil)
    #expect(Lyrics.index(at: 10, in: lines) == 0)
    #expect(Lyrics.index(at: 99, in: lines) == 1)
}

@Test func picksTheClosestSyncedVersion() throws {
    let data = Data(#"[{"duration":263,"syncedLyrics":"long"},{"duration":200,"syncedLyrics":null},{"duration":202,"syncedLyrics":"far"},{"duration":201,"syncedLyrics":"near"}]"#.utf8)
    #expect(try Lyrics.best(from: data, duration: 200.4) == "near")
    #expect(try Lyrics.best(from: data, duration: 230) == nil)
}

@Test func cleansTitlesAndArtists() {
    #expect(Lyrics.searchTitle("Shape of You - Remastered 2011") == "Shape of You")
    #expect(Lyrics.searchTitle("Song (feat. Someone) [Official Audio]") == "Song")
    #expect(Lyrics.searchTitle("ลาลาลอย (100%)") == "ลาลาลอย (100%)")
    #expect(Lyrics.searchTitle("Anti-Hero") == "Anti-Hero")
    #expect(Lyrics.searchArtist("A, B") == "A")
}

private let wordFile = """
version: '1.0'
metadata:
  title: x
lines:
- text: I've been
  start_ms: 1000
  end_ms: 2000
  words:
  - text: 'I''ve '
    start_ms: 1000
  - text: been
    start_ms: 1500
- text: "ไทย: \\"คำ\\""
  start_ms: 9000
  end_ms: 9900
  words:
  - text: ไทย
    start_ms: 9000
plain: |-
  I've been
"""

@Test func readsWordTimes() throws {
    let lines = Lyrics.parse(try #require(Lyrics.wordTimedLRC(from: wordFile)))
    #expect(lines.map(\.text) == ["I've been", "", "ไทย: \"คำ\""])
    #expect(lines[0].words == [LyricWord(time: 1, text: "I've "), LyricWord(time: 1.5, text: "been")])
    #expect(lines[1].time == 2)
    #expect(Lyrics.wordTimedLRC(from: "lines:\n- text: folded\n    over rows\n  start_ms: 1") == nil)
}

@Test func progressFollowsWordsOrIsEstimated() {
    let words = LyricLine(time: 1, text: "ab cd", words: [LyricWord(time: 1, text: "ab "), LyricWord(time: 3, text: "cd")])
    #expect(words.progress(at: 0.5, nextLine: nil) == 0)
    #expect(abs(words.progress(at: 3, nextLine: 4) - 0.6) < 0.001)
    #expect(words.progress(at: 3.9, nextLine: 4) == 1)
    let plain = LyricLine(time: 10, text: "0123456789")
    #expect(plain.progress(at: 11, nextLine: 12) == 0.625)
    #expect(plain.progress(at: 10.5, nextLine: 11) == 0.5)
    #expect(words.progressSteps(nextLine: 9) == [1, 3, 3.6])
    #expect(plain.progressSteps(nextLine: nil) == [10, 11.6])
    #expect(abs(plain.progress(at: 11.6, nextLine: nil) - 1) < 0.001)
}

@Test func prefersWordTimesWhenAboutAsClose() throws {
    func reply(_ duration: Double) throws -> Data {
        try JSONSerialization.data(withJSONObject: [["duration": 200, "syncedLyrics": "[00:01.00]plain"],
            ["duration": duration, "syncedLyrics": "x", "hasWordSync": true, "lyricsfile": wordFile]])
    }
    #expect(try Lyrics.best(from: reply(200.8), duration: 200)?.contains("<") == true)
    #expect(try Lyrics.best(from: reply(202.5), duration: 200) == "[00:01.00]plain")
}
