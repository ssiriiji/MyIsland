#if DEBUG
import IslandCore
import SwiftUI

/// A window for tuning the glass and its motion with made-up data: `MyIsland --glass-demo`.
/// The island itself doesn't start, and nothing here is used by the app.
enum GlassDemo {
    static var isRequested: Bool { CommandLine.arguments.contains("--glass-demo") }
    private static let stageHeight: CGFloat = 330
    private static var windows: [NSWindow] = []

    static func open() {
        NSApp.setActivationPolicy(.regular)
        let tuning = GlassTuning()
        let size = CGSize(width: 860, height: 610)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .closable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "ทดลอง Liquid Glass"
        window.isReleasedWhenClosed = false
        let controls = NSHostingView(rootView: GlassDemoControls(tuning: tuning, stageHeight: stageHeight))
        controls.sizingOptions = []
        window.contentView = controls
        window.center()

        // A clear window over the background, because in the app the glass also looks through its window.
        let stage = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        stage.isOpaque = false
        stage.backgroundColor = .clear
        stage.hasShadow = false
        stage.isReleasedWhenClosed = false
        let island = NSHostingView(rootView: GlassIsland(tuning: tuning))
        island.sizingOptions = []
        stage.contentView = island
        let area = window.contentRect(forFrameRect: window.frame)
        stage.setFrame(CGRect(x: area.minX, y: area.maxY - stageHeight, width: area.width, height: stageHeight), display: true)
        window.addChildWindow(stage, ordered: .above)

        windows = [window, stage]
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
            MainActor.assumeIsolated { NSApp.terminate(nil) }
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}

enum GlassDemoStage: String, CaseIterable {
    case collapsed = "หุบ", notice = "แจ้งเตือน", music = "เพลง", expanded = "ขยาย"

    /// Black like the notch, without glass.
    var isClosed: Bool { self == .collapsed || self == .music }
}

enum GlassDemoBackground: String, CaseIterable {
    case white = "ขาว", black = "ดำ", busy = "ลวดลาย"
}

/// The values being tuned. They are kept, in a place of their own, so they are still there next time.
@Observable
final class GlassTuning {
    static let store = UserDefaults(suiteName: "dev.local.MyIsland.glass-demo")!
    static let defaults: [String: Double] = ["bounce": 0.22, "response": 0.4, "radius": 30, "shade": 0.55, "delay": 0.08]

    var stage = GlassDemoStage.music
    var background = GlassDemoBackground.busy
    var isClear = store.object(forKey: "isClear") as? Bool ?? true { didSet { Self.store.set(isClear, forKey: "isClear") } }
    var values = defaults.merging(store.dictionary(forKey: "values") as? [String: Double] ?? [:]) { $1 } {
        didSet { Self.store.set(values, forKey: "values") }
    }
    /// Tries the accessibility settings without changing them for the whole Mac.
    var reducesMotion = false
    var reducesTransparency = false
    let model = GlassTuning.sampleModel()

    subscript(key: String) -> Double {
        get { values[key] ?? 0 }
        set { values[key] = newValue }
    }

    func reset() {
        values = Self.defaults
        isClear = true
    }

    var summary: String {
        "glass=\(isClear ? "clear" : "regular") " + ["bounce", "response", "radius", "shade", "delay"]
            .map { "\($0)=\(String(format: "%.2f", self[$0]))" }.joined(separator: " ")
    }

    private static func sampleModel() -> IslandModel {
        let model = Snapshots.model(.media)
        model.notice = nil
        model.lyrics = []
        model.artwork = NSImage(size: CGSize(width: 600, height: 600), flipped: false) { area in
            NSGradient(colors: [.systemIndigo, .systemPink, .systemOrange])?.draw(in: area, angle: 60)
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(ovalIn: area.insetBy(dx: 190, dy: 190)).fill()
            return true
        }
        model.accent = RGB(1, 0.5, 0.65)
        model.onMusicCommand = { [weak model] command in
            guard command == .playPause, let track = model?.track else { return }
            model?.track = NowPlaying(reply: [track.isPlaying ? "paused" : "playing", "1", track.title, track.artist, "208", "73", "", "true"]
                .joined(separator: "\u{1F}"), app: .appleMusic, readAt: .now)
        }
        return model
    }
}

// MARK: - The island

/// One shape and one cover that change size, so every change can turn around halfway.
struct GlassIsland: View {
    let tuning: GlassTuning
    @Environment(\.accessibilityReduceMotion) private var systemReducesMotion
    @Environment(\.accessibilityReduceTransparency) private var systemReducesTransparency

