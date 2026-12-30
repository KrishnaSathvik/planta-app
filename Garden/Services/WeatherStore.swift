import Foundation
import GardenKit

/// Fetches from the US government's free services and keeps the last answer for when there's no connection.
enum WeatherStore {
    enum Trouble: Error { case bad(Int), unreadable }
    static func get(_ u: URL, tries: Int = 2) async throws -> Data {
        var r = URLRequest(url: u, timeoutInterval: 20); r.setValue("GardenCompanion-iOS/1.0", forHTTPHeaderField: "User-Agent")
        for i in 1...tries { do { let (d, s) = try await URLSession.shared.data(for: r), code = (s as? HTTPURLResponse)?.statusCode ?? 0; if code == 200 { return d }; if i == tries { throw Trouble.bad(code) } } catch { if i == tries { throw error } }; try await Task.sleep(for: .seconds(1.5)) }
        throw Trouble.unreadable
    }
    struct Saved: Codable { var lat: Double, lon: Double, weather: Weather }
    static var file: URL { Store.folder.appending(path: "weather.json") }
    static func saved(for p: Place) -> Weather? {
        guard let d = try? Data(contentsOf: file), let s = try? JSONDecoder().decode(Saved.self, from: d), abs(s.lat - p.lat) < 0.01, abs(s.lon - p.lon) < 0.01, Date.now.timeIntervalSince(s.weather.updated) < 3 * 86400 else { return nil }; return s.weather
    }
    static func load(_ p: Place, now: Date) async throws -> Weather {
        guard let pt = WeatherSources.point(try await get(WeatherSources.pointURL(p.lat, p.lon))) else { throw Trouble.unreadable }
        let zone = pt.zone.flatMap(TimeZone.init(identifier:)) ?? .current; var cal = Calendar(identifier: .gregorian); cal.timeZone = zone; let today = Day(now, cal)
        async let past = try? get(WeatherSources.pastURL(p.lat, p.lon, from: today - 14, to: today - 1)); async let alerts = try? get(WeatherSources.alertsURL(p.lat, p.lon))
        guard let f = WeatherSources.forecast(try await get(pt.grid), zone: zone, now: now) else { throw Trouble.unreadable }
        let before = await past.map(WeatherSources.past) ?? []
        let w = Weather(days: (before + f.days).sorted { $0.day < $1.day }, temperature: f.temperature, alerts: await alerts.map(WeatherSources.alerts) ?? [], updated: now, rainStarts: f.rainStarts)
        try? JSONEncoder().encode(Saved(lat: p.lat, lon: p.lon, weather: w)).write(to: file, options: .atomic); return w
    }
    /// Frost dates from the nearest NOAA station, when it's closer than the ones that came with the app.
    static func closer(_ p: Place) async -> Climate? {
        guard let d = try? await get(WeatherSources.stationsURL(p.lat, p.lon)) else { return nil }
        let ids = WeatherSources.stationIDs(d, lat: p.lat, lon: p.lon); guard !ids.isEmpty, let e = try? await get(WeatherSources.frostURL(Array(ids.prefix(8)))) else { return nil }
        for var s in WeatherSources.stations(e, state: p.state, lat: p.lat, lon: p.lon).prefix(4) where s.miles(to: p.lat, p.lon) < p.climate.miles - 3 {
            // A frost date in the dead of winter means it hardly freezes. Those places use the published calendars.
            guard let l = s.lastFrost?.usual, (2...7).contains(l.month), let m = try? await get(WeatherSources.monthURL(s.id)), let v = WeatherSources.months(m) else { continue }
            s.high = v.high; s.low = v.low; s.rain = v.rain; return Climate(station: s, miles: s.miles(to: p.lat, p.lon), calendarID: p.climate.calendarID)
        }
        return nil
    }
}
