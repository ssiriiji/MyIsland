import IslandCore
import SwiftUI

/// The tiles on Home that can be turned off.
enum HomeTile: String, CaseIterable {
    case song, date, weather, battery, awake

    var title: String {
        switch self {
        case .song: "เพลง"
        case .date: "วันที่และเวลา"
        case .weather: "สภาพอากาศ"
        case .battery: "แบตเตอรี่"
        case .awake: "ไม่ให้หลับ"
        }
    }

    var symbol: String {
        switch self {
        case .song: "music.note"
        case .date: "calendar"
        case .weather: "cloud.sun"
        case .battery: "battery.75percent"
        case .awake: "cup.and.saucer"
        }
    }
}

/// Marks what is selected or switched on, instead of the theme's own color.
enum AccentChoice: String, CaseIterable {
    case theme, blue, purple, pink, red, orange, yellow, green

    var name: String {
        switch self {
        case .theme: "ตามธีม"
        case .blue: "ฟ้า"
        case .purple: "ม่วง"
        case .pink: "ชมพู"
        case .red: "แดง"
        case .orange: "ส้ม"
        case .yellow: "เหลือง"
        case .green: "เขียว"
        }
    }

    var color: Color? {
        switch self {
        case .theme: nil
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        }
    }
}

/// The colored light around the large cover.
enum CoverGlow {
    static let standard = 0.3
    static let range = 0.0...0.8

    static func opacity(_ strength: Double, isPlaying: Bool) -> Double {
        min(max(strength, range.lowerBound), range.upperBound) * (isPlaying ? 1 : 0.4)
    }
}

enum MusicSource: String, CaseIterable {
    case automatic, appleMusic, spotify

    var name: String {
        switch self {
        case .automatic: "อัตโนมัติ"
        case .appleMusic: "Apple Music"
        case .spotify: "Spotify"
        }
    }

    var apps: Set<MusicApp> {
        switch self {
        case .automatic: [.appleMusic, .spotify]
        case .appleMusic: [.appleMusic]
        case .spotify: [.spotify]
        }
    }
}
