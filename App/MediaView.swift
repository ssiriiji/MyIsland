import IslandCore
import SwiftUI

/// The player in the open island: a large glowing cover, the time bar and the controls.
struct MediaView: View {
    static let coverSize = ExpandedLayout.media.contentHeight
    let model: IslandModel
    /// Off where something else draws the cover in the same place.
    var showsCover = true
    @AppStorage(SettingsKey.coverGlow) private var glowStrength = CoverGlow.standard
    @Environment(\.islandAccent) private var tint
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isOnGlass) private var isOnGlass
    @State private var dragPosition: TimeInterval?

    var body: some View {
        if let track = model.track {
            let showsLyrics = model.layout == .mediaWithLyrics
            HStack(spacing: 16) {
                CoverView(artwork: model.artwork, size: Self.coverSize, cornerRadius: Theme.cardRadius)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                            .strokeBorder(glow.opacity(CoverGlow.opacity(glowStrength, isPlaying: track.isPlaying)), lineWidth: 1)
                    }
                    .shadow(color: glow.opacity(CoverGlow.opacity(glowStrength, isPlaying: track.isPlaying)), radius: 14, y: 3)
                    .opacity(showsCover ? 1 : 0)
                VStack(alignment: .leading, spacing: 0) {
                    title(track)
                    Spacer(minLength: 4)
                    if showsLyrics {
                        LyricsView(track: track, lines: model.lyrics).transition(.opacity)
                        Spacer(minLength: 4)
                    }
                    time(track)
                    Spacer(minLength: 4)
                    controls(track)
                }
                .frame(height: model.layout.contentHeight)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } else {
            Label("เปิดเพลงใน Apple Music หรือ Spotify แล้วเพลงจะขึ้นที่นี่", systemImage: "music.note")
                .font(.detail)
                .foregroundStyle(.description)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .card(cornerRadius: Theme.cardRadius)
        }
    }

    private var glow: Color { Color(red: model.accent.red, green: model.accent.green, blue: model.accent.blue) }

    private func title(_ track: NowPlaying) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 0) {
                Marquee(text: track.title, size: NSFont.preferredFont(forTextStyle: .headline).pointSize, weight: .medium)
                Text("\(track.artist) · \(track.app == .spotify ? "Spotify" : "Apple Music")")
                    .font(.detail)
                    .foregroundStyle(.description)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            SoundBars(color: model.accent, isPlaying: track.isPlaying)
        }
    }

    // Moves once a second, and only while the island is expanded and playing.
    private func time(_ track: NowPlaying) -> some View {
        TimelineView(.animation(minimumInterval: 1, paused: !track.isPlaying)) { timeline in
            let position = dragPosition ?? track.position(at: max(timeline.date, track.readAt))
            VStack(spacing: 0) {
                TimeBar(track: track, position: position, dragPosition: $dragPosition, tint: tint.opacity(0.85),
                        showsKnob: true, seek: model.onSeek)
                HStack {
                    Text(NowPlaying.clock(position))
                    Spacer()
                    Text(track.duration > 0 ? NowPlaying.clock(track.duration) : "")
                }
                .font(.detail)
                .monospacedDigit()
                .foregroundStyle(.description)
            }
        }
    }

    private func controls(_ track: NowPlaying) -> some View {
        HStack(spacing: 12) {
            if let isFavorite = track.isFavorite {
                button(isFavorite ? "heart.fill" : "heart", isFavorite ? "เลิกชอบเพลงนี้" : "ชอบเพลงนี้", model.onFavorite)
                    .foregroundStyle(isFavorite && !isOnGlass ? Color.pink : .primary) // Red is too faint on glass, and the filled heart says enough.
            }
            button("backward.end.fill", "เพลงก่อนหน้า") { model.onMusicCommand(.previous) }
            Button { model.onMusicCommand(.playPause) } label: {
                Image(systemName: track.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3.weight(.bold))
                    .contentTransition(.symbolEffect(.replace.offUp))
                    .foregroundStyle(colorScheme == .light ? .white : .black)
                    .frame(width: 34, height: 34)
                    .background(.primary, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.press)
            .accessibilityLabel(track.isPlaying ? "หยุด" : "เล่น")
            button("forward.end.fill", "เพลงถัดไป") { model.onMusicCommand(.next) }
            Spacer(minLength: 8)
            if !model.lyrics.isEmpty {
                Button { model.showsLyrics.toggle() } label: {
                    HStack(spacing: 4) {
                        SwitchMark(symbol: model.showsLyrics ? "quote.bubble.fill" : "quote.bubble", isOn: model.showsLyrics, size: 22, font: .subheadline)
                        Text("เนื้อเพลง").font(.detail).fixedSize()
                    }
                    .frame(height: 24)
                    .contentShape(.rect)
                }
                .buttonStyle(.island)
                .accessibilityAddTraits(model.showsLyrics ? .isSelected : [])
            }
            if let volume = model.volume { VolumeControl(volume: volume, set: model.onVolume, mute: model.onMute) }
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .help(label)
        .accessibilityLabel(label)
    }
}

private struct VolumeControl: View {
    let volume: VolumeStatus
    let set: (Double) -> Void
    let mute: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Button(action: mute) {
                Image(systemName: volume.symbol)
                    .font(.headline.weight(.regular))
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.press)
            .accessibilityLabel(volume.isMuted ? "เปิดเสียง" : "ปิดเสียง")
            GeometryReader { bar in
                LevelBar(level: volume.isMuted ? 0 : Double(volume.percent) / 100)
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0).onChanged { set($0.location.x / bar.size.width) })
            }
            .frame(width: 64, height: 20)
            .keyboardSlider { set(Double(volume.percent) / 100 + $0 * 0.05) }
            .accessibilityElement()
            .accessibilityLabel("ระดับเสียง")
            .accessibilityValue("\(volume.percent)%")
            .accessibilityAdjustableAction { direction in
                set(Double(volume.percent + (direction == .increment ? 10 : -10)) / 100)
            }
        }
    }
}
