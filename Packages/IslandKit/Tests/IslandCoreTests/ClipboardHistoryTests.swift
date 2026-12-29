import Foundation
import Testing
@testable import IslandCore

private let now = Date(timeIntervalSince1970: 0)

@Test func copyingAgainMovesToTheTopAndKeepsThePin() {
    var history = ClipboardHistory()
    history.add(.text("a"), at: now)
    history.togglePin(history.items[0].id)
    history.add(.text("b"), at: now)
    history.add(.text("a"), at: now + 5)
    history.add(.text(" \n"), at: now)
    #expect(history.items.map(\.title) == ["a", "b"])
    #expect(history.items[0].isPinned)
    #expect(history.items[0].date == now + 5)
}

@Test func oldItemsGoButPinsStay() {
    var history = ClipboardHistory()
    history.add(.text("keep"), at: now)
    history.togglePin(history.items[0].id)
    for number in 0..<150 { history.add(.text("\(number)"), at: now) }
    for number in 0..<20 { history.add(.image(Data([UInt8(number)])), at: now) }
    #expect(history.items.filter { !$0.isPinned }.count <= ClipboardHistory.limit)
    #expect(history.items.filter(\.isImage).count == ClipboardHistory.imageLimit)
    #expect(history.pinned.map(\.title) == ["keep"])
    _ = history.clear()
    #expect(history.items.map(\.title) == ["keep"])
}

@Test func clearedItemsComeBackInPlace() {
    let start = Date(timeIntervalSince1970: 0)
    var history = ClipboardHistory()
    for (number, text) in ["a", "pinned", "b"].enumerated() { history.add(.text(text), at: start.addingTimeInterval(Double(number))) }
    history.togglePin(history.items[1].id)
    let cleared = history.clear()
    #expect(cleared.map(\.title) == ["b", "a"])
    history.add(.text("a"), at: start.addingTimeInterval(9)) // Copied again, so it stays on top.
    history.restore(cleared)
    #expect(history.items.map(\.title) == ["a", "b", "pinned"])
}

@Test func filtersAndSearches() {
    var history = ClipboardHistory()
    history.add(.text("Hello\n  world"), at: now)
    history.add(.image(Data([1])), at: now)
    history.add(.files([URL(filePath: "/a/Report.pdf")]), at: now)
    #expect(history.matching("HELLO", .all).map(\.title) == ["Hello world"])
    #expect(history.matching("report", .all).count == 1)
    #expect(history.matching("", .images).count == 1)
    #expect(history.matching("", .pinned).isEmpty)
}

@Test func pinsSurviveSaving() throws {
    let items = [ClipboardItem(.text("a"), date: now, isPinned: true), ClipboardItem(.image(Data([1])), date: now, isPinned: true)]
    #expect(try JSONDecoder().decode([ClipboardItem].self, from: JSONEncoder().encode(items)) == items)
}

@Test func pinnedPicturesAreLimited() {
    var history = ClipboardHistory()
    for number in 0..<12 {
        history.add(.image(Data([UInt8(number)])), at: now)
        history.togglePin(history.items[0].id)
    }
    #expect(history.pinned.count == ClipboardHistory.pinnedImageLimit)
}

@Test func picturesWinOverTheirAddressOnly() {
    #expect(ClipboardHistory.prefersImage(over: nil))
    #expect(ClipboardHistory.prefersImage(over: "https://example.com/a.png\n"))
    #expect(!ClipboardHistory.prefersImage(over: "A1\tB1"))
    #expect(!ClipboardHistory.prefersImage(over: "see https://example.com"))
    #expect(!ClipboardHistory.prefersImage(over: "note:something"))
}

@Test func picturesShareAMemoryLimit() {
    var history = ClipboardHistory()
    history.add(.text("old"), at: now)
    for number in 0..<4 { history.add(.image(Data(repeating: UInt8(number), count: 25_000_000)), at: now) }
    #expect(history.items.filter(\.isImage).count == 2)
    #expect(history.items.last?.title == "old")
}
