import Testing
@testable import IslandCore

private func battery(_ percent: Int) -> PowerStatus {
    PowerStatus(percent: percent, isPluggedIn: false, isCharging: false)
}
private func charging(_ percent: Int) -> PowerStatus {
    PowerStatus(percent: percent, isPluggedIn: true, isCharging: true)
}

@Test func pluggingInAndOutNotifies() {
    #expect(charging(50).notice(after: battery(50))?.text == "เสียบปลั๊กแล้ว 50%")
    #expect(battery(50).notice(after: charging(50))?.text == "ถอดปลั๊กแล้ว 50%")
}

@Test func lowBatteryNotifiesOncePerLevel() {
    #expect(battery(20).notice(after: battery(21))?.text == "แบตเหลือ 20%")
    #expect(battery(19).notice(after: battery(20)) == nil)
    #expect(battery(9).notice(after: battery(12))?.text == "แบตเหลือ 9%")
}

@Test func fullNotifiesOnce() {
    #expect(charging(100).notice(after: charging(99))?.text == "ชาร์จเต็มแล้ว")
    let idle = PowerStatus(percent: 100, isPluggedIn: true, isCharging: false)
    #expect(idle.notice(after: charging(100)) == nil)
}

@Test func ordinaryChangesStayQuiet() {
    #expect(charging(51).notice(after: charging(50)) == nil)
    #expect(charging(15).notice(after: charging(9)) == nil)
    #expect(battery(70).notice(after: battery(71)) == nil)
}
