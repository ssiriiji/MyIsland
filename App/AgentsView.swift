import IslandCore
import SwiftUI

extension AgentSession.Status {
    var color: Color {
        switch self {
        case .working: .blue
        case .waiting: .orange
        case .done: .green
        }
    }
}

struct AgentsView: View {
    let sessions: [AgentSession]
    /// Nil when pets are turned off.
    let pets: PetHouse?
    let usage: AgentUsage.Summary

    var body: some View {
        VStack(spacing: 12) {
            if !usage.limits.isEmpty { limits }
            if sessions.isEmpty {
                Text("ยังไม่มีงานจาก Claude Code หรือ Codex")
                    .font(.detail)
                    .foregroundStyle(.description)
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 8) { ForEach(sessions) { row($0) } }
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var limits: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(usage.agents, id: \.self) { agent in
                VStack(alignment: .leading, spacing: 8) {
                    Label(agent.name, systemImage: agent == .claude ? "sparkle" : "chevron.left.forwardslash.chevron.right")
                        .font(.heading)
                    ForEach(usage.limits.filter { $0.agent == agent }) { QuotaBar(limit: $0.limit) }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .tile()
            }
        }
    }

    private func row(_ session: AgentSession) -> some View {
        HStack(spacing: 8) {
            if let pets { PetView(pet: pets[session.id], status: session.status) }
            Circle().fill(session.status.color).frame(width: 8, height: 8)
            Text(session.project).font(.heading).lineLimit(1).truncationMode(.middle)
            Text(session.agent.name).font(.detail).foregroundStyle(.description)
            Spacer(minLength: 6)
            if let context = usage.context[session.id] {
                let color: Color = context >= 95 ? .red : context >= 80 ? .orange : .primary
                HStack(spacing: 4) {
                    if context >= 80 { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color).accessibilityHidden(true) }
                    Text("context \(Int(context.rounded()))%").monospacedDigit().foregroundStyle(.signal(color))
                }
                .font(.detail)
            }
            Text(session.status.label).font(.detail).foregroundStyle(.signal(session.status.color))
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .card(cornerRadius: 10)
        .accessibilityElement(children: .combine)
    }
}

/// How much of a plan's limit is left, and when it starts over.
private struct QuotaBar: View {
    let limit: AgentUsage.Limit

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(limit.label).foregroundStyle(.description)
                if let resets { Text("เริ่มใหม่ \(resets)").foregroundStyle(.description).lineLimit(1) }
                Spacer(minLength: 4)
                Text("เหลือ \(limit.remaining)%").foregroundStyle(.signal(color)).monospacedDigit()
            }
            .font(.detail)
            GeometryReader { bar in
                Capsule().fill(.primary.opacity(0.14))
                    .overlay(alignment: .leading) {
                        Capsule().fill(color).frame(width: bar.size.width * CGFloat(limit.remaining) / 100)
                    }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .combine)
    }

    private var resets: String? {
        limit.resets.map { seconds in
            let date = Date(timeIntervalSince1970: seconds)
            let time = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
            return date.formatted((Calendar.current.isDateInToday(date) ? time : time.weekday(.abbreviated).day())
                .locale(Locale(identifier: "th_TH")))
        }
    }

    private var color: Color {
        limit.remaining <= 5 ? .red : limit.remaining <= 20 ? .orange : .green
    }
}
