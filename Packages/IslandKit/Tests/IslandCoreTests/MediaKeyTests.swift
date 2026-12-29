import Foundation
import Testing
@testable import IslandCore

@Test func readsMediaKeys() {
    #expect(MediaKey.read(0x0000_0A00)?.key == .volumeUp)
    #expect(MediaKey.read(0x0000_0A00)?.isDown == true)
    #expect(MediaKey.read(0x0003_0B00)?.key == .brightnessDown)
    #expect(MediaKey.read(0x0003_0B00)?.isDown == false)
    #expect(MediaKey.read(0x0007_0A01)?.key == .mute)
    #expect(MediaKey.read(0x0010_0A00) == nil) // Play
}

@Test func stepsLikeTheMac() {
    #expect(MediaKey.step(from: 0.5, up: true) == 9.0 / 16)
    #expect(MediaKey.step(from: 0.5, up: false) == 7.0 / 16)
    #expect(MediaKey.step(from: 0.53, up: true) == 9.0 / 16)
    #expect(MediaKey.step(from: 0.53, up: false) == 0.5)
    #expect(MediaKey.step(from: 0.4999, up: true) == 9.0 / 16)
    #expect(MediaKey.step(from: 0.5, up: true, isFine: true) == 33.0 / 64)
    #expect(MediaKey.step(from: 1, up: true) == 1)
    #expect(MediaKey.step(from: 0.01, up: false) == 0)
}

@Test func recordingNeedsTwoLooks() {
    var watch = ScreenWatch()
    let start = Date(timeIntervalSince1970: 0)
    // The third look is only a screenshot. The recording starts at 6.
    let changes = [false, true, false, true, true, true, false].enumerated().map { index, isWatched in
        watch.look(isWatched: isWatched, at: start + Double(index) * 2) ? watch.since.map { $0.timeIntervalSince(start) } ?? -1 : nil
    }
    #expect(changes == [nil, nil, nil, nil, 6, nil, -1])
}

@Test func namesTheAppThatListens() {
    #expect(MicrophoneUse.app(ofProcess: "com.hnc.Discord.helper.Renderer") == "com.hnc.Discord")
    #expect(MicrophoneUse.app(ofProcess: "com.google.Chrome.helper") == "com.google.Chrome")
    #expect(MicrophoneUse.app(ofProcess: "com.apple.QuickTimePlayerX") == "com.apple.QuickTimePlayerX")
    #expect(MicrophoneUse.app(ofProcess: "com.apple.CoreSpeech") == nil)
}
