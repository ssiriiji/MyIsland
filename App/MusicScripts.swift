import Foundation
import IslandCore

/// The scripts that read and control the music apps. None of them opens an app that isn't running.
enum MusicScripts {
    enum Command: String {
        case playPause = "playpause"
        case next = "next track"
        case previous = "previous track"
    }

    static func state(_ app: MusicApp) -> String {
        let (id, artwork) = app == .spotify ? ("id", "artwork url of t") : ("persistent ID", "\"\"")
        // Spotify can't mark favorites. Streams in Apple Music may refuse too.
        let favorite = app == .spotify ? "" : "try\nset v to (favorited of t) as text\nend try"
        // Spotify can't shuffle everything, such as a podcast.
        let shuffle = app == .spotify ? "if shuffling enabled then set r to shuffling as text" : "set r to shuffle enabled as text"
        return wrap(app, """
            if player state is stopped then return ""
            set s to "paused"
            if player state is playing then set s to "playing"
            set t to current track
            set v to ""
            \(favorite)
            set r to ""
            try
            \(shuffle)
            end try
            set f to {s, \(id) of t, name of t, artist of t, (duration of t) as text, (player position) as text, \(artwork), v, r}
            set AppleScript's text item delimiters to character id 31
            return f as text
            """)
    }

    static func command(_ command: Command, _ app: MusicApp) -> String {
        wrap(app, command.rawValue)
    }

    static func setFavorite(_ on: Bool) -> String {
        wrap(.appleMusic, "set favorited of current track to \(on)")
    }

    static func setShuffling(_ on: Bool, _ app: MusicApp) -> String {
        wrap(app, "set \(app == .spotify ? "shuffling" : "shuffle enabled") to \(on)")
    }

    static func seek(to seconds: TimeInterval, _ app: MusicApp) -> String {
        wrap(app, "set player position to " + String(format: "%.2f", seconds))
    }

    /// Apple Music hands over the picture itself, which osascript prints as «data tdta<hex>».
    nonisolated static let appleMusicArtwork = wrap(.appleMusic, """
        if (count of artworks of current track) is 0 then return ""
        return raw data of artwork 1 of current track
        """)

    private nonisolated static func wrap(_ app: MusicApp, _ body: String) -> String {
        """
        if application id "\(app.rawValue)" is not running then return ""
        tell application id "\(app.rawValue)"
        \(body)
        end tell
        """
    }

    /// Runs in a separate process, so a permission question can't freeze the island. Nil when it fails.
    nonisolated static func run(_ script: String) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                let output = Pipe()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                process.arguments = ["-e", script]
                process.standardOutput = output
                process.standardError = FileHandle.nullDevice
                do { try process.run() } catch { return continuation.resume(returning: nil) }
                // A music app that hangs would keep the script and this thread forever. Leaves time to answer a permission question.
                let limit = DispatchWorkItem { if process.isRunning { process.terminate() } }
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 60, execute: limit)
                defer { limit.cancel() }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil)
            }
        }
    }
}
