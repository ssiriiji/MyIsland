import Foundation
import IslandCore

/// Gets the weather from Apple when the app may, otherwise from Open-Meteo. It asks only when the island opens and the last answer is old.
final class WeatherService {
    private static let refreshAfter: TimeInterval = 30 * 60
    private static let discardAfter: TimeInterval = 3 * 60 * 60

    var onChange: ((Weather?) -> Void)?
    private var city: City?
    private var isOn = false
    private var fetchedAt: Date?
    private var task: Task<Void, Never>?

    func use(_ city: City?, isOn: Bool) {
        guard city != self.city || isOn != self.isOn else { return }
        self.isOn = isOn
        task?.cancel()
        task = nil
        self.city = city
        fetchedAt = nil
        onChange?(nil)
        refreshIfNeeded()
    }

    func refreshIfNeeded() {
        guard isOn, task == nil, city != nil || AppleWeather.isAvailable else { return }
        let age = fetchedAt.map { Date.now.timeIntervalSince($0) } ?? .infinity
        guard age > Self.refreshAfter else { return }
        if fetchedAt != nil, age > Self.discardAfter { onChange?(nil) }

        task = Task { [weak self, city] in
            let weather: Weather? = if AppleWeather.isAvailable {
                try? await AppleWeather.fetch(city: city)
            } else if let city {
                try? await Self.fetch(city)
            } else { nil }
            guard !Task.isCancelled, let self else { return }
            self.task = nil
            guard let weather else { return } // Offline. The next opening tries again.
            self.fetchedAt = .now
            self.onChange?(weather)
        }
    }

    static func search(_ name: String) async throws -> [City] {
        try City.searchResults(from: await get("https://geocoding-api.open-meteo.com/v1/search", [
            "name": name, "count": "6", "language": "th", "format": "json",
        ]))
    }

    static func fetch(_ city: City) async throws -> Weather {
        try Weather(from: await get("https://api.open-meteo.com/v1/forecast", [
            "latitude": String(city.latitude), "longitude": String(city.longitude),
            "current": "temperature_2m,weather_code,is_day",
            "daily": "temperature_2m_max,temperature_2m_min", "timezone": "auto", "forecast_days": "1",
        ]))
    }

    private static func get(_ address: String, _ query: [String: String]) async throws -> Data {
        var components = URLComponents(string: address)!
        components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        let request = URLRequest(url: components.url!, timeoutInterval: 15)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
