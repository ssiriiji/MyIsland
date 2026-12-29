import IslandCore
import SwiftUI

/// The band beside the notch, which holds notices, and the row of tabs below it.
struct TopBar: View {
    let model: IslandModel
    @AppStorage(SettingsKey.tabNames) private var showsNames = true
    @AppStorage(SettingsKey.mirror) private var showsMirror = true
    @Environment(\.islandAccent) private var tint
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Namespace private var tabs
    @FocusState private var focusedTab: IslandPage?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if let notice = model.notice {
                    HStack(spacing: 8) {
                        Image(systemName: notice.symbol).foregroundStyle(IslandView.tint(for: notice.symbol))
                        Text(notice.text).monospacedDigit().lineLimit(1).truncationMode(.tail)
                    }
                    .font(.heading)
                    .frame(maxWidth: (ExpandedLayout.width - model.collapsedSize.width) / 2 - ExpandedLayout.margin - 12, alignment: .leading)
                    .id(notice.id)
                    .transition(.opacity)
                }
                Spacer()
                if let power = model.power { BatteryLabel(power: power) }
            }
            .padding(.horizontal, ExpandedLayout.margin)
            .frame(height: model.collapsedSize.height)
            .animation(.snappy(duration: 0.25), value: model.notice?.id)
            HStack(spacing: 4) {
                HStack(spacing: 4) { ForEach(model.pages, id: \.self, content: tab) }
                    .background {
                        // One pill that follows the chosen tab. The timer and the mirror have no tab.
                        if model.pages.contains(model.visiblePage) {
                            Capsule().fill(tint.opacity(Theme.chosenFill)).matchedGeometryEffect(id: model.visiblePage, in: tabs, isSource: false)
                        }
                    }
                    .animation(reducesMotion ? nil : .spring(response: 0.35, dampingFraction: 0.75), value: model.visiblePage)
                Spacer(minLength: 4)
                icon("timer", "จับเวลา", isOn: model.timer.countdown.isActive, isChosen: model.visiblePage == .timer) { model.page = .timer }
                if showsMirror { icon("web.camera", "กระจก", isOn: false, isChosen: model.visiblePage == .mirror) { model.page = model.page == .mirror ? .home : .mirror } }
                // Only a reminder while it is on. The switch is on Home and beside the timer.
                if model.keepAwake.isOn {
                    icon("cup.and.saucer.fill", "ปิดไม่ให้หลับ", isOn: true) { model.keepAwake.isOn = false }
                }
                icon("gearshape", "ตั้งค่า", isOn: false) {
                    // This window is outside the scenes, so SwiftUI's own action isn't available. The menu bar icon opens it.
                    NotificationCenter.default.post(name: .openIslandSettings, object: nil)
                }
                icon(model.isPinned ? "pin.fill" : "pin", model.isPinned ? "เลิกปักหมุด" : "ปักหมุดให้เปิดค้าง", isOn: model.isPinned) {
                    model.isPinned.toggle()
                }
            }
            .padding(.horizontal, ExpandedLayout.margin)
            .frame(height: ExpandedLayout.tabsHeight)
            .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.1)).frame(height: 1).padding(.horizontal, ExpandedLayout.margin) }
        }
        .task(id: Start(usesKeyboard: model.usesKeyboard, page: model.visiblePage)) {
            guard model.usesKeyboard, model.pages.contains(model.visiblePage) else { return }
            try? await Task.sleep(for: .milliseconds(50)) // The tabs can only be focused after they have appeared.
            if !Task.isCancelled { focusedTab = model.visiblePage }
        }
    }

    /// The keyboard starts at the chosen tab, and follows it when the arrows turn the page.
    private struct Start: Equatable { var usesKeyboard: Bool, page: IslandPage }

    private func tab(_ page: IslandPage) -> some View {
        let isOn = model.visiblePage == page
        return Button { model.page = page } label: {
            HStack(spacing: 4) {
                Image(systemName: page.symbol).font(.subheadline.weight(.medium))
                if showsNames || isOn { Text(page.title).font(.detail).fixedSize().transition(.opacity) }
            }
            .foregroundStyle(isOn ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description))
            .padding(.horizontal, 8)
            .frame(height: 28)
            .matchedGeometryEffect(id: page, in: tabs)
            .contentShape(.capsule)
        }
        .buttonStyle(.island)
        .help(showsNames ? "" : page.title)
        // Tab stops once at the tabs, and the arrows move between them.
        .environment(\.usesKeyboard, model.usesKeyboard && isOn)
        .focused($focusedTab, equals: page)
        .accessibilityLabel(page.title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func icon(_ symbol: String, _ label: String, isOn: Bool, isChosen: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            SwitchMark(symbol: symbol, isOn: isOn, size: 24, font: .headline.weight(.medium),
                       tint: isChosen ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description), hasPlate: false)
                .background(tint.opacity(isChosen && !isOn ? Theme.chosenFill : 0), in: .circle)
                .frame(width: 28, height: 28) // Easier to hit than it looks.
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn || isChosen ? .isSelected : [])
    }
}

/// The battery at a glance, on every page.
private struct BatteryLabel: View {
    let power: PowerStatus

    var body: some View {
        HStack(spacing: 4) {
            Text("\(power.percent)%").monospacedDigit().foregroundStyle(.description)
            Image(systemName: power.symbol)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(power.isPluggedIn ? .green : power.percent <= 20 ? .red : .primary)
        }
        .font(.detail)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("แบตเตอรี่ \(power.percent)% \(power.label)")
    }
}

extension Notification.Name {
    static let openIslandSettings = Notification.Name("openIslandSettings")
}
