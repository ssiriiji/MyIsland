import IslandCore
import SwiftUI

/// A small glass player over the wallpaper. Clicking the song fills the screen with its art.
struct LockScreenView: View {
    /// The same space on every side of the card.
    static let inset: CGFloat = 24
    static let cardWidth: CGFloat = 400
    /// Room around the card for its shadow and spring.
    static let margin: CGFloat = 20
    /// How far the large art moves down while the user and password field are hidden.
    static let drop: CGFloat = 70

    let model: IslandModel
    var onToggle: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        let isFull = model.showsFullArt
        let isLow = isFull && !model.showsPasswordField
        ZStack(alignment: .bottom) {
            if model.showsPlayer, let track = model.track {
                if isFull {
                    // LockBackdrop shows the art. This only catches clicks, which fully clear pixels would let through.
                    Color.black.opacity(0.01).contentShape(.rect).onTapGesture(perform: onToggle)
                }
                VStack(spacing: 26) {
                    if isFull {
                        LockClock(artwork: model.artwork).transition(.opacity)
                        cover(isPlaying: track.isPlaying)
                            .transition(reducesMotion ? .opacity : .scale(scale: 0.25, anchor: .bottom).combined(with: .opacity))
                    }
                    card(track, isFull: isFull)
                }
                .padding(.top, isFull ? 56 + (isLow ? Self.drop : 0) : 0) // Below the notch.
                .padding(.bottom, Self.margin + (isLow ? 0 : Self.drop))
                .transition(reducesMotion ? .opacity : AnyTransition(.blurReplace))
            }
        }
        // Everything hangs from the bottom edge, which stays put when the window grows.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea()
        .environment(\.savesPower, Energy.shared.isSaving || reducesMotion)
        .foregroundStyle(.white) // Glass would otherwise turn it dark over a light wallpaper.
        .environment(\.colorScheme, .dark)
        .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.86), value: isFull)
        .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.86), value: isLow)
        .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85), value: model.showsPlayer)
    }

    private func card(_ track: NowPlaying, isFull: Bool) -> some View {
        PlayerView(track: track, artwork: model.artwork, accent: model.accent,
                   send: model.onMusicCommand, seek: model.onSeek, showsCover: !isFull, onTap: onToggle)
            .shadow(color: .black.opacity(0.45), radius: 5, y: 1) // Keeps text readable on clear glass.
            .padding(.vertical, isFull ? 16 : Self.inset)
            .frame(width: Self.cardWidth)
            .background { glass(isFull: isFull) }
    }

    /// Full glass is frosted. A thin layer of it, tinted by the art, keeps what is behind the card sharp.
    private func glass(isFull: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: isFull ? 28 : 36, style: .continuous)
        let accent = Color(red: model.accent.red, green: model.accent.green, blue: model.accent.blue)
        return ZStack {
            Color.clear.glassEffect(.clear, in: shape).opacity(isFull ? 0.25 : 0.4)
            shape.fill(LinearGradient(colors: [accent.opacity(0.06), accent.opacity(isFull ? 0.08 : 0.2)], startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(isFull ? 0.3 : 0.55), .white.opacity(0.15), accent.opacity(0.7)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
    }

    private func cover(isPlaying: Bool) -> some View {
        Color.white.opacity(0.12)
            .overlay {
                if let artwork = model.artwork {
                    Image(nsImage: artwork).resizable().scaledToFill()
                } else {
                    Image(systemName: "music.note").font(.system(size: 80)).opacity(0.5)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 12, style: .continuous))
            .frame(maxWidth: 400, maxHeight: 400) // Takes what the clock and card leave.
            .shadow(color: .black.opacity(0.4), radius: 24, y: 10)
            .scaleEffect(isPlaying ? 1 : 0.94)
            .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.7), value: isPlaying)
            .onTapGesture(perform: onToggle)
            .accessibilityLabel("ย่อปกเพลง")
            .accessibilityAddTraits(.isButton)
    }
}

/// Dims the wallpaper behind the small card, or covers the whole screen with the art.
/// It has a window of its own, above the lock screen, that ignores clicks.
/// The art hides the user and password field until a key is pressed, then thins out around them.
struct LockBackdrop: View {
    /// Just around the picture, name and password field, measured from the bottom of the screen.
    static let opening = CGRect(x: 0, y: 36, width: 230, height: 140)
    /// How much art stays in the opening, so it blends in and the text under it stays readable.
    static let veil = 0.35

    let model: IslandModel
    let screen: CGSize
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @State private var backdrop: NSImage?

    var body: some View {
        let isShown = model.showsPlayer && model.track != nil
        ZStack {
            if isShown, !model.showsFullArt {
                // Lightest at the top, so the macOS clock under it stays bright.
                LinearGradient(stops: [.init(color: .black.opacity(0.12), location: 0),
                                       .init(color: .black.opacity(0.4), location: 0.55),
                                       .init(color: .black.opacity(0.4), location: 0.8),
                                       .init(color: .black.opacity(0.3), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .transition(.opacity)
            }
            if isShown, model.showsFullArt {
                Color.black
                    .overlay { if let backdrop { Image(nsImage: backdrop).resizable().scaledToFill().transition(.opacity) } }
                    .overlay { Color.black.opacity(0.4) }
                    .clipped()
                    .mask {
                        Color.black
                            .overlay(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 60, style: .continuous)
                                    .fill(.black.opacity(1 - Self.veil))
                                    .frame(width: Self.opening.width, height: Self.opening.height)
                                    .blur(radius: 18)
                                    .opacity(model.showsPasswordField ? 1 : 0)
                                    .padding(.bottom, Self.opening.minY)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                    }
                    .overlay(alignment: .bottom) {
                        Text("ใช้ Touch ID หรือกด Enter เพื่อป้อนรหัสผ่าน")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
                            .padding(.bottom, 54) // Where macOS has its own.
                            .opacity(model.showsPasswordField ? 0 : 1)
                    }
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.86), value: model.showsFullArt)
        .animation(.easeOut(duration: 0.2), value: model.showsPasswordField)
        .animation(reducesMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85), value: model.showsPlayer)
        .task(id: model.artwork.map(ObjectIdentifier.init)) {
            let art = model.artwork?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            let made = if let art { await Backdrop.make(from: art, filling: screen) } else { CGImage?.none }
            guard !Task.isCancelled else { return }
            let new = made.map { NSImage(cgImage: $0, size: screen) }
            withAnimation(.easeInOut(duration: 0.4)) { backdrop = new }
        }
    }
}

/// Stands in for the macOS clock, which the art covers. The digits are cut from a bright copy of the art.
private struct LockClock: View {
    let artwork: NSImage?
    private static let locale = Locale(identifier: "en_US")

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(spacing: -8) {
                Text(timeline.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Self.locale))
                    .font(.system(size: 23, weight: .semibold, design: .serif))
                Text(timeline.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "en_GB")))
                    .font(.system(size: 108, weight: .heavy, design: .serif))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .fixedSize()
            .foregroundStyle(.white)
            .overlay {
                Color.white
                    .overlay { if let artwork { Image(nsImage: artwork).resizable().scaledToFill().blur(radius: 14) } }
                    .overlay { Color.white.opacity(0.55) }
                    .clipped()
                    .blendMode(.sourceAtop)
            }
            .compositingGroup()
            .shadow(color: .white.opacity(0.35), radius: 0.5, y: -0.5) // A lit upper edge.
            .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
        }
        .allowsHitTesting(false)
    }
}
