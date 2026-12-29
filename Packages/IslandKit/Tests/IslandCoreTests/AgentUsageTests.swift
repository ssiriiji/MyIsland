import Foundation
import Testing
@testable import IslandCore

private let now = Date(timeIntervalSince1970: 1000)
private func usage(_ used: Double, resets: Int = 5000, session: String = "a", context: String = "42.4") throws -> AgentUsage {
    try JSONDecoder().decode(AgentUsage.self, from: Data(
        #"{"agent":"claude","session":"\#(session)","context":\#(context),"limits":[{"minutes":300,"used":\#(used),"resets":\#(resets)}]}"#.utf8))
}

@Test func usageKeepsTheLatestNumbers() throws {
    let all = try [usage(30), usage(50, session: "b", context: "null"), usage(90, resets: 900, session: "c")]
    let summary = AgentUsage.Summary(all, at: now)
    #expect(summary.limits.map(\.limit.used) == [50])
    #expect(summary.context == ["claude-a": 42.4, "claude-c": 42.4])
    #expect(AgentUsage.Summary(try [usage(50), usage(3, resets: 9000)], at: now).limits.first?.limit.used == 3)
}

@Test func usageNoticesOncePerLevel() throws {
    func summary(_ used: Double) throws -> AgentUsage.Summary { AgentUsage.Summary([try usage(used)], at: now) }
    #expect(try summary(81).notices(after: summary(79)).map(\.text) == ["Claude 5 ชม. เหลือ 19%"])
    #expect(try summary(85).notices(after: summary(81)).isEmpty)
    #expect(try summary(96).notices(after: summary(94)).count == 1)
    #expect(try summary(90).notices(after: AgentUsage.Summary()).isEmpty)
}