    private var reducesMotion: Bool { systemReducesMotion || tuning.reducesMotion }
    private var isSolid: Bool { systemReducesTransparency || tuning.reducesTransparency }

    var body: some View {
        let stage = tuning.stage
        ZStack(alignment: .top) {
            // With Reduce Motion each state is a view of its own, so they fade instead of stretching.
            island(stage)
                .id(reducesMotion ? stage.rawValue : "")
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .animation(reducesMotion ? .easeInOut(duration: 0.2)
                                 : .spring(response: tuning["response"], dampingFraction: 1 - tuning["bounce"]), value: stage)
    }

    private func island(_ stage: GlassDemoStage) -> some View {
        let look = look(stage)
        let shape = IslandShape(topRadius: look.top, bottomRadius: look.bottom)
        return ZStack {
            // Always there, so it grows with the shape. One that is added later starts at its full size.
            Color.clear.glassEffect(stage.isClosed ? .identity : tuning.isClear && !isSolid ? .clear : .regular, in: shape)
            shade(stage).clipShape(shape)
        }
        .overlay(alignment: .top) {
            content(stage)
                .shadow(color: .black.opacity(stage.isClosed ? 0 : 0.35), radius: 3, y: 1)
                .frame(width: look.size.width, height: look.size.height, alignment: .top)
                .clipShape(shape) // Nothing shows outside while the shape is still small.
        }
        .overlay(alignment: .topLeading) { cover(stage) }
        .foregroundStyle(.primary)
        .environment(\.colorScheme, .dark)
        .environment(\.islandAccent, .white)
        .frame(width: look.size.width, height: look.size.height)
    }

    private func look(_ stage: GlassDemoStage) -> (size: CGSize, top: CGFloat, bottom: CGFloat) {
        let notch = NotchGeometry.fallbackSize
        switch stage {
        case .collapsed: return (notch, 0, 10)
        case .music: return (CGSize(width: notch.width + 2 * NotchGeometry.wingWidth, height: notch.height), 6, 12)
        case .notice:
            let extra = NotchGeometry.noticeExtraSize
            return (CGSize(width: notch.width + extra.width, height: notch.height + extra.height), 12, 22)
        case .expanded: return (ExpandedLayout.media.size(notchHeight: notch.height), 0, tuning["radius"])
        }
    }

    /// The one dark layer. It hides the notch at the top and keeps text readable below.
    private func shade(_ stage: GlassDemoStage) -> some View {
        let low = stage.isClosed ? 1 : isSolid ? max(tuning["shade"], 0.88) : tuning["shade"]
        return LinearGradient(stops: [.init(color: .black, location: 0),
                                      .init(color: .black.opacity(low + (1 - low) * 0.6), location: 0.2),
                                      .init(color: .black.opacity(low), location: 0.5),
                                      .init(color: .black.opacity(low), location: 1)],
                              startPoint: .top, endPoint: .bottom)
    }

    /// Comes in once the shape is on its way, and leaves at once.
    private var reveal: AnyTransition {
        reducesMotion ? .opacity : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.22).delay(tuning["delay"])),
                                               removal: .opacity.animation(.easeOut(duration: 0.1)))
    }

    @ViewBuilder private func content(_ stage: GlassDemoStage) -> some View {
        switch stage {
        case .collapsed: EmptyView()
        case .music:
            SoundBars(color: tuning.model.accent, isPlaying: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(height: NotchGeometry.fallbackSize.height)
                .padding(.horizontal, 13)
                .transition(reveal)
        case .notice:
            HStack(spacing: 8) {
                Image(systemName: "battery.100percent.bolt").foregroundStyle(.green)
                Text("กำลังชาร์จ 82%").monospacedDigit()
            }
            .font(.system(size: 13, weight: .semibold))
            .frame(height: NotchGeometry.noticeExtraSize.height)
            .padding(.top, NotchGeometry.fallbackSize.height)
            .transition(reveal)
        case .expanded:
            VStack(spacing: 0) {
                TopBar(model: tuning.model).allowsHitTesting(false) // Its buttons do real things.
                MediaView(model: tuning.model, showsCover: false)
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 16)
            }
            // Its final size from the start, so nothing inside moves while the shape grows.
            .frame(width: ExpandedLayout.media.size(notchHeight: NotchGeometry.fallbackSize.height).width, height: ExpandedLayout.media.size(notchHeight: NotchGeometry.fallbackSize.height).height)
            .transition(reveal)
        }
    }

    /// The same view beside the notch and in the player.
    private func cover(_ stage: GlassDemoStage) -> some View {
        let isLarge = stage == .expanded
        // The panel's side is one margin away, so this corner runs parallel to the panel's.
        let radius = isLarge ? max(tuning["radius"] - 16, 8) : 6
        return CoverView(artwork: tuning.model.artwork, size: isLarge ? MediaView.coverSize : 22, cornerRadius: radius)
            .shadow(color: .black.opacity(isLarge ? 0.3 : 0), radius: 10, y: 3)
            .offset(x: isLarge ? 16 : 13, y: isLarge ? 84 : 5)
            .opacity(isLarge || stage == .music ? 1 : 0)
            .allowsHitTesting(false)
    }
}

