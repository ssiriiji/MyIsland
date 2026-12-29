import Foundation
import Testing
@testable import IslandCore

private let a = URL(filePath: "/tmp/a.txt"), b = URL(filePath: "/tmp/b.txt")

@Test func shelfKeepsOrderWithoutDuplicates() {
    var shelf = Shelf()
    shelf.add([b, a, URL(filePath: "/tmp/x/../b.txt"), URL(string: "https://example.com")!])
    #expect(shelf.files == [b, a])
    shelf.remove(b)
    #expect(shelf.files == [a])
}

@Test func shelfFollowsMovedFiles() {
    let moved = URL(filePath: "/tmp/new/a.txt")
    var shelf = Shelf()
    shelf.add([a, b])
    shelf.move(a, to: moved)
    #expect(shelf.files == [moved, b])
    shelf.move(moved, to: b)
    #expect(shelf.files == [b])
}

@Test func shelfStopsAtItsLimit() {
    var shelf = Shelf()
    shelf.add((0..<60).map { URL(filePath: "/tmp/\($0)") })
    #expect(shelf.files.count == Shelf.limit)
}

@Test func removedFilesComeBackInFront() {
    let old = (0..<Shelf.limit).map { URL(filePath: "/tmp/\($0)") }, new = URL(filePath: "/tmp/new")
    var shelf = Shelf()
    shelf.add(old)
    shelf.removeAll()
    shelf.add([new, old[1]])
    shelf.restore(old)
    #expect(shelf.files.count == Shelf.limit)
    #expect(shelf.files.first == old[0])
    #expect(shelf.files.suffix(2) == [new, old[1]])
}

@Test func archiveNamesDoNotCollide() {
    let files = ["/a/x.txt", "/b/X.txt", "/c/x 2.txt", "/d/folder", "/e/folder"].map { URL(filePath: $0) }
    #expect(Shelf.uniqueNames(for: files) == ["x.txt", "X 2.txt", "x 2 2.txt", "folder", "folder 2"])
}
