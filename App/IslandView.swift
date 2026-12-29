import IslandCore
import SwiftUI

struct IslandView: View {
    let model: IslandModel
    @AppStorage(SettingsKey.theme) private var theme = Theme.glass
    @AppStorage(SettingsKey.accent) private var accent = AccentChoice.theme

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    /// The glass theme with everything on. Its shape, glass and cover all grow together.
    private var isLiquid: Bool { theme == .glass && !Energy.shared.isSaving }

    var body: some View {
        // With Reduce Motion each state is a view of its own, so they fade instead of stretching.
        let isCalm = reducesMotion
        ZStack(alignment: .top) {
            island.id(isCalm ? stateName : "").transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .animation(isCalm ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.78), value: model.state)
        .animation(isCalm ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.8), value: model.layout)
        .animation(isCalm ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85), value: model.visiblePage)
        .animation(isCalm ? .easeInOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.85), value: model.dropZone)
        .animation(isCalm ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85), value: model.showsWings)
    }

    private var stateName: String {
        switch model.state {
        case .collapsed: "collapsed"
        case .notice: "notice"
        case .expanded: "expanded"
        }
    }

    private var island: some View {
        let look = look
        let isCollapsed = model.state == .collapsed
        let savesPower = Energy.shared.isSaving
        let shape = IslandShape(topRadius: look.topRadius, bottomRadius: look.bottomRadius)
        return Group {
            if isLiquid {
                LiquidGlass(isCollapsed: isCollapsed, shape: shape)
            } else {
                IslandBackground(theme: theme, isCollapsed: isCollapsed, savesPower: savesPower, shape: shape)
            }
        }
        .overlay {
            content
                .foregroundStyle(.primary)
                .environment(\.isOnGlass, isLiquid)
                .modifier(GlassTextShadow(isOn: isLiquid, isVisible: !isCollapsed))
                // First the island's size, because the cover is placed from its corner and not from the content's.
                .frame(width: look.size.width, height: look.size.height)
                .overlay(alignment: .topLeading) {
                    if isLiquid { TravelingCover(model: model) }
                }
                // What fades out keeps its old size, so without this it would show below the shrinking island.
                .clipShape(shape.bounds)
                .environment(\.colorScheme, theme == .light && !isCollapsed ? .light : .dark)
                .environment(\.islandAccent, accent.color ?? theme.accent)
                .environment(\.usesKeyboard, model.usesKeyboard)
                .environment(\.savesPower, savesPower || reducesMotion)
        }
        .frame(width: look.size.width, height: look.size.height)
    }

    private var transition: AnyTransition { isLiquid && !reducesMotion ? .reveal : .page }

    private var look: (size: CGSize, topRadius: CGFloat, bottomRadius: CGFloat) {
        let collapsed = model.collapsedSize
        switch model.state {
        case .collapsed:
            if model.showsWings {
                return (CGSize(width: collapsed.width + 2 * NotchGeometry.wingWidth, height: collapsed.height), 6, 12)
            }
            // No flare while collapsed, so the island stays hidden inside the notch.
            return (collapsed, 0, 10)
        case .notice:
            let extra = NotchGeometry.noticeExtraSize
            return (CGSize(width: collapsed.width + extra.width, height: collapsed.height + extra.height), 12, 22)
        case .expanded:
            // Straight up into the screen's edge, without a flare.
            return (model.expandedSize, 0, Theme.panelRadius)
        }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .collapsed:
            if let end = model.wingTimerEnd {
                HStack {
                    Image(systemName: "timer").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text(timerInterval: min(.now, end)...end, countsDown: true)
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .multilineTextAlignment(.trailing)
                        .frame(width: NotchGeometry.wingWidth - 8, alignment: .trailing)
                }
                .padding(.leading, 14)
                .padding(.trailing, 9)
                .transition(transition)
            } else if let agent = model.wingAgent {
                HStack {
                    Image(systemName: agent.status == .waiting ? "hand.raised.fill" : "terminal.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Circle().fill(agent.status.color).frame(width: 9, height: 9)
                }
                .padding(.horizontal, 17)
                .transition(transition)
                .accessibilityLabel("\(agent.agent.name) \(agent.status.label)")
            } else if model.showsWings {
                HStack {
                    CoverView(artwork: model.artwork, size: 22, cornerRadius: 6).opacity(isLiquid ? 0 : 1)
                    Spacer()
                    SoundBars(color: model.accent, isPlaying: true)
                }
                .padding(.horizontal, 13)
                .transition(transition)
            }
        case .notice(let notice):
            HStack(spacing: 8) {
                Image(systemName: notice.symbol).foregroundStyle(Self.tint(for: notice.symbol))
                    .frame(width: notice.level == nil ? nil : 22) // The speaker's waves would move the bar.
                if let level = notice.level { LevelBar(level: level) }
                Text(notice.text)
                    .monospacedDigit()
                    .frame(minWidth: notice.level == nil ? nil : 40, alignment: .trailing)
            }
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 24)
                .padding(.top, model.collapsedSize.height)
                .id(notice.id)
                .transition(transition)
        case .expanded:
            VStack(spacing: 0) {
                TopBar(model: model)
                page.frame(maxHeight: .infinity)
            }
            // Its final size from the start, so nothing inside moves while the island grows.
            .frame(width: model.expandedSize.width, height: model.expandedSize.height)
            .frame(maxHeight: .infinity, alignment: .top)
            .transition(transition)
        }
    }

    static func tint(for symbol: String) -> Color {
        switch symbol {
        case "hand.raised.fill", "exclamationmark.triangle.fill", "gauge.with.dots.needle.67percent": .orange
        case "checkmark.circle.fill", "battery.100percent.bolt": .green
        case "battery.0percent", "battery.25percent": .red
        default: .primary
        }
    }

    @ViewBuilder private var page: some View {
        if model.dropZone != nil {
            DropZones(model: model).transition(.page)
        } else {
            Group {
                switch model.visiblePage {
                case .home: HomeView(model: model, showsCover: !isLiquid)
                case .media: MediaView(model: model, showsCover: !isLiquid)
                case .files: FilesView(model: model)
                case .shelf: ShelfView(store: model.shelf)
                case .clipboard: ClipboardView(model: model)
                case .timer: TimerView(timer: model.timer, keepAwake: model.keepAwake)
                case .agents: AgentsView(sessions: model.agents, usage: model.usage)
                }
            }
            .padding(.horizontal, ExpandedLayout.margin)
            .padding(.top, ExpandedLayout.gap)
            .padding(.bottom, ExpandedLayout.margin)
            .transition(.page)
        }
    }
}

