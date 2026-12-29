import Foundation

/// Usage percentages from one session.
public struct AgentUsage: Decodable, Equatable, Sendable {
    public struct Limit: Decodable, Equatable, Sendable {
        /// The length of the period, such as 300 for five hours.
        public let minutes: Int
        public let used: Double
        /// When it starts over, in seconds since 1970.
        public let resets: TimeInterval?

        /// What is left, in whole percent.
        public var remaining: Int { Int((100 - min(max(used, 0), 100)).rounded()) }

        public var label: String {
            switch minutes {
            case ..<60: "\(minutes) นาที"
            case ..<1440: "\(minutes / 60) ชม."
            case 10080: "สัปดาห์"
            case 40000...46000: "เดือน"
            default: "\(minutes / 1440) วัน"
            }
        }
    }

    public let agent: String
    public let session: String
    /// How full the conversation is.
    public let context: Double?
    public let limits: [Limit]

    /// All sessions together. The limits belong to the account, so each appears once.
    public struct Summary: Equatable, Sendable {
        public struct Entry: Equatable, Sendable, Identifiable {
            public let agent: AgentSession.Agent
            public let limit: Limit
            public var id: String { "usage-\(agent.rawValue)-\(limit.minutes)" }
        }

        public private(set) var context: [AgentSession.ID: Double] = [:]
        public private(set) var limits: [Entry] = []

        public var agents: [AgentSession.Agent] { [.claude, .codex].filter { agent in limits.contains { $0.agent == agent } } }

        public init() {}

        public init(_ usages: [AgentUsage], at now: Date) {
            var best: [String: Entry] = [:]
            for usage in usages {
                guard let agent = AgentSession.Agent(rawValue: usage.agent) else { continue }
                context["\(usage.agent)-\(usage.session)"] = usage.context
                // A period that is over says nothing about the current one.
                for limit in usage.limits where limit.resets.map({ $0 > now.timeIntervalSince1970 }) ?? true {
                    let entry = Entry(agent: agent, limit: limit)
                    if let known = best[entry.id], !Self.isNewer(limit, than: known.limit) { continue }
                    best[entry.id] = entry
                }
            }
            limits = best.values.sorted { ($0.agent.rawValue, $0.limit.minutes) < ($1.agent.rawValue, $1.limit.minutes) }
        }

        /// Quiet sessions keep old numbers. Within one period use only grows, so the highest is the latest.
        private static func isNewer(_ new: Limit, than old: Limit) -> Bool {
            let (newReset, oldReset) = (new.resets ?? 0, old.resets ?? 0)
            // The same period can be reported a little differently.
            return abs(newReset - oldReset) > 120 ? newReset > oldReset : new.used > old.used
        }

        /// One notice each time a limit has 20% or 5% left.
        public func notices(after old: Summary) -> [IslandNotice] {
            limits.compactMap { entry in
                guard let before = old.limits.first(where: { $0.id == entry.id })?.limit.used,
                      [80.0, 95.0].contains(where: { before < $0 && entry.limit.used >= $0 }) else { return nil }
                return IslandNotice(id: entry.id, priority: 6,
                                    text: "\(entry.agent.name) \(entry.limit.label) เหลือ \(entry.limit.remaining)%",
                                    symbol: "gauge.with.dots.needle.67percent", duration: .seconds(5))
            }
        }
    }
}
