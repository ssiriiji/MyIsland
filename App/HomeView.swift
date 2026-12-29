import IslandCore
import SwiftUI

/// The song, the date, the weather and two controls, as tiles like those in Control Center.
struct HomeView: View {
    static let height: CGFloat = 124
    static let padding: CGFloat = 12
    static let coverSize: CGFloat = 44
    let model: IslandModel
    /// Off where something else draws the cover in the same place.
    var showsCover = true

    @AppStorage(SettingsKey.homeTiles) private var stored = ""
    @AppStorage(SettingsKey.theme) private var theme = Theme.glass

    var body: some View {
        let tiles = Arrangement<HomeTile>(stored: stored)
        let showsSong = tiles.shows(.song) && model.showsPlayer && model.track != nil
        let showsWeather = tiles.shows(.weather) && model.weather != nil
        let showsBattery = tiles.shows(.battery) && model.power != nil
        let showsControls = showsBattery || tiles.shows(.awake)
        let hasWide = tiles.shows(.date) || showsWeather // Without them the others share the width.
        HStack(spacing: 12) {
            if showsSong, let track = model.track { SongTile(model: model, track: track, showsCover: showsCover).frame(minWidth: hasWide ? 184 : 0, maxWidth: hasWide ? 184 : .infinity) }
            if tiles.shows(.date) { if theme == .glass { DateWidget(model: model) } else { DateTile() } }
            if showsWeather, let weather = model.weather { if theme == .glass { WeatherWidget(weather: weather) } else { WeatherTile(weather: weather) } }
            if showsControls {
                VStack(spacing: 12) {
                    if showsBattery, let power = model.power { BatteryControl(power: power) }
                    if tiles.shows(.awake) { KeepAwakeControl(keepAwake: model.keepAwake) }
                }
                .frame(minWidth: hasWide ? 164 : 0, maxWidth: hasWide ? 164 : .infinity)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            if !showsSong, !hasWide, !showsControls {
                Text("เลือกแผ่นที่จะแสดงได้ในตั้งค่า")
                    .font(.detail).foregroundStyle(.description)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: Self.height)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private extension View {
    /// Content starts at the top left, as in a widget.
    func homeTile() -> some View {
        padding(HomeView.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .tile()
    }

    /// The same shape, but solid with a color of its own, like Apple's widgets when they aren't clear.
    func homeWidget(_ fill: some ShapeStyle) -> some View {
        padding(HomeView.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fill, in: .rect(cornerRadius: Theme.cardRadius, style: .continuous))
            .compositingGroup() // One flat picture, or the glass theme's shadow would also blur around the letters.
    }
}

private extension Weather.Sky {
    /// Deep enough for small white text.
    var gradient: LinearGradient {
        let (top, bottom): (Color, Color) = switch self {
        case .clearDay: (Color(red: 0.20, green: 0.35, blue: 0.56), Color(red: 0.31, green: 0.47, blue: 0.69))
        case .clearNight: (Color(red: 0.04, green: 0.06, blue: 0.20), Color(red: 0.17, green: 0.21, blue: 0.43))
        case .cloudy: (Color(red: 0.27, green: 0.36, blue: 0.47), Color(red: 0.37, green: 0.45, blue: 0.55))
        case .cloudyNight: (Color(red: 0.10, green: 0.13, blue: 0.20), Color(red: 0.23, green: 0.28, blue: 0.37))
        case .rain: (Color(red: 0.17, green: 0.26, blue: 0.38), Color(red: 0.29, green: 0.40, blue: 0.52))
        case .storm: (Color(red: 0.11, green: 0.12, blue: 0.20), Color(red: 0.27, green: 0.27, blue: 0.40))
        case .snow: (Color(red: 0.30, green: 0.42, blue: 0.56), Color(red: 0.38, green: 0.47, blue: 0.58))
        }
        return LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }
}

private struct SongTile: View {
    let model: IslandModel
    let track: NowPlaying
    let showsCover: Bool
    /// Where the time bar is being dragged to.
    @State private var dragPosition: TimeInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                CoverView(artwork: model.artwork, size: HomeView.coverSize, cornerRadius: 8).opacity(showsCover ? 1 : 0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(track.title).font(.heading)
                    Text(track.artist).font(.detail).foregroundStyle(.description)
                }
                .lineLimit(1)
            }
            Spacer(minLength: 0)
            if track.duration > 0 { time } // A stream has no length to move in.
            HStack(spacing: 0) {
                button("backward.fill", "เพลงก่อนหน้า", .previous)
                button(track.isPlaying ? "pause.fill" : "play.fill", track.isPlaying ? "หยุด" : "เล่น", .playPause, isMain: true)
                button("forward.fill", "เพลงถัดไป", .next)
            }
        }
        .homeTile()
    }

    // Moves once a second, and only while the island is expanded and playing.
    private var time: some View {
        TimelineView(.animation(minimumInterval: 1, paused: !track.isPlaying)) { timeline in
            let position = dragPosition ?? track.position(at: max(timeline.date, track.readAt))
            HStack(spacing: 8) {
                Text(NowPlaying.clock(position)).fixedSize()
                TimeBar(track: track, position: position, dragPosition: $dragPosition, hasStraightEnd: true, seek: model.onSeek)
                Text(NowPlaying.clock(track.duration)).fixedSize()
            }
            .font(.detail.monospacedDigit()).foregroundStyle(.description)
        }
    }

    private func button(_ symbol: String, _ label: String, _ command: MusicScripts.Command, isMain: Bool = false) -> some View {
        Button { model.onMusicCommand(command) } label: {
            Image(systemName: symbol)
                .font(isMain ? .title : .title3)
                .contentTransition(.symbolEffect(.replace.offUp))
                .frame(width: 36, height: 36)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(label)
    }
}

private struct DateTile: View {
    private static let locale = Locale(identifier: "th_TH")

    // Updates once a minute, and only while the island is expanded.
    var body: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(spacing: 0) {
                // "อังคาร ธ.ค.", short like the date in the menu bar.
                Text(Self.text(timeline.date, .dateTime.weekday(.wide)).replacing("วัน", with: "", maxReplacements: 1)
                    + " " + Self.text(timeline.date, .dateTime.month(.abbreviated)))
                    .font(.heading).foregroundStyle(.description)
                Text(Self.text(timeline.date, .dateTime.day()))
                    .font(.day)
                    .fixedSize()
                    .frame(minHeight: 0, maxHeight: .infinity) // The line is taller than the digits, so it may overlap.
                Text(Self.text(timeline.date, .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                    .font(.detail.monospacedDigit()).foregroundStyle(.description)
                    .contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity)
            .lineLimit(1)
        }
        .homeTile()
        .accessibilityElement(children: .combine)
    }

    static func time(_ date: Date) -> String { text(date, .dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) }

    /// Made into text here, because a view would use the app's language instead of Thai.
    static func text(_ date: Date, _ format: Date.FormatStyle) -> String { date.formatted(format.locale(locale)) }
}

private struct WeatherTile: View {
    let weather: Weather
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(weather.temperatureText).font(.number)
                Spacer(minLength: 0)
                Image(systemName: weather.symbol)
                    .symbolRenderingMode(colorScheme == .light ? .hierarchical : .multicolor) // Its white clouds would vanish on white.
                    .font(.title2).frame(height: 40)
            }
            Spacer(minLength: 0)
            Text(weather.label).font(.heading)
            if let range = weather.rangeText { Text(range).font(.detail.monospacedDigit()).foregroundStyle(.description) }
        }
        .lineLimit(1)
        .homeTile()
        .accessibilityElement(children: .combine)
    }
}

