import CoreGraphics
import Testing
@testable import IslandCore

private func notice(id: String, priority: Int) -> IslandNotice {
    IslandNotice(id: id, priority: priority, text: id, symbol: "bolt.fill")
}

@Test func startsCollapsed() {
    #expect(IslandArbiter().state == .collapsed)
}

@Test func hoverExpandsOverNotice() {
    var arbiter = IslandArbiter()
    let battery = notice(id: "battery", priority: 1)
    arbiter.post(battery)
    arbiter.setHovering(true)
    #expect(arbiter.state == .expanded)
    arbiter.setHovering(false)
    #expect(arbiter.state == .notice(battery))
}

@Test func pinAndTypingKeepItOpen() {
    var arbiter = IslandArbiter()
    arbiter.setHovering(true)
    arbiter.isPinned = true
    arbiter.setHovering(false)
    #expect(arbiter.state == .expanded)
    let timer = notice(id: "timer", priority: 1)
    arbiter.post(timer)
    #expect(arbiter.state == .expanded)
    #expect(arbiter.notice == timer)
    arbiter.isPinned = false
    #expect(arbiter.state == .notice(timer))
    arbiter.isTyping = true
    #expect(arbiter.state == .expanded)
}

@Test func higherPriorityWinsAndOldestBreaksTies() {
    var arbiter = IslandArbiter()
    let first = notice(id: "a", priority: 1)
    let second = notice(id: "b", priority: 1)
    let urgent = notice(id: "c", priority: 5)
    arbiter.post(first)
    arbiter.post(second)
    #expect(arbiter.state == .notice(first))
    arbiter.post(urgent)
    #expect(arbiter.state == .notice(urgent))
    arbiter.dismiss(id: "c")
    arbiter.dismiss(id: "a")
    #expect(arbiter.state == .notice(second))
}

@Test func repostReplaces() {
    var arbiter = IslandArbiter()
    arbiter.post(notice(id: "a", priority: 1))
    arbiter.post(notice(id: "a", priority: 2))
    arbiter.dismiss(id: "a")
    #expect(arbiter.state == .collapsed)
}

@Test func notchedScreen() {
    let geometry = NotchGeometry(
        screenFrame: CGRect(x: 0, y: 0, width: 1470, height: 956), safeAreaTop: 32,
        leftArea: CGRect(x: 0, y: 924, width: 645.5, height: 32),
        rightArea: CGRect(x: 824.5, y: 924, width: 645.5, height: 32))
    #expect(geometry.hasNotch)
    #expect(geometry.collapsedFrame == CGRect(x: 645.5, y: 924, width: 179, height: 32))
    #expect(geometry.panelFrame(for: .expanded) == CGRect(x: 373, y: 704, width: 724, height: 252))
    #expect(geometry.noticeFrame == CGRect(x: 605.5, y: 890, width: 259, height: 66))
    #expect(geometry.panelFrame(for: .collapsed) == geometry.collapsedFrame)
    #expect(geometry.panelFrame(for: .notice(notice(id: "a", priority: 1)))
        == CGRect(x: 577.5, y: 862, width: 315, height: 94))
    #expect(geometry.panelFrame(for: .expanded, layout: .files) == CGRect(x: 373, y: 596, width: 724, height: 360))
    #expect(geometry.panelFrame(for: .expanded, layout: .mediaWithLyrics).height == 296)
    #expect(geometry.panelFrame(for: .collapsed, showsWings: true) == CGRect(x: 605.5, y: 924, width: 259, height: 32))
}

@Test func notchlessSecondScreen() {
    let geometry = NotchGeometry(
        screenFrame: CGRect(x: 1470, y: -100, width: 1920, height: 1080), safeAreaTop: 0,
        leftArea: nil, rightArea: nil)
    #expect(!geometry.hasNotch)
    #expect(geometry.collapsedFrame == CGRect(x: 2340, y: 948, width: 180, height: 32))
    #expect(geometry.noticeFrame == CGRect(x: 2300, y: 914, width: 260, height: 66))
}

@Test func opensOnlyAtTheUpperHalf() {
    let geometry = NotchGeometry(screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 38,
                                 leftArea: CGRect(x: 0, y: 944, width: 663, height: 38), rightArea: CGRect(x: 849, y: 944, width: 663, height: 38))
    let area = geometry.openingArea(showsWings: false)
    #expect(area == CGRect(x: 663, y: 963, width: 186, height: 19))
    #expect(geometry.openingArea(showsWings: true).width == 186 + 2 * NotchGeometry.wingWidth)
}
