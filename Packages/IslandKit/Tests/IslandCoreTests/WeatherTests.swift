import Foundation
import Testing
@testable import IslandCore

@Test func readsForecast() throws {
    let data = Data(#"{"latitude":13.75,"current":{"time":"2026-12-28T20:00","interval":900,"temperature_2m":27.6,"weather_code":2,"is_day":0}}"#.utf8)
    let weather = try Weather(from: data)
    #expect(weather == Weather(temperature: 27.6, code: 2, isDay: false))
    #expect(weather.temperatureText == "28°")
    #expect(weather.symbol == "cloud.moon.fill")
    #expect(weather.rangeText == nil)
}

@Test func readsTodaysRange() throws {
    let data = Data(#"{"current":{"temperature_2m":27.6,"weather_code":2,"is_day":1},"daily":{"time":["2026-12-28"],"temperature_2m_max":[32.6],"temperature_2m_min":[22.1]}}"#.utf8)
    #expect(try Weather(from: data).rangeText == "สูง 33° ต่ำ 22°")
}

@Test func roundsSmallNegativesToPlainZero() {
    #expect(Weather(temperature: -0.3, code: 0, isDay: true).temperatureText == "0°")
}

@Test func readsCitiesAndStoresTheChoice() throws {
    let data = Data(#"{"results":[{"id":1,"name":"Bangkok","latitude":13.75,"longitude":100.5,"admin1":"Bangkok","country":"Thailand"}]}"#.utf8)
    let city = try #require(try City.searchResults(from: data).first)
    #expect(city.fullName == "Bangkok, Thailand")
    #expect(City(stored: city.stored) == city)
}

@Test func noMatchesAndNoChoice() throws {
    #expect(try City.searchResults(from: Data(#"{"generationtime_ms":0.5}"#.utf8)).isEmpty)
    #expect(City(stored: "") == nil)
}

@Test func provincesAreCompleteAndInThailand() {
    let all = ThaiProvinces.all
    #expect(all.count == 77)
    #expect(Set(all.map(\.id)).count == 77)
    #expect(all.allSatisfy { (5.5...20.6).contains($0.latitude) && (97.3...105.7).contains($0.longitude) })
}

@Test func placesTheTemperatureInTodaysRange() {
    func position(_ temperature: Double, _ high: Double?, _ low: Double?) -> Double? {
        Weather(temperature: temperature, code: 0, isDay: true, high: high, low: low).rangePosition
    }
    #expect(position(25, 30, 20) == 0.5)
    #expect(position(33, 30, 20) == 1)
    #expect(position(25, nil, 20) == nil)
    #expect(position(20, 20, 20) == nil)
}

@Test func skyFollowsWeatherAndTime() {
    func sky(_ code: Int, _ isDay: Bool) -> Weather.Sky { Weather(temperature: 20, code: code, isDay: isDay).sky }
    #expect(sky(0, true) == .clearDay)
    #expect(sky(2, false) == .clearNight)
    #expect(sky(3, true) == .cloudy)
    #expect(sky(45, false) == .cloudyNight)
    #expect(sky(61, true) == .rain)
    #expect(sky(81, false) == .cloudyNight)
    #expect(sky(71, true) == .snow)
    #expect(sky(95, false) == .storm)
}