// MARK: - The controls

struct GlassDemoControls: View {
    @Bindable var tuning: GlassTuning
    let stageHeight: CGFloat
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            background.frame(height: stageHeight).clipped()
            Divider()
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 16) {
                    picker("สถานะ", $tuning.stage)
                    Button("ลองย้อนกลางทาง", action: turnAround)
                }
                HStack(spacing: 16) {
                    Picker("กระจก", selection: $tuning.isClear) {
                        Text("ใส (clear)").tag(true)
                        Text("ปกติ (regular)").tag(false)
                    }
                    .pickerStyle(.segmented)
                    picker("พื้นหลัง", $tuning.background)
                }
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 7) {
                    slider("ความเด้ง", "bounce", 0...0.5)
                    slider("เวลาที่ใช้ (น้อย = เร็ว)", "response", 0.2...0.9)
                    slider("รัศมีมุม", "radius", 16...44)
                    slider("ความเข้มของชั้นสีดำ", "shade", 0...0.95)
                    slider("เนื้อหาโผล่ช้ากว่ารูปทรง", "delay", 0...0.3)
                }
                HStack(spacing: 16) {
                    Toggle("ลอง Reduce Motion", isOn: $tuning.reducesMotion)
                    Toggle("ลอง Reduce Transparency", isOn: $tuning.reducesTransparency)
                    Spacer()
                    Button("คืนค่าเริ่มต้น", action: tuning.reset)
                    Button(copied ? "คัดลอกแล้ว" : "คัดลอกค่า") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(tuning.summary, forType: .string)
                        copied = true
                    }
                }
            }
            .padding(20)
            Spacer(minLength: 0)
        }
        .onChange(of: tuning.summary) { copied = false }
    }

    /// Opens, and changes its mind twice before it gets there.
    private func turnAround() {
        Task {
            tuning.stage = .music
            try? await Task.sleep(for: .milliseconds(900))
            for stage in [GlassDemoStage.expanded, .music, .expanded] {
                tuning.stage = stage
                try? await Task.sleep(for: .milliseconds(160))
            }
        }
    }

    private func picker<Value: Hashable & CaseIterable & RawRepresentable>(_ title: String, _ value: Binding<Value>) -> some View
    where Value.RawValue == String, Value.AllCases: RandomAccessCollection {
        Picker(title, selection: value) {
            ForEach(Value.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
    }

    private func slider(_ title: String, _ key: String, _ range: ClosedRange<Double>) -> some View {
        GridRow {
            Text(title)
            Slider(value: $tuning[key], in: range).accessibilityLabel(title)
            Text(key == "radius" ? String(format: "%.0f pt", tuning[key]) : String(format: "%.2f", tuning[key]))
                .monospacedDigit()
                .frame(width: 52, alignment: .trailing)
        }
    }

    @ViewBuilder private var background: some View {
        switch tuning.background {
        case .white: Color.white
        case .black: Color.black
        case .busy:
            // Stripes, bright spots and text, the hardest things to read over.
            Canvas { canvas, size in
                canvas.fill(Path(CGRect(origin: .zero, size: size)),
                            with: .linearGradient(Gradient(colors: [.yellow, .orange, .pink, .cyan]), startPoint: .zero,
                                                  endPoint: CGPoint(x: size.width, y: size.height)))
                for index in 0..<30 {
                    let x = CGFloat(index) * 32
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: 0))
                    line.addLine(to: CGPoint(x: x - 120, y: size.height))
                    canvas.stroke(line, with: .color(index.isMultiple(of: 2) ? .white : .black.opacity(0.7)), lineWidth: 9)
                }
                for index in 0..<9 {
                    canvas.draw(Text("ตัวหนังสือบนเว็บ Example text").font(.system(size: 20, weight: .bold)).foregroundStyle(.black),
                                at: CGPoint(x: CGFloat(index % 3) * 300 + 130, y: CGFloat(index / 3) * 100 + 60))
                }
            }
        }
    }
}
#endif
