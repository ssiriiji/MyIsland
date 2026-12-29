import Foundation
import Testing
@testable import IslandCore

private func session(_ event: String, id: String = "s1", time: Int = 1000) -> AgentSession? {
    AgentSession(report: Data(#"{"agent":"claude","session":"\#(id)","event":"\#(event)","cwd":"/Users/me/My App","time":\#(time)}"#.utf8))
}

@Test func readsReports() throws {
    let working = try #require(session("UserPromptSubmit"))
    #expect(working.project == "My App")
    #expect(working.status == .working)
    #expect(session("PermissionRequest")?.status == .waiting)
    #expect(session("Stop")?.status == .done)
    #expect(session("SessionEnd") == nil)
    #expect(AgentSession(report: Data("half a fi".utf8)) == nil)
}

@Test func noticesOnlyMatterWhenStatusChanges() {
    let working = session("PostToolUse"), waiting = session("PermissionRequest"), done = session("Stop")
    #expect(waiting?.notice(after: working)?.text == "Claude รออนุมัติ · My App")
    #expect(waiting?.notice(after: waiting) == nil)
    #expect(done?.notice(after: working)?.priority == 4)
    #expect(done?.notice(after: nil) == nil)
    #expect(working?.notice(after: waiting) == nil)
}

@Test func oldSessionsExpireAndWaitingComesFirst() throws {
    let done = try #require(session("Stop", id: "d", time: 3000)), waiting = try #require(session("PermissionRequest", id: "w"))
    let older = try #require(session("PostToolUse", id: "o", time: 1000)), newer = try #require(session("PostToolUse", id: "n", time: 2000))
    #expect(AgentSession.sorted([done, older, newer, waiting]).map(\.id) == ["claude-w", "claude-n", "claude-o", "claude-d"])
    #expect(done.isCurrent(at: Date(timeIntervalSince1970: 3000 + 599)))
    #expect(!done.isCurrent(at: Date(timeIntervalSince1970: 3000 + 601)))
}
