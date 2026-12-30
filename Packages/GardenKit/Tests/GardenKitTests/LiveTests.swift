import Testing
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import GardenKit

/// Asks the real services, so a change on their side shows up. Runs only when LIVE is set.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["LIVE"] != nil)) struct Live {
    func get(_ u: URL) async throws -> Data {
        var r = URLRequest(url: u); r.setValue("GardenCompanion/1.0", forHTTPHeaderField: "User-Agent"); r.timeoutInterval = 30
        let (d, s) = try await URLSession.shared.data(for: r); let code = (s as? HTTPURLResponse)?.statusCode ?? 0; print(code, d.count, u.host ?? "", u.path); #expect(code == 200); return d
    }
    @Test(arguments: [("Jefferson City", 38.577, -92.174, "MO"), ("Phoenix", 33.448, -112.074, "AZ"), ("Duluth", 46.787, -92.1, "MN"), ("Miami", 25.774, -80.19, "FL")]) func services(_ c: (String, Double, Double, String)) async throws {
        let p = try #require(WeatherSources.point(try await get(WeatherSources.pointURL(c.1, c.2)))); print(c.0, p)
        let f = try #require(WeatherSources.forecast(try await get(p.grid), zone: TimeZone(identifier: p.zone ?? "America/Chicago")!, now: .now)); #expect(f.days.count >= 6); for d in f.days.prefix(4) { print(d) }
        _ = WeatherSources.alerts(try await get(WeatherSources.alertsURL(c.1, c.2)))
        let t = Day(Date.now), past = WeatherSources.past(try await get(WeatherSources.pastURL(c.1, c.2, from: t - 14, to: t - 1))); print("past days", past.count, past.suffix(3)); #expect(past.count >= 7)
        let sd = try await get(WeatherSources.stationsURL(c.1, c.2)), ids = WeatherSources.stationIDs(sd, lat: c.1, lon: c.2); print("stations", ids.prefix(8)); if ids.isEmpty { print(String(decoding: sd.prefix(1500), as: UTF8.self)) }
        if !ids.isEmpty { let st = WeatherSources.stations(try await get(WeatherSources.frostURL(Array(ids.prefix(8)))), state: c.3, lat: c.1, lon: c.2); print(st.map { "\($0.name) \($0.lastFrost?.usual.map { "\($0.month)/\($0.day)" } ?? "-")" }); if let s = st.first { let m = WeatherSources.months(try await get(WeatherSources.monthURL(s.id))); print(m?.high ?? []) } }
    }
}