/// The date like the calendar widget: a white sheet, a red weekday and a plain, large number.
private struct DateWidget: View {
    let model: IslandModel

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(alignment: .leading, spacing: 0) {
                Text(DateTile.text(timeline.date, .dateTime.weekday(.wide)))
                    .font(.detail.weight(.semibold)).foregroundStyle(Color(red: 0.87, green: 0.14, blue: 0.17))
                Text(DateTile.text(timeline.date, .dateTime.day()))
                    .font(.widget).foregroundStyle(.black.opacity(0.85)).fixedSize().frame(height: 36)
                Spacer(minLength: 0)
                switch model.agenda?.content(at: timeline.date) {
                case .event(let event, let others): EventLabel(event: event, others: others)
                case .nothingToday: Text("ไม่มีกิจกรรมในวันนี้").minimumScaleFactor(0.8)
                case .nothingLeft: Text("ไม่มีกิจกรรมแล้ว")
                case nil:
                    Text(DateTile.text(timeline.date, .dateTime.month(.wide)))
                    Text(DateTile.time(timeline.date)).monospacedDigit().contentTransition(.numericText())
                }
            }
            .font(.detail).foregroundStyle(.black.opacity(0.6))
            .lineLimit(1)
        }
        .homeWidget(.white)
        .accessibilityElement(children: .combine)
        .onAppear { model.onDateAppeared() }
    }
}

