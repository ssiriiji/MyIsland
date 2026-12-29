import Foundation

/// Reads the picture in a script's reply, such as «data tdtaFFD8…».
public enum HexPicture {
    public static func data(in reply: String) -> Data? {
        guard let start = reply.range(of: "«data "),
              let end = reply.range(of: "»", range: start.upperBound..<reply.endIndex) else { return nil }
        // Covers can be megabytes, so this works on plain bytes. The first four are the type, e.g. tdta.
        let hex = ContiguousArray(reply[start.upperBound..<end.lowerBound].utf8.dropFirst(4))
        guard !hex.isEmpty, hex.count.isMultiple(of: 2) else { return nil }
        var isValid = true
        let bytes = [UInt8](unsafeUninitializedCapacity: hex.count / 2) { output, count in
            for index in 0..<hex.count / 2 {
                let high = values[Int(hex[2 * index])], low = values[Int(hex[2 * index + 1])]
                if high > 15 || low > 15 { isValid = false }
                output[index] = high << 4 | low & 15
            }
            count = hex.count / 2
        }
        return isValid ? Data(bytes) : nil
    }

    /// What each character stands for, 255 for anything that isn't a hex digit.
    private static let values: [UInt8] = (0...255).map { (byte: UInt8) in
        switch byte {
        case 48...57: byte - 48
        case 65...70: byte - 55
        case 97...102: byte - 87
        default: 255
        }
    }
}
