import Foundation

/// One Claude Code or Codex session, as last reported by its hooks.
public struct AgentSession: Equatable, Sendable, Identifiable {
    public enum Agent: String, Sendable {
        case claude, codex
        public var name: String { self == .claude ? "Claude" : "Codex" }
    }

    public enum Status: Sendable {
        case working, waiting, done

        public var label: String {
            switch self {
            case .working: "กำลังทำงาน"
            case .waiting: "รออนุมัติ"
            case .done: "เสร็จแล้ว"
            }
        }
    }

    public let id: String
    public let agent: Agent
    public let project: String
    public let status: Status
    public let updatedAt: Date

    /// Reads a report from agent-hook.sh. Nil when the session ended or the report isn't understood.
    public init?(report: Data) {
        struct Report: Decodable {
            let agent, session, event, cwd: String
            let time: TimeInterval
        }
        guard let report = try? JSONDecoder().decode(Report.self, from: report),
              let agent = Agent(rawValue: report.agent) else { return nil }
        switch report.event {
        case "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure": status = .working
        case "PermissionRequest": status = .waiting
        case "Stop", "StopFailure", "Interrupt": status = .done
        default: return nil
        }
        self.agent = agent
        id = "\(report.agent)-\(report.session)"
        project = report.cwd.split(separator: "/").last.map(String.init) ?? "/"
        updatedAt = Date(timeIntervalSince1970: report.time)
    }

    /// Finished work stays briefly. Anything silent for long has probably been closed.
    public func isCurrent(at date: Date) -> Bool {
        date.timeIntervalSince(updatedAt) < (status == .done ? 10 * 60 : 60 * 60)
    }

    /// The notice for a change of status, or nil if it isn't worth interrupting for.
    public func notice(after old: AgentSession?) -> IslandNotice? {
        guard status != old?.status else { return nil }
        switch status {
        case .working: return nil
        case .waiting:
            return IslandNotice(id: id, priority: 8, text: "\(agent.name) รออนุมัติ · \(project)",
                                symbol: "hand.raised.fill", duration: .seconds(6))
        case .done:
            // Without an earlier status there was nothing to finish.
            guard old != nil else { return nil }
            return IslandNotice(id: id, priority: 4, text: "\(agent.name) เสร็จแล้ว · \(project)",
                                symbol: "checkmark.circle.fill", duration: .seconds(4))
        }
    }

    /// Waiting first, then working, then done, newest first within each.
    public static func sorted(_ sessions: [AgentSession]) -> [AgentSession] {
        func rank(_ status: Status) -> Int { status == .waiting ? 0 : status == .working ? 1 : 2 }
        return sessions.sorted { (rank($0.status), $1.updatedAt, $0.id) < (rank($1.status), $0.updatedAt, $1.id) }
    }
}
