import SwiftUI

/// The only three text sizes in the open island, and one for the day of the month. They are system text styles, so macOS picks the Thai font.
extension Font {
    /// Time, temperature and percentages at a glance.
    /// Large and round, as in Apple's widgets. The largest style on the Mac is only 26 pt.
    static let number = Font.system(.largeTitle, design: .rounded).scaled(by: 1.35).weight(.medium).monospacedDigit()
    /// The day of the month: big, bold and round, as in the calendar widget on the iPhone's lock screen.
    static let day = Font.system(.largeTitle, design: .rounded).scaled(by: 2.1).weight(.semibold)
    /// The number in the date and weather widgets, plain and thin as in Apple's.
    static let widget = Font.system(.largeTitle).scaled(by: 1.4)
    /// Medium, because Thai letters look heavier than Latin ones at the same weight.
    static let heading = Font.system(.headline).weight(.medium)
    static let detail = Font.system(.subheadline)
}

/// Written out because styles are resolved off the main thread, which `@Entry` doesn't allow here.
private nonisolated struct OnGlassKey: EnvironmentKey {
    static let defaultValue = false
}

nonisolated extension EnvironmentValues {
    /// The Liquid Glass panel is behind the content.
    var isOnGlass: Bool {
        get { self[OnGlassKey.self] }
        set { self[OnGlassKey.self] = newValue }
    }
}

/// The system's secondary color, but brighter on glass, where something bright can show through, and darker on white.
/// Text draws `.secondary` at a fixed strength, so it can't be changed from outside.
nonisolated struct DescriptionStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        if environment.colorSchemeContrast == .increased { return AnyShapeStyle(.primary) }
        return environment.isOnGlass ? AnyShapeStyle(.white.opacity(0.82))
            : environment.colorScheme == .light ? AnyShapeStyle(.black.opacity(0.65)) : AnyShapeStyle(.secondary)
    }
}

nonisolated extension ShapeStyle where Self == DescriptionStyle {
    static var description: DescriptionStyle { DescriptionStyle() }
}

/// A color that says something, on text or a symbol. On glass and on white, colored letters are too hard to read,
/// so there they stay plain and a dot, bar, symbol or fill beside them has the color.
nonisolated struct SignalStyle: ShapeStyle {
    let color: Color

    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.isOnGlass || environment.colorScheme == .light || environment.colorSchemeContrast == .increased
            ? AnyShapeStyle(.primary) : AnyShapeStyle(color)
    }
}

nonisolated extension ShapeStyle where Self == SignalStyle {
    static func signal(_ color: Color) -> SignalStyle { SignalStyle(color: color) }
}
