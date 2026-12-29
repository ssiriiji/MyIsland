import Foundation
import IslandCore

/// Recent downloads and screen captures. It looks only while the page is open, so macOS asks about folders then.
@Observable
final class FilesStore {
    private(set) var downloads: [RecentFile] = []
    private(set) var captures: [RecentFile] = []
    /// macOS refused access to Downloads.
    private(set) var isDenied = false

    #if DEBUG
    private var isSample = false

    static func sample(_ downloads: [RecentFile], _ captures: [RecentFile]) -> FilesStore {
        let store = FilesStore()
        (store.downloads, store.captures, store.isSample) = (downloads, captures, true)
        return store
    }
    #endif

    /// Reads both lists and keeps them current until the task is cancelled.
    func follow() async {
        #if DEBUG
        if isSample { return }
        #endif
        let captures = followCaptures()
        defer { captures.end() }
        await loadDownloads()
        for await _ in Self.changes(in: .downloadsDirectory) {
            // A download changes the folder several times in a row.
            try? await Task.sleep(for: .milliseconds(400))
            if Task.isCancelled { return }
            await loadDownloads()
        }
    }

    private func loadDownloads() async {
        let found = await Self.readDownloads()
        guard !Task.isCancelled else { return }
        isDenied = found == nil
        if downloads != found ?? [] { downloads = found ?? [] }
    }

    /// One value for each burst of changes in a folder. There is no polling.
    private static func changes(in folder: URL) -> AsyncStream<Void> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { stream in
            let descriptor = open(folder.path, O_EVTONLY)
            guard descriptor >= 0 else { return stream.finish() }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
            source.setEventHandler { stream.yield() }
            source.setCancelHandler { close(descriptor) }
            stream.onTermination = { _ in source.cancel() }
            source.activate()
        }
    }

    /// Away from the main thread, because macOS holds the call while it asks for permission.
    @concurrent
    private nonisolated static func readDownloads() async -> [RecentFile]? {
        let keys: Set<URLResourceKey> = [.addedToDirectoryDateKey, .contentModificationDateKey, .fileSizeKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: .downloadsDirectory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles) else { return nil }
        return RecentFile.newest(urls.map { url in
            let values = try? url.resourceValues(forKeys: keys)
            return RecentFile(url: url, bytes: values?.fileSize,
                              date: values?.addedToDirectoryDate ?? values?.contentModificationDate ?? .distantPast)
        }, limit: 40)
    }

    /// Spotlight knows which files are screenshots and recordings, whatever their name or folder.
    private func followCaptures() -> CaptureQuery {
        CaptureQuery { [weak self] found in
            if self?.captures != found { self?.captures = found }
        }
    }
}

/// A Spotlight search that reports again when a capture is added or removed.
private final class CaptureQuery {
    private let query = NSMetadataQuery()
    private let onChange: ([RecentFile]) -> Void
    private var observers: [NSObjectProtocol] = []

    init(onChange: @escaping ([RecentFile]) -> Void) {
        self.onChange = onChange
        query.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1")
        query.searchScopes = [NSMetadataQueryUserHomeScope]
        query.notificationBatchingInterval = 0.5
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { self.onChange(self.read()) } }
            })
        }
        query.start()
    }

    func end() {
        query.stop()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    private func read() -> [RecentFile] {
        query.disableUpdates()
        defer { query.enableUpdates() }
        return RecentFile.newest((0..<query.resultCount).compactMap { index in
            guard let item = query.result(at: index) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String else { return nil }
            // Not NSMetadataItemFSCreationDateKey, which is 1970 for every file on macOS 27.
            return RecentFile(url: URL(filePath: path), bytes: item.value(forAttribute: NSMetadataItemFSSizeKey) as? Int,
                              date: item.value(forAttribute: NSMetadataItemContentCreationDateKey) as? Date ?? .distantPast)
        }, limit: 60)
    }
}
