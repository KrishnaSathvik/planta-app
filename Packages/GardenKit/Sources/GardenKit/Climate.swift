import Foundation

/// Thirty years of weather at one place, from NOAA.
public struct Station: Codable, Hashable, Identifiable, Sendable {
    public struct Frost: Codable, Hashable, Sendable { public var early: MonthDay?, usual: MonthDay?, late: MonthDay?
        public init(early: MonthDay?, usual: MonthDay?, late: MonthDay?) { self.early = early; self.usual = usual; self.late = late } }
    public var id: String, name: String, state: String, lat: Double, lon: Double, elevationFt: Double?
    public var lastFrost: Frost?, firstFrost: Frost?
    public var high: [Double], low: [Double], rain: [Double]
    public init(id: String, name: String, state: String, lat: Double, lon: Double, elevationFt: Double?, lastFrost: Frost?, firstFrost: Frost?, high: [Double], low: [Double], rain: [Double]) { self.id = id; self.name = name; self.state = state; self.lat = lat; self.lon = lon; self.elevationFt = elevationFt; self.lastFrost = lastFrost; self.firstFrost = firstFrost; self.high = high; self.low = low; self.rain = rain }
    public func miles(to la: Double, _ lo: Double) -> Double {
        let r = Double.pi / 180, a = pow(sin((la - lat) * r / 2), 2) + cos(la * r) * cos(lat * r) * pow(sin((lo - lon) * r / 2), 2)
        return 7918 * asin(min(1, sqrt(a)))
    }
}

/// A published planting calendar, for places where counting from frost goes wrong.
public struct PlantingCalendar: Codable, Hashable, Identifiable, Sendable {
    public struct Where: Codable, Hashable, Sendable { public var states: [String], latMin: Double?, latMax: Double?, lonMin: Double?, lonMax: Double?, elevationMinFt: Double?, elevationMaxFt: Double?, counties: [String]?, note: String? }
    public struct Slot: Codable, Hashable, Sendable { public var way: Way, from: MonthDay, to: MonthDay }
    public var id: String, name: String, source: Source, otherSources: [Source]?, area: Where, crops: [String: [Slot]]
    enum CodingKeys: String, CodingKey { case id, name, source, otherSources, area = "where", crops }
    func covers(state: String, county: String?, lat: Double, lon: Double, elevation: Double?) -> Bool {
        guard area.states.contains(state) else { return false }
        // High ground has its own dates, and only counts when we know how high it is.
        if let a = area.elevationMinFt { guard let e = elevation, e >= a else { return false } }
        if let list = area.counties, !list.isEmpty, county == nil, area.latMin == nil, area.latMax == nil { return false }
        if let list = area.counties, !list.isEmpty, let c = county?.replacingOccurrences(of: " County", with: "") {
            guard list.contains(c) else { return false }
            if c == "Riverside" { return id == "ca-desert" ? lon > -116.7 : lon <= -116.7 }
            return true
        }
        if let a = area.latMin, lat < a { return false }; if let a = area.latMax, lat >= a { return false }
        if let a = area.lonMin, lon < a { return false }; if let a = area.lonMax, lon >= a { return false }
        if let a = area.elevationMaxFt, let e = elevation, e > a { return false }
        return true
    }
    /// Who published the dates for one plant here.
    public func sources(for plant: String) -> [Source] {
        guard let s = crops[plant], !s.isEmpty else { return [] }
        let a = (otherSources ?? []).filter { $0.crops?.contains(plant) ?? false }; return a.isEmpty ? [source] : a
    }
}

/// What the app knows about growing at one address.
public struct Climate: Codable, Hashable, Sendable {
    public var station: Station, miles: Double, calendarID: String?
    public init(station: Station, miles: Double, calendarID: String?) { self.station = station; self.miles = miles; self.calendarID = calendarID }
    public var calendar: PlantingCalendar? { calendarID.flatMap { id in Library.shared.calendars.first { $0.id == id } } }

