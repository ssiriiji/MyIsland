import Testing
@testable import IslandCore

@Test func onlyAutomaticFollowsTheMac() {
    #expect(PowerMode.allCases.map { $0.saves(isLowPowerMode: true) } == [true, true, false])
    #expect(PowerMode.allCases.map { $0.saves(isLowPowerMode: false) } == [false, true, false])
}
