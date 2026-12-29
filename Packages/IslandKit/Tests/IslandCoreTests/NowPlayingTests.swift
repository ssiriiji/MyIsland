import Foundation
import Testing
@testable import IslandCore

private let start = Date(timeIntervalSince1970: 1000)
private func track(_ app: MusicApp, _ state: String, duration: String = "200", position: String = "10") -> NowPlaying? {
    let fields = [state, "id1", "เพลง", "ศิลปิน", duration, position, "https://example.com/a.jpg",
                  app == .appleMusic ? "true" : ""]
    return NowPlaying(reply: fields.joined(separator: "\u{1F}") + "\n", app: app, readAt: start)
}

@Test func readsReplies() throws {
    let spotify = try #require(track(.spotify, "playing", duration: "183500", position: "1,5"))
    #expect(spotify.title == "เพลง")
    #expect(spotify.duration == 183.5)
    #expect(spotify.position == 1.5)
    #expect(track(.appleMusic, "paused")?.duration == 200)
    #expect(track(.appleMusic, "paused")?.isFavorite == true)
    #expect(spotify.isFavorite == nil)
    #expect(NowPlaying(reply: "\n", app: .spotify, readAt: start) == nil)
}

@Test func readsAndSwitchesShuffle() throws {
    func shuffling(_ text: String) -> Bool? {
        NowPlaying(reply: ["playing", "1", "a", "b", "200", "10", "", "", text].joined(separator: "\u{1F}"), app: .spotify, readAt: start)?.isShuffling
    }
    #expect(shuffling("true") == true)
    #expect(shuffling("false") == false)
    #expect(shuffling("") == nil)
    let old = try #require(track(.spotify, "playing"))
    #expect(old.isShuffling == nil)
    #expect(old.shuffled(true).isShuffling == true)
    #expect(old.shuffled(true).position == old.position)
}

@Test func positionMovesOnlyWhilePlayingAndStopsAtTheEnd() throws {
    let playing = try #require(track(.appleMusic, "playing"))
    #expect(playing.position(at: start + 5) == 15)
    #expect(playing.position(at: start + 999) == 200)
    #expect(try #require(track(.appleMusic, "paused")).position(at: start + 5) == 10)
}

@Test func formatsTime() {
    #expect(NowPlaying.clock(65.9) == "1:05")
    #expect(NowPlaying.clock(3661) == "1:01:01")
}

@Test func playingAppWins() {
    let music = track(.appleMusic, "playing"), pausedMusic = track(.appleMusic, "paused")
    let spotify = track(.spotify, "playing"), pausedSpotify = track(.spotify, "paused")
    #expect(NowPlaying.choose(current: music, report: spotify, from: .spotify) == spotify)
    #expect(NowPlaying.choose(current: music, report: pausedSpotify, from: .spotify) == music)
    #expect(NowPlaying.choose(current: music, report: pausedMusic, from: .appleMusic) == pausedMusic)
    #expect(NowPlaying.choose(current: music, report: nil, from: .spotify) == music)
    #expect(NowPlaying.choose(current: music, report: nil, from: .appleMusic) == nil)
    #expect(NowPlaying.choose(current: nil, report: pausedSpotify, from: .spotify) == pausedSpotify)
}

@Test func jumpingContinuesFromTheNewPoint() throws {
    let moved = try #require(track(.spotify, "playing", duration: "200000")).moved(to: 100, at: start + 50)
    #expect(moved.position(at: start + 53) == 103)
    #expect(moved.trackID == "id1")
    #expect(moved.moved(to: 999, at: start).position == 200)
    #expect(moved.moved(to: -5, at: start).position == 0)
}

@Test func announcesOnlyTheNextSong() throws {
    let song = try #require(track(.appleMusic, "playing")), other = try #require(track(.spotify, "playing"))
    #expect(song.notice(after: nil) == nil)
    #expect(song.notice(after: track(.appleMusic, "paused")) == nil)
    #expect(song.notice(after: other)?.text == "เพลง · ศิลปิน")
    #expect(try #require(track(.appleMusic, "paused")).notice(after: other) == nil)
}
