import Foundation
import Testing
@testable import IslandCore

@Test func readsPicturesFromReplies() {
    #expect(HexPicture.data(in: "«data tdtaFFd80A»\n") == Data([0xFF, 0xD8, 0x0A]))
    #expect(HexPicture.data(in: "«data tdtaFFD»") == nil)
    #expect(HexPicture.data(in: "«data tdtaFFZZ»") == nil)
    #expect(HexPicture.data(in: "«data tdta»") == nil)
    #expect(HexPicture.data(in: "") == nil)
}
