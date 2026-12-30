import Foundation

/// One day of weather, seen or forecast.
public struct WeatherDay: Codable, Hashable, Sendable {
    public var day: Day, high: Double?, low: Double?, rain: Double, chance: Double, wind: Double?, humidity: Double?, seen: Bool
    public init(day: Day, high: Double?, low: Double?, rain: Double, chance: Double, wind: Double? = nil, humidity: Double? = nil, seen: Bool) { self.day = day; self.high = high; self.low = low; self.rain = rain; self.chance = chance; self.wind = wind; self.humidity = humidity; self.seen = seen }
}
public struct WeatherAlert: Codable, Hashable, Sendable { public var event: String, headline: String, ends: Date?
    public init(event: String, headline: String, ends: Date?) { self.event = event; self.headline = headline; self.ends = ends } }
public struct Weather: Codable, Hashable, Sendable {
    public var days: [WeatherDay], temperature: Double?, alerts: [WeatherAlert], updated: Date
    public var rainStarts: Int? // hour today when rain is likely to begin
    public init(days: [WeatherDay], temperature: Double? = nil, alerts: [WeatherAlert] = [], updated: Date, rainStarts: Int? = nil) { self.days = days; self.temperature = temperature; self.alerts = alerts; self.updated = updated; self.rainStarts = rainStarts }
    public subscript(d: Day) -> WeatherDay? { days.first { $0.day == d } }
}

public struct WaterDay: Hashable, Sendable, Identifiable { public var day: Day, rain: Double, watered: Double, ahead: Bool; public var id: Day { day } }

public enum WaterCall: Hashable, Sendable {
    case water(inches: Double, gallons: Double)
    /// Enough for now. The day to look again.
    case skip(until: Day)
    case rainComing(Day, inches: Double)
    /// Pots: feel the soil.
    case feel(inches: Double)
    /// We can't see the weather, so we don't guess.
    case unknown
}
public struct WaterCheck: Hashable, Sendable {
    public var spaceID: UUID, need: Double, had: Double, coming: Double, days: [WaterDay], call: WaterCall, last: Day?
}

public enum Water {
    /// Inches a week the plants in a space want, more when it's hot. Nil when nothing there has a sourced number.
    public static func need(_ ps: [Plant], high: Double) -> Double? {
        let w = ps.compactMap { p -> Double? in guard let a = p.water?.inchesLow else { return nil }; let b = p.water?.inchesHigh ?? a; return a + (b - a) * min(1, max(0, (high - 75) / 20)) }
        return w.isEmpty ? nil : w.reduce(0, +) / Double(w.count)
    }
    public static func gallons(_ inches: Double, _ squareFeet: Double) -> Double { inches * squareFeet * 0.6234 }

    public static func check(_ s: Space, _ g: Garden, _ w: Weather?, on d: Day) -> WaterCheck? {
        let live = g.inSpace(s.id).filter { $0.active && !$0.inTray && $0.outside <= d && !$0.isOver(on: d, g) }, plants = live.compactMap(\.plant)
        guard !plants.isEmpty, !s.indoors, let c = g.climate else { return nil }
        let last = g.lastWatered(s.id), highs = (0..<3).compactMap { w?[d + $0]?.high }, high = highs.isEmpty ? c.usualHigh(d) : highs.reduce(0, +) / Double(highs.count)
        let need = need(plants, high: high) ?? 1
        func rain(_ x: Day) -> Double { s.covered ? 0 : (w?[x]).map { $0.seen ? $0.rain : $0.chance >= 0.5 ? $0.rain : 0 } ?? 0 }
        func poured(_ x: Day) -> Double { g.entries.filter { $0.kind == .watered && $0.spaceID == s.id && $0.day == x }.reduce(0) { $0 + ($1.amount ?? 0.5) } }
        let days = (-6...5).map { i in WaterDay(day: d + i, rain: rain(d + i), watered: poured(d + i), ahead: i > 0 || (i == 0 && !(w?[d]?.seen ?? true))) }
        let had = days.filter { $0.day < d || !$0.ahead }.reduce(0) { $0 + $1.rain + $1.watered } + (days.first { $0.day == d && $0.ahead }?.watered ?? 0)
        let soon = days.filter { $0.ahead && $0.day <= d + 2 }, coming = soon.reduce(0) { $0 + $1.rain }
        func give(_ call: WaterCall) -> WaterCheck { WaterCheck(spaceID: s.id, need: need, had: had, coming: coming, days: days, call: call, last: last) }
        if s.kind == .pots {
            // Pots dry out in a day or two in heat, whatever fell last week.
            let gap = high >= 85 ? 1 : high >= 70 ? 2 : high >= 50 ? 4 : 14, wet = days.filter { $0.day <= d && !$0.ahead && $0.rain >= 0.25 }.map(\.day).max(), recent = [last, wet].compactMap { $0 }.max()
            if let recent, d - recent < gap { return give(.skip(until: recent + gap)) }
            return give(.feel(inches: 1))
        }
        guard w != nil || last != nil else { return give(.unknown) }
        if had >= need * 0.85 { return give(.skip(until: dry(days, need, d))) }
        if let r = soon.first(where: { $0.rain >= 0.1 }), had + coming >= need * 0.7 { return give(.rainComing(r.day, inches: coming)) }
        let short = min(1, max(0.5, need - had)); return give(.water(inches: short, gallons: gallons(short, s.squareFeet)))
    }
    static func dry(_ days: [WaterDay], _ need: Double, _ d: Day) -> Day {
        for i in 1...5 { let x = d + i, sum = days.filter { $0.day > x - 7 && $0.day <= x }.reduce(0) { $0 + $1.rain + $1.watered }; if sum < need * 0.85 { return x } }
        return d + 6
    }
    /// Days between waterings for a houseplant, from its source. Nil when the source only says "when dry".
    public static func gapInside(_ p: Plant, on d: Day) -> [Int]? { (4...9).contains(d.month) ? p.indoorWater?.summerDays : p.indoorWater?.winterDays ?? p.indoorWater?.summerDays }
}
