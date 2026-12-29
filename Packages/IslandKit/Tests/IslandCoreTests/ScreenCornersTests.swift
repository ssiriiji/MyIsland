import CoreGraphics
import Testing
@testable import IslandCore

@Test func cornersSitAtTheBottomOfAnOffsetScreen() {
    let corners = ScreenCorners(screenFrame: CGRect(x: 1470, y: -100, width: 1920, height: 1080))
    #expect(corners.left == CGRect(x: 1470, y: -100, width: 22, height: 22))
    #expect(corners.right == CGRect(x: 3368, y: -100, width: 22, height: 22))
}
