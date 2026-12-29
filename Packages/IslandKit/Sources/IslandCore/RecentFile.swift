import Foundation

/// A file on the Files page.
public struct RecentFile: Equatable, Sendable, Identifiable {
    public let url: URL
    /// Nil for folders.
    public let bytes: Int?
    public let date: Date
    public var id: URL { url }
    public var name: String { url.lastPathComponent }

    public init(url: URL, bytes: Int?, date: Date) {
        (self.url, self.bytes, self.date) = (url, bytes, date)
    }

    private static let unfinished: Set = ["download", "crdownload", "part"]

    /// Newest first, without downloads that are still running.
    public static func newest(_ files: [RecentFile], limit: Int) -> [RecentFile] {
        Array(files.filter { !unfinished.contains($0.url.pathExtension.lowercased()) }
            .sorted { $0.date > $1.date }.prefix(limit))
    }

    public static func search(_ query: String, in files: [RecentFile]) -> [RecentFile] {
        let query = query.trimmingCharacters(in: .whitespaces)
        return query.isEmpty ? files : files.filter { $0.name.localizedStandardContains(query) }
    }
}
