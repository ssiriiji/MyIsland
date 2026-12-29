import Foundation
import IslandCore

/// Follows Claude Code and Codex through the small files their hooks write. There is no polling.
final class AgentMonitor {
    static let folder = URL.applicationSupportDirectory.appending(path: "MyIsland/Agents")

    var onChange: ((_ sessions: [AgentSession], _ usage: AgentUsage.Summary, _ notices: [IslandNotice]) -> Void)?
    private var usage = AgentUsage.Summary()
    private var sessions: [String: AgentSession] = [:]
    private var source: DispatchSourceFileSystemObject?
    private var expiryTask: Task<Void, Never>?
    private var reloadTask: Task<Void, Never>?

    func start() {
        guard source == nil else { return }
        let files = FileManager.default
        try? files.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        ["agent-hook", "agent-usage"].forEach(installScript)
        let descriptor = open(Self.folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.reloadSoon() } }
        source.setCancelHandler { close(descriptor) }
        source.activate()
        self.source = source
        reload(announces: false)
    }

    func stop() {
        guard source != nil else { return }
        source?.cancel()
        source = nil
        expiryTask?.cancel()
        reloadTask?.cancel()
        reloadTask = nil
        sessions = [:]
        usage = AgentUsage.Summary()
        // Without the folder the hooks do nothing.
        try? FileManager.default.removeItem(at: Self.folder)
        onChange?([], usage, [])
    }

    /// The hooks call a copy outside the app, so moving or rebuilding the app doesn't break them.
    private func installScript(_ name: String) {
        let script = Self.folder.deletingLastPathComponent().appending(path: name + ".sh")
        guard let bundled = Bundle.main.url(forResource: name, withExtension: "sh"),
              let data = try? Data(contentsOf: bundled), data != (try? Data(contentsOf: script)) else { return }
        try? data.write(to: script, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    }

    /// A busy agent writes many times a second, and each file counts as several changes. One look covers them all.
    private func reloadSoon() {
        guard reloadTask == nil else { return }
        reloadTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(Energy.shared.isSaving ? 1000 : 250))
            guard !Task.isCancelled, let self else { return }
            self.reloadTask = nil
            self.reload(announces: true)
        }
    }

    private func reload(announces: Bool) {
        let now = Date.now
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        var new: [String: AgentSession] = [:]
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file) else { continue }
            if let session = AgentSession(report: data), session.isCurrent(at: now) {
                new[session.id] = session
            } else {
                try? FileManager.default.removeItem(at: file)
            }
        }
        let newUsage = AgentUsage.Summary(readUsage(files, now: now), at: now)
        guard new != sessions || newUsage != usage else { return }
        let sorted = AgentSession.sorted(Array(new.values))
        let notices = announces ? sorted.compactMap { $0.notice(after: sessions[$0.id]) } + newUsage.notices(after: usage) : []
        sessions = new
        usage = newUsage
        onChange?(sorted, usage, notices)
        scheduleExpiry()
    }

    private func readUsage(_ files: [URL], now: Date) -> [AgentUsage] {
        files.filter { $0.pathExtension == "usage" }.compactMap { file in
            let changed = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? now
            guard now.timeIntervalSince(changed) < 7 * 24 * 60 * 60 else {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            return (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(AgentUsage.self, from: $0) }
        }
    }

    /// Looks again when the next session gets too old. Nothing is scheduled without sessions.
    private func scheduleExpiry() {
        expiryTask?.cancel()
        guard !sessions.isEmpty else { return }
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5 * 60), tolerance: .seconds(30))
            guard !Task.isCancelled, let self else { return }
            self.reload(announces: false)
            self.scheduleExpiry()
        }
    }
}
