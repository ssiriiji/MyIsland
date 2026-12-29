import Foundation

/// Files kept on the island. It remembers where they are and never copies or deletes them.
public struct Shelf: Equatable, Sendable {
    public static let limit = 50
    public private(set) var files: [URL] = []

    public init() {}

    /// Adds files in order, skipping ones already there and what is over the limit.
    public mutating func add(_ urls: [URL]) {
        for url in urls.map(\.standardizedFileURL) where url.isFileURL && !files.contains(url) && files.count < Self.limit {
            files.append(url)
        }
    }

    public mutating func remove(_ url: URL) {
        files.removeAll { $0 == url.standardizedFileURL }
    }

    public mutating func removeAll() { files = [] }

    /// Puts removed files back in front of the ones added since, as far as there is room.
    public mutating func restore(_ removed: [URL]) {
        files = removed.filter { !files.contains($0) }.prefix(max(0, Self.limit - files.count)) + files
    }

    /// Follows a file that was moved, keeping its place.
    public mutating func move(_ old: URL, to new: URL) {
        let new = new.standardizedFileURL
        guard new != old, let index = files.firstIndex(of: old) else { return }
        if files.contains(new) { files.remove(at: index) } else { files[index] = new }
    }

    /// A different name for each file, so files from different folders fit in one archive.
    public static func uniqueNames(for files: [URL]) -> [String] {
        // Compared without case, like the disk does.
        var taken = Set<String>()
        return files.map { file in
            let base = file.deletingPathExtension().lastPathComponent, type = file.pathExtension
            var name = file.lastPathComponent, number = 2
            while !taken.insert(name.lowercased()).inserted {
                name = "\(base) \(number)" + (type.isEmpty ? "" : "." + type)
                number += 1
            }
            return name
        }
    }
}
