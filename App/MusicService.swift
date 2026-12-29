import AppKit
import IslandCore

/// Follows Apple Music and Spotify. Both announce changes, so there is no polling.
final class MusicService {
    var onChange: ((NowPlaying?, NSImage?) -> Void)?
    private var current: NowPlaying?
    private var artwork: NSImage?
    private var observers: [NSObjectProtocol] = []
    private var refreshTasks: [MusicApp: Task<Void, Never>] = [:]
    private var artworkTask: Task<Void, Never>?
    /// What Spotify's library said about the current song. Its scripts don't tell.
    private var liked: (trackID: String, isLiked: Bool, readAt: Date)?
    private var likedTask: Task<Void, Never>?

    init() {
        SpotifyAccount.shared.onChange = { [weak self] in
            guard let self else { return }
            liked = nil
            if current?.app == .spotify { refresh(.spotify) }
        }
    }

    private var apps: Set<MusicApp> = []

    /// Follows only these apps. An empty set turns it off.
    func use(_ apps: Set<MusicApp>) {
        guard apps != self.apps else { return }
        stop()
        self.apps = apps
        start()
    }

    private func start() {
        for (app, name) in [(MusicApp.appleMusic, "com.apple.Music.playerInfo"),
                            (.spotify, "com.spotify.client.PlaybackStateChanged")] where apps.contains(app) {
            observers.append(DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] note in
                let stopped = note.userInfo?["Player State"] as? String == "Stopped"
                MainActor.assumeIsolated {
                    // Sent on quitting too, so don't talk to the app then.
                    if stopped { self?.report(nil, from: app) } else { self?.refresh(app) }
                }
            })
            refresh(app)
        }
    }

    private func stop() {
        observers.forEach(DistributedNotificationCenter.default().removeObserver)
        observers = []
        refreshTasks.values.forEach { $0.cancel() }
        refreshTasks = [:]
        artworkTask?.cancel()
        likedTask?.cancel()
        current = nil
        artwork = nil
        onChange?(nil, nil)
    }

    /// Catches what isn't announced, such as jumping within a song or the app crashing.
    func refreshCurrent() {
        // Moving the pointer in and out quickly shouldn't start a script each time.
        if let current, Date.now.timeIntervalSince(current.readAt) > 3 { refresh(current.app) }
    }

    func send(_ command: MusicScripts.Command) {
        guard let app = current?.app else { return }
        Task { [weak self] in
            _ = await MusicScripts.run(MusicScripts.command(command, app))
            self?.refresh(app)
        }
    }

    func toggleFavorite() {
        guard let track = current, let isFavorite = track.isFavorite else { return }
        if track.app == .spotify { return setLiked(!isFavorite, track.trackID) }
        Task { [weak self] in
            _ = await MusicScripts.run(MusicScripts.setFavorite(!isFavorite))
            self?.refresh(track.app)
        }
    }

    /// Shows at once, and goes back if Spotify refuses.
    private func setLiked(_ on: Bool, _ trackID: String) {
        likedTask?.cancel()
        showLiked(on, trackID)
        likedTask = Task { [weak self] in
            let worked = await SpotifyAccount.shared.setLiked(on, trackID)
            if !worked, !Task.isCancelled { self?.showLiked(!on, trackID) }
        }
    }

    private func showLiked(_ on: Bool, _ trackID: String) {
        liked = (trackID, on, .now)
        guard let track = current, track.app == .spotify, track.trackID == trackID, track.isFavorite != on else { return }
        current = track.favorited(on)
        onChange?(current, artwork)
    }

    /// Asks once per song, and again after a while in case it was liked in Spotify itself.
    private func readLiked(_ trackID: String) {
        guard SpotifyAccount.shared.isConnected, SpotifyLibrary.canLike(trackID) else { return }
        if let liked, liked.trackID == trackID, Date.now.timeIntervalSince(liked.readAt) < 30 { return }
        likedTask?.cancel()
        likedTask = Task { [weak self] in
            guard let isLiked = await SpotifyAccount.shared.isLiked(trackID), !Task.isCancelled else { return }
            self?.showLiked(isLiked, trackID)
        }
    }

    func toggleShuffle() {
        guard let track = current, let isShuffling = track.isShuffling else { return }
        // Shows at once, and an older reading must not undo it.
        refreshTasks[track.app]?.cancel()
        let changed = track.shuffled(!isShuffling)
        current = changed
        onChange?(changed, artwork)
        Task { [weak self] in
            _ = await MusicScripts.run(MusicScripts.setShuffling(!isShuffling, track.app))
            try? await Task.sleep(for: .milliseconds(400)) // The app needs a moment to report it.
            self?.refresh(track.app)
        }
    }

    func seek(to seconds: TimeInterval) {
        guard let track = current, track.duration > 0 else { return }
        // Show the new point at once. An older reading must not undo it.
        refreshTasks[track.app]?.cancel()
        let moved = track.moved(to: seconds, at: .now)
        current = moved
        onChange?(moved, artwork)
        Task { [weak self] in
            _ = await MusicScripts.run(MusicScripts.seek(to: moved.position, track.app))
            try? await Task.sleep(for: .milliseconds(400)) // The app needs a moment to report the new point.
            self?.refresh(track.app)
        }
    }

    private func refresh(_ app: MusicApp) {
        guard apps.contains(app) else { return }
        refreshTasks[app]?.cancel()
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: app.rawValue).isEmpty else {
            return report(nil, from: app)
        }
        refreshTasks[app] = Task { [weak self] in
            let reply = await MusicScripts.run(MusicScripts.state(app))
            guard !Task.isCancelled else { return }
            self?.report(reply.flatMap { NowPlaying(reply: $0, app: app, readAt: .now) }, from: app)
        }
    }

    private func report(_ report: NowPlaying?, from app: MusicApp) {
        guard apps.contains(app) else { return } // Asked before the source was changed.
        if report == nil { refreshTasks[app]?.cancel() }
        var report = report
        if app == .spotify, let track = report, SpotifyAccount.shared.isConnected {
            report = track.favorited(liked?.trackID == track.trackID ? liked?.isLiked : nil)
        }
        let new = NowPlaying.choose(current: current, report: report, from: app)
        if let new, new.app == .spotify { readLiked(new.trackID) }
        guard new != current else { return }
        let isSameTrack = new?.app == current?.app && new?.trackID == current?.trackID
        current = new
        if !isSameTrack {
            artwork = nil
            loadArtwork()
        }
        onChange?(current, artwork)
    }

    /// Reads and decodes away from the main thread, at the largest size shown, the full lock screen.
    /// Original covers can take many times the memory.
    @concurrent
    private nonisolated static func picture(for track: NowPlaying) async -> CGImage? {
        let data: Data?
        switch track.app {
        case .appleMusic:
            data = await MusicScripts.run(MusicScripts.appleMusicArtwork).flatMap(HexPicture.data)
        case .spotify:
            guard let url = track.artworkURL, url.scheme == "https" else { return nil }
            data = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15)).0
        }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: 1200] as CFDictionary
        guard !Task.isCancelled, let data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    private func loadArtwork() {
        artworkTask?.cancel()
        guard let track = current else { return }
        artworkTask = Task { [weak self] in
            let picture = await Self.picture(for: track)
            guard !Task.isCancelled, let self, let picture else { return }
            let image = NSImage(cgImage: picture, size: .zero)
            self.artwork = image
            self.onChange?(self.current, image)
        }
    }
}
