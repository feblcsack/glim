// SPDX-License-Identifier: GPL-3.0-or-later
// The weather where you are, from Open-Meteo (no key, no account): now, the day's high and low, sunrise and
// sunset, and rain hour by hour as six forecast models see it, so "3 of 6 say rain" can say how sure it is.
// Where you are comes from Location Services once, or from a city picked in Settings.

import Combine
import CoreLocation
import Foundation

struct WeatherNow: Equatable {
    var temperature: Double
    var feelsLike: Double
    var humidity: Double
    var wind: Double
    var code: Int
    var isDay: Bool
    var high: Double
    var low: Double
    var sunrise: Date?
    var sunset: Date?
    var uv: Double
}

/// One hour of rain: how many models expect any, of how many, and how much the wettest says.
struct RainHour: Equatable, Identifiable {
    var id: Date { time }
    let time: Date
    let wet: Int
    let models: Int
    let millimetres: Double

    var intensity: String { millimetres >= 4 ? "heavy" : millimetres >= 1 ? "moderate" : "light" }
}

final class WeatherService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var now: WeatherNow?
    @Published private(set) var rain: [RainHour] = []
    @Published private(set) var place = ""
    @Published private(set) var problem: String?
    @Published private(set) var loading = false

    /// Six models from six weather services, as Open-Meteo names them.
    static let models = ["ecmwf_ifs025", "gfs_seamless", "icon_seamless", "jma_seamless", "gem_seamless", "meteofrance_seamless"]

    private let locator = CLLocationManager()
    private var timer: Timer?
    private var fetched: Date?
    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        c.httpAdditionalHeaders = ["User-Agent": "Glim/0.1"]
        return URLSession(configuration: c)
    }()

    func start() {
        locator.delegate = self
        locator.desiredAccuracy = kCLLocationAccuracyKilometer
        timer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { [weak self] _ in self?.refresh() }
        refresh()
    }

    /// Fetches again; at most every five minutes unless `force`.
    func refresh(force: Bool = false) {
        let s = Settings.shared
        if !force, let fetched, Date().timeIntervalSince(fetched) < 300 { return }
        if s.weatherLat == 0 && s.weatherLon == 0 {
            useMyLocation()
            return
        }
        place = s.weatherCity
        fetch(lat: s.weatherLat, lon: s.weatherLon)
    }

    func useMyLocation() {
        switch locator.authorizationStatus {
        case .notDetermined: locator.requestWhenInUseAuthorization()
        case .denied, .restricted: problem = "Pick your city in Settings → Weather"
        default: locator.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorized { manager.requestLocation() }
        if manager.authorizationStatus == .denied { DispatchQueue.main.async { self.problem = "Pick your city in Settings → Weather" } }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        CLGeocoder().reverseGeocodeLocation(l) { [weak self] marks, _ in
            let name = marks?.first.flatMap { $0.locality ?? $0.administrativeArea } ?? "Here"
            DispatchQueue.main.async {
                let s = Settings.shared
                s.weatherCity = name
                s.weatherLat = l.coordinate.latitude
                s.weatherLon = l.coordinate.longitude
                self?.refresh(force: true)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async { self.problem = "Could not find where you are. Pick your city in Settings → Weather" }
    }

    // MARK: Cities

    struct City: Identifiable, Decodable, Equatable {
        let id: Int
        let name: String
        let latitude: Double
        let longitude: Double
        let country: String?
        let admin1: String?
        var label: String { [name, admin1, country].compactMap { $0 }.joined(separator: ", ") }
    }

    func search(_ name: String) async -> [City] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "6"), URLQueryItem(name: "language", value: "en")]
        struct Answer: Decodable { let results: [City]? }
        guard let url = c.url, let (data, _) = try? await session.data(from: url),
              let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return [] }
        return answer.results ?? []
    }

    func choose(_ city: City) {
        let s = Settings.shared
        s.weatherCity = city.name
        s.weatherLat = city.latitude
        s.weatherLon = city.longitude
        refresh(force: true)
    }

    // MARK: Fetching

    private func fetch(lat: Double, lon: Double) {
        loading = true
        let unit = Settings.shared.fahrenheit ? "fahrenheit" : "celsius"
        let base = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&timezone=auto&temperature_unit=\(unit)"
        let main = URL(string: base + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
                       + "&daily=temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max&forecast_days=2")!
        let ensemble = URL(string: base + "&hourly=precipitation&forecast_hours=12&models=" + Self.models.joined(separator: ","))!
        Task {
            async let a = try? session.data(from: main)
            async let b = try? session.data(from: ensemble)
            let (first, second) = await (a, b)
            let parsedNow = first.flatMap { try? JSONSerialization.jsonObject(with: $0.0) as? [String: Any] }.flatMap(Self.parseNow)
            let parsedRain = second.flatMap { try? JSONSerialization.jsonObject(with: $0.0) as? [String: Any] }.map(Self.parseRain) ?? []
            await MainActor.run {
                self.loading = false
                if let parsedNow {
                    self.now = parsedNow
                    self.rain = parsedRain
                    self.problem = nil
                    self.fetched = Date()
                } else {
                    self.problem = "The weather service didn't answer"
                }
            }
        }
    }

    private static func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = s.count > 16 ? "yyyy-MM-dd'T'HH:mm:ss" : "yyyy-MM-dd'T'HH:mm"
        return f.date(from: s)
    }

    static func parseNow(_ json: [String: Any]) -> WeatherNow? {
        guard let c = json["current"] as? [String: Any], let daily = json["daily"] as? [String: Any],
              let t = c["temperature_2m"] as? Double else { return nil }
        func first(_ key: String) -> Double { (daily[key] as? [Double])?.first ?? 0 }
        return WeatherNow(temperature: t, feelsLike: c["apparent_temperature"] as? Double ?? t,
                          humidity: c["relative_humidity_2m"] as? Double ?? 0, wind: c["wind_speed_10m"] as? Double ?? 0,
                          code: c["weather_code"] as? Int ?? 0, isDay: (c["is_day"] as? Int ?? 1) == 1,
                          high: first("temperature_2m_max"), low: first("temperature_2m_min"),
                          sunrise: date((daily["sunrise"] as? [String])?.first), sunset: date((daily["sunset"] as? [String])?.first),
                          uv: first("uv_index_max"))
    }

    static func parseRain(_ json: [String: Any]) -> [RainHour] {
        guard let hourly = json["hourly"] as? [String: Any], let times = hourly["time"] as? [String] else { return [] }
        let series = models.compactMap { hourly["precipitation_\($0)"] as? [Any] }
        return times.enumerated().compactMap { i, time in
            guard let at = date(time) else { return nil }
            let values = series.compactMap { $0.indices.contains(i) ? $0[i] as? Double : nil }
            return RainHour(time: at, wet: values.filter { $0 >= 0.1 }.count, models: values.count, millimetres: values.max() ?? 0)
        }
    }

    /// For --snapshot only: a warm evening with a shower on the way.
    func preview() {
        let cal = Calendar.current
        now = WeatherNow(temperature: 28, feelsLike: 33, humidity: 84, wind: 6, code: 2, isDay: true, high: 31, low: 25,
                         sunrise: cal.date(bySettingHour: 5, minute: 38, second: 0, of: .now), sunset: cal.date(bySettingHour: 17, minute: 58, second: 0, of: .now), uv: 6)
        let start = cal.date(bySetting: .minute, value: 0, of: .now)!
        let wet = [0, 1, 3, 4, 5, 3, 1, 0, 0, 0, 0, 0], mm = [0, 0.2, 0.8, 2.1, 4.6, 1.2, 0.3, 0, 0, 0, 0, 0]
        rain = (0..<12).map { RainHour(time: start.addingTimeInterval(Double($0) * 3600), wet: wet[$0], models: 6, millimetres: mm[$0]) }
        place = "Jakarta"
    }

    // MARK: Reading it

    /// The hours from now on.
    var ahead: [RainHour] { rain.filter { $0.time.addingTimeInterval(3600) > .now } }

    /// Whether rain is likely now: at least half the models.
    var rainingNow: Bool { ahead.first.map { $0.models > 0 && $0.wet * 2 >= $0.models } ?? false }

    /// A sentence on the next hours' rain, as sure as the models are.
    var rainSummary: (headline: String, advice: String) {
        let hours = ahead
        guard let first = hours.first, first.models > 0 else { return ("", "") }
        if let wetIndex = hours.firstIndex(where: { $0.wet > 0 }) {
            let wet = hours[wetIndex]
            let until = hours[wetIndex...].firstIndex { $0.wet == 0 }.map { hours[$0].time }
            let when = wetIndex == 0 ? "now" : "from " + wet.time.formatted(date: .omitted, time: .shortened)
            let till = until.map { ", until about " + $0.formatted(date: .omitted, time: .shortened) } ?? ""
            let sure = wet.wet * 2 >= wet.models
            let headline = "\(wet.intensity.capitalized) rain \(sure ? "likely" : "possible") \(when) (\(wet.wet) of \(wet.models) forecasts)\(till)"
            let advice: String
            if until == nil && sure { advice = "No dry spell in the next hours: take the umbrella" }
            else if sure { advice = "Bring an umbrella" }
            else { advice = "Only \(wet.wet) of \(wet.models) forecasts have rain: fine to go, an umbrella just in case" }
            return (headline, advice)
        }
        return ("No rain expected for the next \(hours.count) hours", "")
    }

    /// What the sky is doing, in words and as an SF Symbol, from the WMO code.
    static func describe(_ code: Int, day: Bool = true) -> (text: String, symbol: String) {
        switch code {
        case 0: return ("Clear", day ? "sun.max" : "moon.stars")
        case 1: return ("Mostly clear", day ? "sun.max" : "moon")
        case 2: return ("Partly cloudy", day ? "cloud.sun" : "cloud.moon")
        case 3: return ("Overcast", "cloud")
        case 45, 48: return ("Fog", "cloud.fog")
        case 51, 53, 55, 56, 57: return ("Drizzle", "cloud.drizzle")
        case 61, 63, 66, 80, 81: return ("Rain", "cloud.rain")
        case 65, 67, 82: return ("Heavy rain", "cloud.heavyrain")
        case 71, 73, 75, 77, 85, 86: return ("Snow", "cloud.snow")
        case 95, 96, 99: return ("Thunderstorm", "cloud.bolt.rain")
        default: return ("—", "cloud")
        }
    }

    /// Glim's mood for the weather, if it is worth one.
    var mood: GlimMood? {
        guard let now else { return nil }
        if [95, 96, 99].contains(now.code) { return .storm }
        if rainingNow || (51...82).contains(now.code) { return .rainy }
        let hot = Settings.shared.fahrenheit ? 93.0 : 34.0, cold = Settings.shared.fahrenheit ? 50.0 : 10.0
        if now.feelsLike >= hot { return .hot }
        if now.feelsLike <= cold { return .cold }
        if now.isDay && now.uv >= 8 && now.code <= 1 { return .sunny }
        return nil
    }
}
