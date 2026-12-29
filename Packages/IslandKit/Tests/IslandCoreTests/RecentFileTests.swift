import Foundation
import Testing
@testable import IslandCore

private func file(_ name: String, _ time: TimeInterval) -> RecentFile {
    RecentFile(url: URL(filePath: "/d/\(name)"), bytes: 1, date: Date(timeIntervalSince1970: time))
}

@Test func recentFilesAreNewestFirstAndFinished() {
    let files = [file("a.pdf", 1), file("b.png", 3), file("c.crdownload", 9), file("d.zip", 2)]
    #expect(RecentFile.newest(files, limit: 2).map(\.name) == ["b.png", "d.zip"])
}

@Test func searchIgnoresCaseAndSpaces() {
    let files = [file("Report.PDF", 1), file("ภาพถ่ายหน้าจอ.png", 2)]
    #expect(RecentFile.search(" report ", in: files).count == 1)
    #expect(RecentFile.search("หน้าจอ", in: files).count == 1)
    #expect(RecentFile.search("", in: files).count == 2)
}
