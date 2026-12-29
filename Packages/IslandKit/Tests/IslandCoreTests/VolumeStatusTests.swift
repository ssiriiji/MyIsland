import Testing
@testable import IslandCore

@Test func volumeNoticeShowsTheLevel() {
    let half = VolumeStatus(level: 0.5, isMuted: false)
    #expect(half.notice.text == "50%")
    #expect(half.notice.level == 0.5)
    #expect(half.symbol == "speaker.wave.2.fill")
    #expect(VolumeStatus(level: 0, isMuted: false).symbol == "speaker.fill")
    #expect(VolumeStatus(level: 1.2, isMuted: false).percent == 100)
}

@Test func mutedVolumeShowsAnEmptyBar() {
    let muted = VolumeStatus(level: 0.8, isMuted: true)
    #expect(muted.notice.level == 0)
    #expect(muted.symbol == "speaker.slash.fill")
}

@Test func tinyVolumeChangesAreEqual() {
    #expect(VolumeStatus(level: 0.5, isMuted: false) == VolumeStatus(level: 0.501, isMuted: false))
}

@Test func lowBatteryComesBeforeVolume() throws {
    var arbiter = IslandArbiter()
    let volume = VolumeStatus(level: 0.5, isMuted: false).notice
    let low = try #require(PowerStatus(percent: 10, isPluggedIn: false, isCharging: false)
        .notice(after: PowerStatus(percent: 11, isPluggedIn: false, isCharging: false)))
    arbiter.post(volume)
    #expect(arbiter.state == .notice(volume))
    arbiter.post(low)
    #expect(arbiter.state == .notice(low))
}
