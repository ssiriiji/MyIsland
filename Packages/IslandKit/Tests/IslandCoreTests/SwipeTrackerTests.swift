import IslandCore
import Testing

@Test func swipeIsReportedOncePerGesture() {
    var swipe = SwipeTracker()
    #expect(swipe.move(x: -99, y: 0) == nil) // Leftover movement, no gesture began.
    swipe.begin()
    #expect(swipe.move(x: -12, y: 2) == nil)
    #expect(swipe.move(x: -12, y: 2) == .left)
    #expect(swipe.move(x: -90, y: 0) == nil)
    swipe.end()
    swipe.begin()
    #expect(swipe.move(x: 21, y: 0) == .right)
}

@Test func scrollingUpOrDownIsNotASwipe() {
    var swipe = SwipeTracker()
    swipe.begin()
    #expect(swipe.move(x: 31, y: 60) == nil)
}