/// An event with a bar in the color of its calendar.
private struct EventLabel: View {
    let event: CalendarEvent
    let others: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(event.title.isEmpty ? "ไม่มีชื่อ" : event.title)
                .fontWeight(.semibold).foregroundStyle(.black.opacity(0.85))
            HStack(spacing: 4) {
                Text(time).monospacedDigit()
                if others > 0 { Text("+\(others)").accessibilityLabel("และอีก \(others) กิจกรรม") }
            }
        }
        .padding(.leading, 8)
        .overlay(alignment: .leading) {
            Capsule().fill(Color(red: event.color.red, green: event.color.green, blue: event.color.blue)).frame(width: 3)
        }
    }

    /// Only the ends that are today, because a time from another day would mislead.
    private var time: String {
        let startsToday = Calendar.current.isDateInToday(event.start), endsToday = Calendar.current.isDateInToday(event.end)
        return switch (event.isAllDay, startsToday, endsToday) {
        case (true, _, _), (_, false, false): "ทั้งวัน"
        case (_, true, true): "\(DateTile.time(event.start))–\(DateTile.time(event.end))"
        case (_, true, false): "เริ่ม \(DateTile.time(event.start))"
        case (_, false, true): "ถึง \(DateTile.time(event.end))"
        }
    }
}

/// The weather like Apple's widget: the place, a thin temperature, then the sky and today's range.
private struct WeatherWidget: View {
    let weather: Weather
    @AppStorage(SettingsKey.city) private var storedCity = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let city = City(stored: storedCity) {
                Text(city.name).font(.detail.weight(.semibold)).minimumScaleFactor(0.8)
            }
            Text(weather.temperatureText)
                .font(.widget.weight(.light)).fixedSize().frame(height: 34)
            Spacer(minLength: 0)
            Image(systemName: weather.symbol).symbolRenderingMode(.multicolor).font(.callout).frame(height: 14)
            Text(weather.label).minimumScaleFactor(0.8)
            if let high = weather.highText, let low = weather.lowText {
                Text("↑: \(high) ↓: \(low)").monospacedDigit().accessibilityLabel(weather.rangeText ?? "")
            }
        }
        .font(.detail.weight(.semibold)).foregroundStyle(.white)
        .lineLimit(1)
        .homeWidget(weather.sky.gradient)
        .litEdge(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A symbol in a circle with a title and a value, the way Control Center shows a control.
private struct ControlLabel: View {
    let symbol: String
    let title: String
    let value: String
    var tint = Color.primary
    /// A white circle marks what is switched on.
    var isOn = false
    /// A capsule can be pressed. What only informs is a tile like the date.
    var isSwitch = false

    var body: some View {
        HStack(spacing: 8) {
            SwitchMark(symbol: symbol, isOn: isOn, tint: AnyShapeStyle(tint), hasPlate: isSwitch)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.heading)
                Text(value).font(.detail.monospacedDigit()).foregroundStyle(.description)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(height: (HomeView.height - 12) / 2) // Two fill the height, and one keeps its shape.
        .background(.primary.opacity(Theme.cardFill), in: .rect(cornerRadius: isSwitch ? 28 : Theme.cardRadius, style: .continuous))
        .litEdge(RoundedRectangle(cornerRadius: isSwitch ? 28 : Theme.cardRadius, style: .continuous))
    }
}

private struct BatteryControl: View {
    let power: PowerStatus

    var body: some View {
        ControlLabel(symbol: power.symbol, title: "แบตเตอรี่",
                     value: power.isFull ? power.label : power.isPluggedIn ? "\(power.percent)% · \(power.label)" : "\(power.percent)%",
                     tint: power.isPluggedIn ? .green : power.percent <= 20 ? .red : .primary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("แบตเตอรี่ \(power.percent)% \(power.label)")
    }
}

private struct KeepAwakeControl: View {
    @Bindable var keepAwake: KeepAwake

    var body: some View {
        Button { keepAwake.isOn.toggle() } label: {
            ControlLabel(symbol: keepAwake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer", title: "ไม่ให้หลับ",
                         value: keepAwake.isOn ? "เปิด" : "ปิด", isOn: keepAwake.isOn, isSwitch: true)
                .contentShape(.capsule)
        }
        .buttonStyle(.island)
        .help("จอและเครื่องจะไม่หลับเองจนกว่าจะปิด แต่พับฝาแล้วยังหลับ")
        .accessibilityAddTraits(keepAwake.isOn ? .isSelected : [])
    }
}