/// Keeps text readable on clear glass. Other themes skip it, because even an invisible shadow costs time.
private struct GlassTextShadow: ViewModifier {
    let isOn: Bool
    let isVisible: Bool

    func body(content: Content) -> some View {
        if isOn { content.shadow(color: .black.opacity(isVisible ? 0.35 : 0), radius: 3, y: 1) } else { content }
    }
}

/// How far something is turned up.
struct LevelBar: View {
    let level: Double

    var body: some View {
        GeometryReader { bar in
            Capsule().fill(.primary.opacity(0.2))
                .overlay(alignment: .leading) {
                    Capsule().fill(.primary).frame(width: bar.size.width * level)
                }
                .clipShape(.capsule)
        }
        .frame(height: 6)
    }
}

/// The top corners can curve outward into the screen edge, the bottom corners are rounded.
struct IslandShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set { (topRadius, bottomRadius) = (newValue.first, newValue.second) }
    }

    /// Nearly the same outline, for cutting content off. The GPU can do this one, so it is cheap while the size changes.
    var bounds: UnevenRoundedRectangle {
        UnevenRoundedRectangle(bottomLeadingRadius: bottomRadius, bottomTrailingRadius: bottomRadius, style: .continuous)
    }

    nonisolated func path(in rect: CGRect) -> Path {
        let left = rect.minX + topRadius, right = rect.maxX - topRadius
        // Bottom corners start early and bend gradually, like Apple's continuous corners.
        let reach = min(bottomRadius * 1.3, rect.height - topRadius, (right - left) / 2)
        let pull = reach * 0.28
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: left, y: rect.minY + topRadius), control: CGPoint(x: left, y: rect.minY))
        path.addLine(to: CGPoint(x: left, y: rect.maxY - reach))
        path.addCurve(to: CGPoint(x: left + reach, y: rect.maxY),
                      control1: CGPoint(x: left, y: rect.maxY - pull), control2: CGPoint(x: left + pull, y: rect.maxY))
        path.addLine(to: CGPoint(x: right - reach, y: rect.maxY))
        path.addCurve(to: CGPoint(x: right, y: rect.maxY - reach),
                      control1: CGPoint(x: right - pull, y: rect.maxY), control2: CGPoint(x: right, y: rect.maxY - pull))
        path.addLine(to: CGPoint(x: right, y: rect.minY + topRadius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: right, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
