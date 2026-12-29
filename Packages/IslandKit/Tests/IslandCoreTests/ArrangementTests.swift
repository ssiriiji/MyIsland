import Testing
@testable import IslandCore

private enum Tab: String, CaseIterable { case media, home, files }

@Test func startsWithEverythingInOrder() {
    #expect(Arrangement<Tab>().visible == [.media, .home, .files])
}

@Test func keepsOrderAndHiddenItems() {
    var tabs = Arrangement<Tab>()
    tabs.move(.files, by: -1)
    tabs.set(.media, isShown: false)
    #expect(tabs.stored == "-media,files,home")
    #expect(Arrangement<Tab>(stored: tabs.stored) == tabs)
    #expect(tabs.visible == [.files, .home])
}

@Test func skipsUnknownAndRepeatedItemsAndAddsNewOnes() {
    let tabs = Arrangement<Tab>(stored: "files,old,files,-media")
    #expect(tabs.items == [.files, .media, .home])
    #expect(!tabs.shows(.media))
}

@Test func staysPutAtTheEnds() {
    var tabs = Arrangement<Tab>()
    tabs.move(.media, by: -1)
    tabs.move(.files, by: 1)
    #expect(tabs == Arrangement<Tab>())
}

@Test func readsAppleConditions() {
    #expect(Weather.code(appleCondition: "clear") == 0)
    #expect(Weather.code(appleCondition: "heavyRain") == 65)
    #expect(Weather.code(appleCondition: "scatteredThunderstorms") == 95)
    #expect(Weather.code(appleCondition: "somethingNew") == 3)
}
