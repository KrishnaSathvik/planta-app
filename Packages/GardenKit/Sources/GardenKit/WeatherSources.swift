import Foundation

/// Reading the US government's weather and climate services. No keys, no accounts. The app fetches, this only reads.
public enum WeatherSources {
    // National Weather Service, api.weather.gov
    public static func pointURL(_ lat: Double, _ lon: Double) -> URL { URL(string: "https://api.weather.gov/points/\(r(lat)),\(r(lon))")! }
    public static func alertsURL(_ lat: Double, _ lon: Double) -> URL { URL(string: "https://api.weather.gov/alerts/active?point=\(r(lat)),\(r(lon))")! }
    static func r(_ x: Double) -> String { let v = (x * 1000).rounded() / 1000; return "\(v)" }
    public struct Point: Sendable { public var grid: URL, zone: String?, city: String?, state: String? }
    static func obj(_ d: Data) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] }
    static func dbl(_ x: Any?) -> Double? { if let n = x as? NSNumber { return n.doubleValue }; if let s = x as? String { return Double(s.trimmingCharacters(in: .whitespaces)) }; return nil }
    public static func point(_ d: Data) -> Point? {
        guard let p = obj(d)?["properties"] as? [String: Any], let g = p["forecastGridData"] as? String, let u = URL(string: g) else { return nil }
        let l = (p["relativeLocation"] as? [String: Any])?["properties"] as? [String: Any]; return Point(grid: u, zone: p["timeZone"] as? String, city: l?["city"] as? String, state: l?["state"] as? String)
    }
    /// How high the ground is, in feet, from the same forecast.
    public static func elevation(_ d: Data) -> Double? { ((obj(d)?["properties"] as? [String: Any])?["elevation"] as? [String: Any]).flatMap { dbl($0["value"]) }.map { $0 * 3.28084 } }
    /// "2027-07-28T13:00:00+00:00/P1DT6H" gives a start and a length.
    static func span(_ s: String) -> (Date, TimeInterval)? {
        let p = s.split(separator: "/"); guard p.count == 2, let a = ISO8601DateFormatter().date(from: String(p[0])) else { return nil }
        var n = "", t = 0.0, time = false
        for ch in p[1].dropFirst() { if ch.isNumber { n.append(ch) } else { let v = Double(n) ?? 0; switch ch { case "T": time = true; case "D": t += v * 86400; case "H": t += v * 3600; case "M": t += time ? v * 60 : v * 2_592_000; case "S": t += v; default: break }; n = "" } }
        return (a, max(3600, t))
    }
    /// Turns the forecast grid into days in the garden's own time zone.
    public static func forecast(_ d: Data, zone: TimeZone, now: Date) -> (days: [WeatherDay], temperature: Double?, rainStarts: Int?)? {
        guard let p = obj(d)?["properties"] as? [String: Any] else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zone; let today = Day(now, cal)
        func values(_ k: String) -> [(Date, TimeInterval, Double)] { (((p[k] as? [String: Any])?["values"] as? [[String: Any]]) ?? []).compactMap { v in guard let s = v["validTime"] as? String, let t = span(s), let x = dbl(v["value"]) else { return nil }; return (t.0, t.1, x) } }
        let f = { (c: Double) in c * 9 / 5 + 32 }
        var hi: [Day: Double] = [:], lo: [Day: Double] = [:], rain: [Day: Double] = [:], chance: [Day: Double] = [:], wind: [Day: Double] = [:], damp: [Day: [Double]] = [:]
        for (a, len, x) in values("maxTemperature") { let k = Day(a + len / 2, cal); hi[k] = max(hi[k] ?? -99, f(x)) }
        // A night's low belongs to the evening it starts on, so "frost tonight" means tonight.
        for (a, _, x) in values("minTemperature") { let k = Day(a, cal); lo[k] = min(lo[k] ?? 199, f(x)) }
        func hours(_ a: Date, _ len: TimeInterval, _ go: (Day, Double) -> Void) { let n = max(1, Int(len / 3600)); for i in 0..<n { go(Day(a + Double(i) * 3600 + 1800, cal), 1 / Double(n)) } }
        for (a, len, x) in values("quantitativePrecipitation") { hours(a, len) { k, part in rain[k, default: 0] += x * part / 25.4 } }
        for (a, len, x) in values("probabilityOfPrecipitation") { hours(a, len) { k, _ in chance[k] = max(chance[k] ?? 0, x / 100) } }
        for (a, len, x) in values("windGust") { hours(a, len) { k, _ in wind[k] = max(wind[k] ?? 0, x * 0.6214) } }
        for (a, len, x) in values("relativeHumidity") { hours(a, len) { k, _ in damp[k, default: []].append(x) } }
        let keys = Set(hi.keys).union(lo.keys).filter { $0 >= today }.sorted().prefix(8)
        guard !keys.isEmpty else { return nil }
        let days = keys.map { k in WeatherDay(day: k, high: hi[k], low: lo[k], rain: rain[k] ?? 0, chance: chance[k] ?? 0, wind: wind[k], humidity: damp[k].map { $0.reduce(0, +) / Double($0.count) }, seen: false) }
        let temp = values("temperature").first { $0.0 <= now && $0.0 + $0.1 > now }.map { f($0.2) }
        let start = values("probabilityOfPrecipitation").first { $0.0 + $0.1 > now && $0.2 >= 50 && Day($0.0, cal) == today }.map { cal.component(.hour, from: max(now, $0.0)) }
        return (days, temp, start)
    }
    public static func alerts(_ d: Data) -> [WeatherAlert] {
        ((obj(d)?["features"] as? [[String: Any]]) ?? []).compactMap { f in guard let p = f["properties"] as? [String: Any], let e = p["event"] as? String else { return nil }; let end = (p["ends"] as? String ?? p["expires"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) }; return WeatherAlert(event: e, headline: p["headline"] as? String ?? e, ends: end) }
    }

    // Past days: the Regional Climate Centers' daily grid (ACIS), interpolated from NOAA stations.
    public static func pastURL(_ lat: Double, _ lon: Double, from a: Day, to b: Day) -> URL {
        let j = #"{"loc":"\#(r(lon)),\#(r(lat))","grid":"1","sdate":"\#(a)","edate":"\#(b)","elems":[{"name":"pcpn"},{"name":"maxt"},{"name":"mint"}]}"#
        var c = URLComponents(string: "https://data.rcc-acis.org/GridData")!; c.queryItems = [URLQueryItem(name: "params", value: j)]; return c.url!
    }
    public static func past(_ d: Data) -> [WeatherDay] {
        ((obj(d)?["data"] as? [[Any]]) ?? []).compactMap { row in guard row.count >= 4, let s = row[0] as? String, let k = Day(s) else { return nil }
            func v(_ i: Int) -> Double? { if let t = row[i] as? String, t == "T" { return 0 }; return dbl(row[i]).flatMap { $0 <= -90 ? nil : $0 } }
            guard let rain = v(1) else { return nil }
            return WeatherDay(day: k, high: v(2), low: v(3), rain: rain, chance: rain > 0 ? 1 : 0, seen: true) }
    }

    // Thirty year averages: NOAA's climate normals.
    public static func stationsURL(_ lat: Double, _ lon: Double, reach: Double = 0.25) -> URL { URL(string: "https://www.ncei.noaa.gov/access/services/search/v1/data?dataset=normals-annualseasonal-1991-2020&dataTypes=ANN-TMIN-PRBLST-T32FP50&bbox=\(r(lat + reach)),\(r(lon - reach)),\(r(lat - reach)),\(r(lon + reach))&limit=25")! }
    public static func stationIDs(_ d: Data, lat: Double, lon: Double) -> [String] {
        let rows = (obj(d)?["results"] as? [[String: Any]]) ?? []
        let all = rows.compactMap { x -> (String, Double)? in
            let s = (x["stations"] as? [[String: Any]])?.first; guard let id = (s?["id"] as? String) ?? (x["name"] as? String).map({ String($0.split(separator: ".")[0]) }) else { return nil }
            let pt = ((x["boundingPoints"] as? [[String: Any]])?.first?["point"] as? [Any])?.compactMap(dbl) ?? (x["centroid"] as? [String: Any]).flatMap { $0["point"] as? [Any] }?.compactMap(dbl) ?? []
            let far = pt.count == 2 ? hypot(pt[1] - lat, (pt[0] - lon) * cos(lat * .pi / 180)) : 9; return (id, far) }
        return all.filter { $0.0.hasPrefix("US") }.sorted { $0.1 < $1.1 }.map(\.0)
    }
    public static func frostURL(_ ids: [String]) -> URL { URL(string: "https://www.ncei.noaa.gov/access/services/data/v1?dataset=normals-annualseasonal-1991-2020&dataTypes=" + ["LST", "FST"].flatMap { k in ["10", "50", "90"].map { "ANN-TMIN-PRB\(k)-T32FP\($0)" } }.joined(separator: ",") + "&stations=\(ids.joined(separator: ","))&format=json&includeStationName=true&includeStationLocation=1")! }
    public static func monthURL(_ id: String) -> URL { URL(string: "https://www.ncei.noaa.gov/access/services/data/v1?dataset=normals-monthly-1991-2020&dataTypes=MLY-TMAX-NORMAL,MLY-TMIN-NORMAL,MLY-PRCP-NORMAL&stations=\(id)&format=json")! }
    static func md(_ x: Any?) -> MonthDay? { guard let s = (x as? String)?.trimmingCharacters(in: .whitespaces) else { return nil }; let p = s.split(whereSeparator: { $0 == "/" || $0 == "-" }).compactMap { Int($0) }; return p.count == 2 && (1...12).contains(p[0]) && (1...31).contains(p[1]) ? MonthDay(p[0], p[1]) : nil }
    /// Stations with frost dates, nearest first. Months are filled in separately.
    public static func stations(_ d: Data, state: String, lat: Double, lon: Double) -> [Station] {
        let rows = ((try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]]) ?? []
        return rows.compactMap { x -> Station? in
            guard let id = x["STATION"] as? String, let la = dbl(x["LATITUDE"]), let lo = dbl(x["LONGITUDE"]), let l = md(x["ANN-TMIN-PRBLST-T32FP50"]), let f = md(x["ANN-TMIN-PRBFST-T32FP50"]) else { return nil }
            let raw = ((x["NAME"] as? String) ?? "").split(separator: ",").first.map(String.init) ?? "Nearby station", name = raw.split(separator: " ").filter { !["AP", "INTL", "MUNI", "RGNL", "MEM", "1", "2", "N", "S", "E", "W", "NW", "NE", "SW", "SE", "FLD"].contains($0) && Int($0) == nil }.map { $0.prefix(1) + $0.dropFirst().lowercased() }.joined(separator: " ")
            // In NOAA's table a spring P90 date is the one that leaves a 90% chance of frost after it, so it comes first.
            func pair(_ k: String) -> [MonthDay?] { ["10", "50", "90"].map { md(x["ANN-TMIN-PRB\(k)-T32FP\($0)"]) } }
            func sorted(_ a: [MonthDay?]) -> (MonthDay?, MonthDay?) { let o = [a[0], a[2]].compactMap { $0 }.sorted { ($0.month, $0.day) < ($1.month, $1.day) }; return o.count == 2 ? (o[0], o[1]) : (nil, nil) }
            let a = sorted(pair("LST")), b = sorted(pair("FST"))
            return Station(id: id, name: name, state: state, lat: la, lon: lo, elevationFt: dbl(x["ELEVATION"]).map { $0 * 3.2808 }, lastFrost: .init(early: a.0, usual: l, late: a.1), firstFrost: .init(early: b.0, usual: f, late: b.1), high: [], low: [], rain: [])
        }.sorted { $0.miles(to: lat, lon) < $1.miles(to: lat, lon) }
    }
    public static func months(_ d: Data) -> (high: [Double], low: [Double], rain: [Double])? {
        let rows = (((try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]]) ?? []).sorted { ($0["DATE"] as? String ?? "") < ($1["DATE"] as? String ?? "") }; guard rows.count == 12 else { return nil }
        let h = rows.compactMap { dbl($0["MLY-TMAX-NORMAL"]) }, l = rows.compactMap { dbl($0["MLY-TMIN-NORMAL"]) }, p = rows.map { dbl($0["MLY-PRCP-NORMAL"]) ?? 0 }
        return h.count == 12 && l.count == 12 && zip(h, l).allSatisfy({ $0 > $1 && $0 > -60 }) ? (h, l, p) : nil
    }
}
