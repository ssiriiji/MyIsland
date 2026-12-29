import CoreLocation
import IslandCore
import Security
import WeatherKit

/// Weather from Apple for the Mac's approximate location. Apple only allows it for apps signed by a paid developer
/// account, so until the app has that right, WeatherService keeps using Open-Meteo.
enum AppleWeather {
    static let isAvailable: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, "com.apple.developer.weatherkit" as CFString, nil) as? Bool == true
    }()

    /// - Parameter city: Used when the location is off or unknown.
    static func fetch(city: City?) async throws -> IslandCore.Weather {
        let place = await LocationFinder().find() ?? city.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        guard let place else { throw CLError(.locationUnknown) }
        let (current, daily) = try await WeatherKit.WeatherService.shared.weather(for: place, including: .current, .daily)
        let today = daily.first
        return IslandCore.Weather(temperature: current.temperature.converted(to: .celsius).value,
                                  code: IslandCore.Weather.code(appleCondition: current.condition.rawValue), isDay: current.isDaylight,
                                  high: today?.highTemperature.converted(to: .celsius).value,
                                  low: today?.lowTemperature.converted(to: .celsius).value)
    }
}

/// Asks once for a rough location, a few kilometers wide.
private final class LocationFinder: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var reply: CheckedContinuation<CLLocation?, Never>?

    func find() async -> CLLocation? {
        await withCheckedContinuation { reply in
            self.reply = reply
            manager.desiredAccuracy = kCLLocationAccuracyReduced
            manager.delegate = self // Reports the permission at once, and again when it is answered.
        }
    }

    private func finish(_ location: CLLocation?) {
        reply?.resume(returning: location)
        reply = nil
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            switch self.manager.authorizationStatus {
            case .notDetermined: self.manager.requestWhenInUseAuthorization()
            case .denied, .restricted: finish(nil)
            default: self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        MainActor.assumeIsolated { finish(last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { finish(nil) }
    }
}
