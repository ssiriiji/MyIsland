import Foundation

/// A place from Open-Meteo's search.
public struct City: Codable, Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let admin1: String?
    public let country: String?
    public let latitude: Double
    public let longitude: Double

    public init(id: Int, name: String, admin1: String? = nil, country: String? = nil,
                latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.admin1 = admin1
        self.country = country
        self.latitude = latitude
        self.longitude = longitude
    }

    public var fullName: String {
        var parts = [name]
        for part in [admin1, country].compactMap({ $0 }) where !parts.contains(part) { parts.append(part) }
        return parts.joined(separator: ", ")
    }

    /// Reads Open-Meteo's search reply, which has no `results` when nothing matches.
    public static func searchResults(from data: Data) throws -> [City] {
        struct Reply: Decodable { let results: [City]? }
        return try JSONDecoder().decode(Reply.self, from: data).results ?? []
    }

    /// For keeping the choice in the settings.
    public var stored: String {
        (try? JSONEncoder().encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    public init?(stored: String) {
        guard let city = try? JSONDecoder().decode(City.self, from: Data(stored.utf8)) else { return nil }
        self = city
    }
}

public struct Weather: Equatable, Sendable {
    public let temperature: Double
    /// A WMO weather code.
    public let code: Int
    public let isDay: Bool
    /// Today's highest and lowest, when the forecast has them.
    public let high: Double?
    public let low: Double?

    public init(temperature: Double, code: Int, isDay: Bool, high: Double? = nil, low: Double? = nil) {
        self.temperature = temperature
        self.code = code
        self.isDay = isDay
        self.high = high
        self.low = low
    }

    /// Reads Open-Meteo's forecast reply.
    public init(from data: Data) throws {
        struct Reply: Decodable {
            struct Current: Decodable {
                let temperature_2m: Double
                let weather_code: Int
                let is_day: Int
            }
            struct Daily: Decodable {
                let temperature_2m_max: [Double?]
                let temperature_2m_min: [Double?]
            }
            let current: Current
            let daily: Daily?
        }
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        let current = reply.current
        self.init(temperature: current.temperature_2m, code: current.weather_code, isDay: current.is_day == 1,
                  high: reply.daily?.temperature_2m_max.first ?? nil, low: reply.daily?.temperature_2m_min.first ?? nil)
    }

    /// The WMO code closest to a condition's name in Apple's WeatherKit.
    public static func code(appleCondition name: String) -> Int {
        switch name {
        case "clear", "mostlyClear", "hot", "frigid", "breezy", "windy": 0
        case "partlyCloudy": 2
        case "foggy", "haze", "smoky", "blowingDust": 45
        case "drizzle", "freezingDrizzle": 51
        case "rain", "sunShowers", "freezingRain", "sleet", "wintryMix": 61
        case "heavyRain", "tropicalStorm", "hurricane": 65
        case "snow", "flurries", "sunFlurries", "heavySnow", "blizzard", "blowingSnow": 71
        case "thunderstorms", "isolatedThunderstorms", "scatteredThunderstorms", "strongStorms", "hail": 95
        default: 3
        }
    }

    public var temperatureText: String { Self.text(temperature) }

    /// Nil when either end is missing.
    public var rangeText: String? {
        guard let high, let low else { return nil }
        return "สูง \(Self.text(high)) ต่ำ \(Self.text(low))"
    }

    public var highText: String? { high.map(Self.text) }
    public var lowText: String? { low.map(Self.text) }

    /// Where the temperature is between today's lowest, 0, and highest, 1.
    public var rangePosition: Double? {
        guard let high, let low, high > low else { return nil }
        return min(max((temperature - low) / (high - low), 0), 1)
    }

    private static func text(_ degrees: Double) -> String { "\(Int(degrees.rounded()))°" }

    /// What the sky looks like, for the color behind the weather.
    public enum Sky: CaseIterable, Sendable { case clearDay, clearNight, cloudy, cloudyNight, rain, storm, snow }

    public var sky: Sky {
        switch code {
        case 0, 1, 2: isDay ? .clearDay : .clearNight
        case 51...67, 80...82: isDay ? .rain : .cloudyNight
        case 71...77, 85, 86: isDay ? .snow : .cloudyNight
        case 95...99: .storm
        default: isDay ? .cloudy : .cloudyNight
        }
    }

    public var symbol: String { look.symbol }
    public var label: String { look.label }

    private var look: (symbol: String, label: String) {
        switch code {
        case 0: (isDay ? "sun.max.fill" : "moon.stars.fill", isDay ? "แดดออก" : "ฟ้าใส")
        case 1, 2: (isDay ? "cloud.sun.fill" : "cloud.moon.fill", "มีเมฆบางส่วน")
        case 3: ("cloud.fill", "เมฆมาก")
        case 45, 48: ("cloud.fog.fill", "หมอก")
        case 51...57: ("cloud.drizzle.fill", "ฝนปรอย")
        case 61, 63, 66, 80, 81: ("cloud.rain.fill", "ฝนตก")
        case 65, 67, 82: ("cloud.heavyrain.fill", "ฝนตกหนัก")
        case 71...77, 85, 86: ("cloud.snow.fill", "หิมะตก")
        case 95...99: ("cloud.bolt.rain.fill", "ฝนฟ้าคะนอง")
        default: ("cloud.fill", "ไม่ทราบสภาพอากาศ")
        }
    }
}
