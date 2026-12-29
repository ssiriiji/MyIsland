import Foundation
import Testing
@testable import IslandCore

private let now = Date(timeIntervalSince1970: 0)

@Test func countdownPausesAndResumes() {
    var countdown = Countdown()
    #expect(!countdown.isActive)
    countdown.start(60, at: now)
    #expect(countdown.remaining(at: now + 20) == 40)
    countdown.pause(at: now + 20)
    #expect(countdown.isActive && !countdown.isRunning)
    #expect(countdown.remaining(at: now + 500) == 40)
    countdown.resume(at: now + 500)
    #expect(countdown.endsAt == now + 540)
    #expect(countdown.remaining(at: now + 999) == 0)
    countdown.cancel()
    #expect(!countdown.isActive)
}

@Test func countdownCanBeExtended() {
    var countdown = Countdown()
    countdown.add(60, at: now)
    #expect(!countdown.isActive)
    countdown.start(60, at: now)
    countdown.add(60, at: now)
    #expect(countdown.remaining(at: now) == 120)
    countdown.pause(at: now + 30)
    countdown.add(60, at: now)
    #expect(countdown.remaining(at: now) == 150)
}
