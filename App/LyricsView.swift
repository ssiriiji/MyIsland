import IslandCore
import SwiftUI

/// The line being sung, in a box above the time bar.
struct LyricsView: View {
    let track: NowPlaying
    let lines: [LyricLine]
    @Environment(\.islandAccent) private var tint
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        // Wakes only when a line changes, not on every frame.
        TimelineView(.explicit(Self.changes(in: lines, track: track))) { timeline in
            let position = track.position(at: max(timeline.date, track.readAt)) + 0.02
            let index = Lyrics.index(at: position, in: lines)
            let text = index.map { lines[$0].text } ?? ""
            Text(text.isEmpty ? "♪" : text)
                .font(.heading)
                .foregroundStyle(.signal(tint))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .id(index ?? -1)
                .transition(reducesMotion ? .opacity : .push(from: .bottom).combined(with: .opacity))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .clipped()
                .card(cornerRadius: 10)
                .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.9), value: index)
        }
    }

    /// When the next lines begin.
    static func changes(in lines: [LyricLine], track: NowPlaying) -> [Date] {
        guard track.isPlaying else { return [track.readAt] }
        return [track.readAt] + lines.filter { $0.time > track.position }
            .map { track.readAt.addingTimeInterval($0.time - track.position) }
    }
}
