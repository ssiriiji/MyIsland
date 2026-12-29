import Testing
@testable import IslandCore

@Test func grayPicturesGiveWhite() {
    #expect(RGB.accent(of: [RGB(0.2, 0.2, 0.2), RGB(0.9, 0.9, 0.9)]) == .white)
    #expect(RGB.accent(of: []) == .white)
}

@Test func vividColorWinsOverGrayAndIsBright() {
    let accent = RGB.accent(of: [RGB(0.5, 0.5, 0.5), RGB(0.5, 0.5, 0.5), RGB(0, 0, 0.4)])
    #expect(accent.blue == 1)
    #expect(accent.red == 0.25)
    #expect(accent.green == 0.25)
}