    /// The nearest station that came with the app. Mountains change things quickly, so a closer one is looked up online when there is a connection.
    public static func at(lat: Double, lon: Double, state: String, county: String? = nil, elevation: Double? = nil, in lib: Library = .shared, extra: [Station] = []) -> Climate {
        let all = extra + lib.stations, same = all.filter { $0.state == state }
        func near(_ a: [Station]) -> Station? { a.min { $0.miles(to: lat, lon) < $1.miles(to: lat, lon) } }
        var s = near(all)!
        if let t = near(same), t.miles(to: lat, lon) < s.miles(to: lat, lon) * 1.5 + 15 { s = t }
        let c = lib.calendars.first { $0.covers(state: state, county: county, lat: lat, lon: lon, elevation: elevation ?? s.elevationFt) }
        return Climate(station: s, miles: s.miles(to: lat, lon), calendarID: c?.id)
    }
    private static func room(_ id: String) -> Climate { Climate(station: Station(id: id, name: "Inside", state: "", lat: 39.8, lon: -98.6, elevationFt: nil, lastFrost: nil, firstFrost: nil, high: Array(repeating: 72, count: 12), low: Array(repeating: 65, count: 12), rain: Array(repeating: 0, count: 12)), miles: 0, calendarID: nil) }
    /// On a windowsill or in a room there is no frost, no rain and no planting season.
    public static let indoors = room("inside")
    /// For someone who hasn't said where they garden, because their plants all live inside.
    public static let nowhere = room("nowhere")
    var inside: Bool { station.id == "inside" }
    /// True when the app has checked planting dates for this place.
    public var hasDates: Bool { calendar != nil || (lastFrost(2027) != nil && firstFrost(2027) != nil) }
    public func lastFrost(_ year: Int) -> Day? { station.lastFrost?.usual?.on(year) }
    public func firstFrost(_ year: Int) -> Day? { station.firstFrost?.usual.map { m in m.month <= 2 ? m.on(year + 1) : m.on(year) } }
    public func frostFree(_ year: Int) -> Int? { guard let a = lastFrost(year), let b = firstFrost(year) else { return nil }; return b - a }
    static func smooth(_ m: [Double], _ d: Day) -> Double {
        guard m.count == 12 else { return m.first ?? 0 }
        let p = d.parts, x = Double(p.month - 1) + (Double(p.day) - 15) / 30.4, i = Int(floor(x)), f = x - Double(i)
        return m[(i + 12) % 12] * (1 - f) + m[(i + 13) % 12] * f
    }
    public func usualHigh(_ d: Day) -> Double { Self.smooth(station.high, d) }
    public func usualLow(_ d: Day) -> Double { Self.smooth(station.low, d) }
    public func usualRainPerWeek(_ d: Day) -> Double { Self.smooth(station.rain, d) / 30.4 * 7 }
    /// First day of the year when the usual day (high and low together) averages this warm for good.
    func warms(to t: Double, _ year: Int) -> Day? { let d = stride(from: Day(year, 7, 1), to: Day(year, 1, 1), by: -1).first { (usualHigh($0) + usualLow($0)) / 2 < t }; return d.map { $0 + 1 } }
    func nights(above t: Double, _ year: Int) -> Day? { stride(from: Day(year, 1, 1), to: Day(year, 8, 1), by: 1).first { usualLow($0) >= t } }
    /// First day in the first half of the year when usual highs pass a limit.
    func heatStarts(_ limit: Double, _ year: Int) -> Day? { stride(from: Day(year, 1, 15), to: Day(year, 8, 1), by: 1).first { usualHigh($0) >= limit } }
    func heatEnds(_ limit: Double, _ year: Int) -> Day? { stride(from: Day(year, 12, 1), to: Day(year, 7, 1), by: -1).first { usualHigh($0) >= limit } }
    /// How likely a freeze still is after a day in spring (or has already come by a day in fall), from the three NOAA dates.
    public func frostOdds(_ d: Day) -> Double? {
        let y = d.year; guard let l = station.lastFrost, let f = station.firstFrost, let l5 = l.usual?.on(y), let f5 = f.usual.map({ $0.month <= 2 ? $0.on(y + 1) : $0.on(y) }) else { return nil }
        func curve(_ x: Double, _ a: Double, _ m: Double, _ b: Double) -> Double { let z = x < m ? (x - m) / max(4, m - a) : (x - m) / max(4, b - m); return 1 / (1 + exp(2.197 * z)) } // 90% at a, 50% at m, 10% at b
        let spring = curve(Double(d.number), Double((l.early?.on(y) ?? l5 - 14).number), Double(l5.number), Double((l.late?.on(y) ?? l5 + 14).number))
        let fall = 1 - curve(Double(d.number), Double((f.early?.on(y) ?? f5 - 14).number), Double(f5.number), Double((f.late?.on(y) ?? f5 + 14).number))
        return d < l5 + (f5 - l5) / 2 ? spring : fall
    }
}

/// Day length from the sun's height, good to a few minutes.
public enum Sun {
    public static func daylight(_ d: Day, lat: Double) -> Double {
        let decl = 23.44 * sin(2 * .pi / 365 * Double(d.dayOfYear - 81)) * .pi / 180, la = lat * .pi / 180
        let c = (sin(-0.833 * .pi / 180) - sin(la) * sin(decl)) / (cos(la) * cos(decl))
        return c <= -1 ? 24 : c >= 1 ? 0 : 2 * acos(c) * 180 / .pi / 15
    }
    /// How high the sun stands at noon, in degrees.
    public static func noonHeight(_ d: Day, lat: Double) -> Double { 90 - abs(lat - 23.44 * sin(2 * .pi / 365 * Double(d.dayOfYear - 81))) }
}
