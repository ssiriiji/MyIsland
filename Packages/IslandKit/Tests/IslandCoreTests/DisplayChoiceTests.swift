import Testing
@testable import IslandCore

private let external = DisplayInfo(id: "ext", name: "External", hasNotch: false)
private let builtIn = DisplayInfo(id: "mac", name: "Built-in", hasNotch: true)

@Test func usesChosenDisplay() {
    #expect(DisplayChoice.resolve("ext", among: [builtIn, external]) == external)
}

@Test func automaticPrefersNotch() {
    #expect(DisplayChoice.resolve(DisplayChoice.automatic, among: [external, builtIn]) == builtIn)
}

@Test func disconnectedChoiceFallsBack() {
    #expect(DisplayChoice.resolve("gone", among: [external, builtIn]) == builtIn)
    #expect(DisplayChoice.resolve("gone", among: [external]) == external)
    #expect(DisplayChoice.resolve("gone", among: []) == nil)
}
