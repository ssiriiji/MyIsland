import IslandCore
import SwiftUI

struct TimerView: View {
    let timer: TimerStore
    @Bindable var keepAwake: KeepAwake
    @Environment(\.islandAccent) private var tint

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if timer.countdown.isActive { running } else { presets }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tile()
            Button { keepAwake.isOn.toggle() } label: {
                VStack(spacing: 8) {
                    SwitchMark(symbol: keepAwake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer", isOn: keepAwake.isOn)
                    Text("ไม่ให้หลับ").font(.heading)
                    Text(keepAwake.isOn ? "เปิด" : "ปิด").font(.detail).foregroundStyle(.description)
                }
                .frame(width: 140)
                .frame(maxHeight: .infinity)
                .tile()
                .contentShape(.rect)
            }
            .buttonStyle(.island)
            .help("จอและเครื่องจะไม่หลับเองจนกว่าจะปิด แต่พับฝาแล้วยังหลับ")
            .accessibilityAddTraits(keepAwake.isOn ? .isSelected : [])
        }
    }

    private var presets: some View {
        VStack(spacing: 12) {
            Text("จับเวลาถอยหลัง (นาที)").font(.detail).foregroundStyle(.description)
            HStack(spacing: 8) {
                ForEach([1, 5, 10, 15, 25, 45, 60], id: \.self) { minutes in
                    Button { timer.start(minutes: minutes) } label: {
                        Text("\(minutes)")
                            .font(.heading)
                            .monospacedDigit()
                            .frame(width: 42, height: 42)
                            .background(.primary.opacity(0.1), in: .circle)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("\(minutes) นาที")
                }
            }
        }
    }

    private var running: some View {
        TimelineView(.animation(minimumInterval: 1, paused: !timer.countdown.isRunning)) { timeline in
            let countdown = timer.countdown
            let left = countdown.remaining(at: max(timeline.date, .now))
            VStack(spacing: 8) {
                Text(NowPlaying.clock(left.rounded(.up)))
                    .font(.number)
                    .monospacedDigit()
                LevelBar(level: countdown.duration > 0 ? left / countdown.duration : 0)
                    .foregroundStyle(tint)
                HStack(spacing: 16) {
                    button(countdown.isRunning ? "pause.fill" : "play.fill", countdown.isRunning ? "หยุดชั่วคราว" : "จับเวลาต่อ") { timer.togglePause() }
                    button("goforward.60", "เพิ่ม 1 นาที") { timer.addMinute() }
                    button("xmark", "ยกเลิก") { timer.cancel() }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .frame(width: 30, height: 26)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .help(label)
        .accessibilityLabel(label)
    }
}
