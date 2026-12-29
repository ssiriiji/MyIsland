import IslandCore
import SwiftUI

/// The player on the lock screen.
struct PlayerView: View {
    let track: NowPlaying
    let artwork: NSImage?
    let accent: RGB
    let send: (MusicScripts.Command) -> Void
    let seek: (TimeInterval) -> Void
    /// Off where the art is already shown large. The title is then centered.
    var showsCover = true
    /// A click on the art or title.
    var onTap: (() -> Void)?
    /// Where the time bar is being dragged to.
    @State private var dragPosition: TimeInterval?
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 15) {
                if showsCover {
                    CoverView(artwork: artwork, size: 66, cornerRadius: 15)
                        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                        .scaleEffect(track.isPlaying ? 1 : 0.9)
                        .animation(reducesMotion ? nil : .spring(response: 0.45, dampingFraction: 0.7), value: track.isPlaying)
                } else {
                    Color.clear.frame(width: SoundBarsView.size.width, height: 1) // Keeps the title in the middle.
                    Spacer(minLength: 0)
                }
                VStack(alignment: showsCover ? .leading : .center, spacing: 1) {
                    Marquee(text: track.title, size: 17, weight: .semibold)
                    Text(track.artist).font(.system(size: 15)).foregroundStyle(.primary.opacity(0.85))
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                SoundBars(color: accent, isPlaying: track.isPlaying)
            }
            .contentShape(.rect)
            .onTapGesture { onTap?() }
            progress.padding(.top, 14).padding(.bottom, 10)
            HStack(spacing: 44) {
                button("backward.fill", "เพลงก่อนหน้า", size: 24, .previous)
                button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "หยุด" : "เล่น", size: 34, .playPause)
                button("forward.fill", "เพลงถัดไป", size: 24, .next)
            }
        }
        .padding(.horizontal, LockScreenView.inset)
    }

    // Moves once a second, and only while the island is expanded and playing.
    private var progress: some View {
        TimelineView(.animation(minimumInterval: 1, paused: !track.isPlaying)) { timeline in
            let position = dragPosition ?? track.position(at: max(timeline.date, track.readAt))
            HStack(spacing: 8) {
                Text(NowPlaying.clock(position))
                TimeBar(track: track, position: position, dragPosition: $dragPosition, trackOpacity: 0.35, seek: seek)
                Text(track.duration > 0 ? "-" + NowPlaying.clock(track.duration - position) : "")
            }
            .font(.system(size: 11, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.primary.opacity(0.85))
        }
    }

    private func button(_ symbol: String, _ label: String, size: CGFloat, _ command: MusicScripts.Command) -> some View {
        Button { send(command) } label: {
            Image(systemName: symbol)
                .font(.system(size: size))
                .contentTransition(.symbolEffect(.replace.offUp))
                .frame(width: 46, height: 38)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

/// The time bar between the times, on Home and on the media page.
struct SongTime: View {
    let track: NowPlaying
    let seek: (TimeInterval) -> Void
    /// Where the bar is being dragged to.
    @State private var dragPosition: TimeInterval?

    // Moves once a second, and only while the island is expanded and playing.
    var body: some View {
        TimelineView(.animation(minimumInterval: 1, paused: !track.isPlaying)) { timeline in
            let position = dragPosition ?? track.position(at: max(timeline.date, track.readAt))
            HStack(spacing: 8) {
                Text(NowPlaying.clock(position)).fixedSize()
                TimeBar(track: track, position: position, dragPosition: $dragPosition, hasStraightEnd: true, seek: seek)
                Text(track.duration > 0 ? NowPlaying.clock(track.duration) : "").fixedSize()
            }
            .font(.detail.monospacedDigit()).foregroundStyle(.description)
        }
    }
}

/// Shows and changes where a song is.
struct TimeBar: View {
    let track: NowPlaying
    let position: TimeInterval
    /// Where the bar is being dragged to.
    @Binding var dragPosition: TimeInterval?
    var trackOpacity = 0.18
    /// The filled part ends in a straight line instead of a round one.
    var hasStraightEnd = false
    let seek: (TimeInterval) -> Void

    var body: some View {
        GeometryReader { bar in
            let filled = track.duration > 0 ? bar.size.width * position / track.duration : 0
            Capsule().fill(.primary.opacity(trackOpacity))
                .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: hasStraightEnd ? 0 : 5).fill(Color.primary.opacity(0.85)).frame(width: filled) }
                .clipShape(.capsule)
                .frame(height: dragPosition == nil ? 6 : 10)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(scrub(width: bar.size.width))
        }
        .frame(height: 16) // Taller than it looks, so it is easy to grab.
        .keyboardSlider { step in
            if track.duration > 0 { seek(min(max(0, position + step * 5), track.duration)) }
        }
        .animation(.easeOut(duration: 0.15), value: dragPosition == nil)
    }

    /// A click jumps, a drag jumps when let go.
    private func scrub(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                guard track.duration > 0, width > 0 else { return }
                dragPosition = min(max(0, drag.location.x / width), 1) * track.duration
            }
            .onEnded { _ in
                if let dragPosition { seek(dragPosition) }
                dragPosition = nil
            }
    }
}

/// Album art, or a note while there is none.
struct CoverView: View {
    let artwork: NSImage?
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        ZStack {
            Color.primary.opacity(0.12)
            if let artwork {
                Image(nsImage: artwork).resizable().scaledToFill()
            } else {
                Image(systemName: "music.note").font(.system(size: size * 0.4)).foregroundStyle(.primary.opacity(0.5))
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
    }
}
