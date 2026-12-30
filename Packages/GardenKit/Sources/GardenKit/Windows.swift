import Foundation

public enum Season: String, Codable, Sendable { case spring, summer, fall, winter }

/// One stretch of days when something can be sown or planted.
public struct PlantingWindow: Hashable, Sendable {
    public enum Basis: Hashable, Sendable { case published(String), frost(String) }
    public var way: Way, from: Day, to: Day
    /// Past the best dates but still enough time before frost or heat.
    public var stretch: Day?
    public var season: Season, basis: Basis
    public func holds(_ d: Day) -> Bool { d >= from && d <= to }
    /// Some crops in warm places can go in on any day of the year.
    public var allYear: Bool { let a = from.parts, b = to.parts; return a.month == 1 && a.day == 1 && b.month == 12 && b.day == 31 && a.year == b.year }
}

public enum Timing: Hashable, Sendable {
    /// Good to go now. Days left in the window.
    case now(PlantingWindow, left: Int)
    /// A bit late but it still works.
    case late(PlantingWindow, until: Day)
    case soon(PlantingWindow, inDays: Int)
    case later(PlantingWindow, inDays: Int)
    /// Indoor plants and the like.
    case anytime
    /// No checked dates for this place.
    case unknown
    public var window: PlantingWindow? { switch self { case .now(let w, _), .late(let w, _), .soon(let w, _), .later(let w, _): w; default: nil } }
    public var isNow: Bool { switch self { case .now, .late, .anytime: true; default: false } }
}

public struct Harvest: Hashable, Sendable { public var from: Day, to: Day
    /// Cut short by the first frost.
    public var endsAtFrost: Bool
    public init(from: Day, to: Day, endsAtFrost: Bool) { self.from = from; self.to = to; self.endsAtFrost = endsAtFrost } }

public extension Plant {
    /// Weeks a seedling usually spends inside.
    var weeksInside: Int { frost?.indoorsWeeks.map { ($0[0] + $0[1] + 1) / 2 } ?? 0 }

    /// Days from the first step (sowing or planting) to the first picking.
    func daysToPick(_ way: Way, variety: Int? = nil) -> (low: Int, high: Int)? {
        guard let days else { return nil }
        let lo = variety ?? days[0], hi = variety.map { $0 + max(5, (days[1] - days[0]) / 3) } ?? days[1], head = weeksInside * 7
        switch (way, daysFrom ?? "seed") {
        case (.plant, "plant"): return (lo, hi)
        case (.seedOutdoors, "plant"): return (lo + head, hi + head)
        case (.seedIndoors, "plant"): return (lo + head, hi + head)
        case (.plant, _): return (max(14, lo - head), max(21, hi - head))
        case (.seedIndoors, _): return (lo + 7, hi + 7) // a week lost to moving
        default: return (lo, hi)
        }
    }
    /// The day a plant started now is expected to give its first food, and when that ends.
    func harvest(start: Day, way: Way, variety: Int? = nil, climate c: Climate) -> Harvest? {
        guard let d = daysToPick(way, variety: variety) else { return nil }
        // Halfway between the quickest and the slowest, so nobody is told to look too early.
        let a = start + (d.low + d.high) / 2; var b = a + max(7, Int((pickWeeks ?? (keepsGiving ? 26 : 4)) * 7)), cut = false
        if !indoor, !perennial, let f = nextFirstFrost(after: start, c), let t = frost?.type {
            let grace = switch t { case .hardy: 45; case .halfHardy: 14; default: 0 }
            if b > f + grace { b = max(a, f + grace); cut = true }
        }
        return Harvest(from: a, to: b, endsAtFrost: cut)
    }
    func nextFirstFrost(after d: Day, _ c: Climate) -> Day? { [d.year - 1, d.year, d.year + 1].compactMap { c.firstFrost($0) }.first { $0 > d } }

    /// All windows that touch a year.
    func windows(_ c: Climate, year y: Int) -> [PlantingWindow] {
        if indoor { return [] }
        if let cal = c.calendar, let slots = cal.crops[id], !slots.isEmpty {
            return slots.flatMap { s -> [PlantingWindow] in
                let wraps = s.to.month < s.from.month || (s.to.month == s.from.month && s.to.day < s.from.day)
                return (wraps ? [y - 1, y] : [y]).map { k in
                    let a = s.from.on(k), b = wraps ? s.to.on(k + 1) : s.to.on(k)
                    return PlantingWindow(way: s.way, from: a, to: b, stretch: nil, season: Self.season(a, b), basis: .published(cal.sources(for: id).first?.title ?? cal.source.title))
                }
            }.flatMap { w -> [PlantingWindow] in
                // The calendars say when small plants go out. Seeds for them start inside that many weeks earlier.
                guard w.way == .plant, ways.contains(.seedIndoors), let i = frost?.indoorsWeeks, i.count > 1 else { return [w] }
                var s = w; s.way = .seedIndoors; s.from = w.from - i[1] * 7; s.to = max(s.from + 7, w.to - i[0] * 7); return [s, w]
            }.filter { $0.to >= Day(y, 1, 1) && $0.from <= Day(y, 12, 31) }.sorted { $0.from < $1.from }
        }
        guard let last = c.lastFrost(y), let first = c.firstFrost(y), let f = frost else { return [] }
        var out: [PlantingWindow] = []
        let basis = PlantingWindow.Basis.frost(c.station.name), cool = coolSeason
        // The usual last frost still leaves a freeze after it every other year. Plants that frost kills wait for the date nine years in ten are clear of.
        let safe = max(last, c.station.lastFrost?.late?.on(y) ?? last + 14)
        let thaw = c.warms(to: 40, y) // soil below about 40 degrees is too cold for anything
        func shift(_ day: Day, _ first: Int) -> Int {
            let a = day + first
            switch f.type { case .tender: return max(0, safe + 3 - a); case .veryTender: return max(0, safe + 10 - a); default: return perennial ? 0 : max(0, (thaw ?? a) - a) }
        }
        // Cool crops need to finish before summer heat. Warm crops need to finish before frost.
        func close(_ way: Way, _ to: Day) -> (Day, Day?) {
            let need = daysToPick(way)
            if cool, let h = heatF, let hot = c.heatStarts(h, y), let need {
                let latest = hot - need.low
                return latest < to ? (max(latest, to - 21), nil) : (to, latest > to + 6 ? min(latest, to + 28) : nil)
            }
            if !cool, zones == nil, let need { let latest = first - need.high - 14; return latest < to ? (latest, nil) : (to, latest > to + 6 ? latest : nil) }
            return (to, nil)
        }
        func add(_ way: Way, _ a: Day, _ b: Day, season: Season = .spring) { let (to, more) = close(way, b); if to >= a { out.append(.init(way: way, from: a, to: to, stretch: more, season: season, basis: basis)) } }
        for w in ways {
            switch w {
            case .plant: if let o = f.out { let k = shift(last, o[0]); add(.plant, last + o[0] + k, last + o[1] + k) } else if let z = zones, z[0] >= 9, pot?.ok == true, let a = c.nights(above: 50, y) { out.append(.init(way: .plant, from: a, to: first - 75, stretch: nil, season: .spring, basis: basis)) }
            case .seedOutdoors: if let s = f.sow { let k = shift(last, s[0]); add(.seedOutdoors, last + s[0] + k, last + s[1] + k) }
            case .seedIndoors: if let o = f.out, let i = f.indoorsWeeks { let k = shift(last, o[0]); add(.seedIndoors, last + o[0] + k - i[1] * 7, last + o[1] + k - i[0] * 7) }
            }
        }
        if let a = autumnPlanted { let p = a.daysBeforeFirstFrost.map { first - $0 }; out.append(.init(way: .plant, from: p.min()!, to: p.max()!, stretch: nil, season: .fall, basis: basis)) }
        if fall?.ok == true, let days {
            let way: Way = f.sow != nil ? .seedOutdoors : .plant, hard = first - (fall?.lastDaysBeforeFrost ?? days[1] + 14)
            let to = min(hard, max(first - days[1] - 7, hard - 14)), from = to - 27
            // Don't call it fall planting where it would run into the spring window.
            if from > last + 45 { out.append(.init(way: way, from: from, to: to, stretch: hard > to + 3 ? hard : nil, season: .fall, basis: basis)) }
        }
        return out.sorted { ($0.from, $0.way.rawValue) < ($1.from, $1.way.rawValue) }
    }
    static func season(_ a: Day, _ b: Day) -> Season { switch (a + (b - a) / 2).month { case 2...5: .spring; case 6...7: .summer; case 8...11: .fall; default: .winter } }

    /// Is now a good time? Looks across this year and next. `ways` limits it to what someone wants to do.
    func timing(_ c: Climate, on d: Day, ways only: [Way]? = nil) -> Timing {
        if indoor || c.inside { return .anytime }
        let all = (windows(c, year: d.year) + windows(c, year: d.year + 1)).filter { only?.contains($0.way) ?? true }
        guard !all.isEmpty else { return .unknown }
        let order = Dictionary(uniqueKeysWithValues: ways.enumerated().map { ($1, $0) })
        let open = all.filter { $0.holds(d) }.sorted { (order[$0.way] ?? 9, $0.to) < (order[$1.way] ?? 9, $1.to) }
        if let w = open.first { return .now(w, left: w.allYear ? 365 : w.to - d) }
        if let w = all.filter({ $0.way != .seedIndoors && $0.to < d && ($0.stretch ?? $0.to) >= d }).max(by: { $0.stretch! < $1.stretch! }), let s = w.stretch { return .late(w, until: s) }
        guard let next = all.filter({ $0.from > d }).min(by: { ($0.from, order[$0.way] ?? 9) < ($1.from, order[$1.way] ?? 9) }) else { return .unknown }
        let n = next.from - d; return n <= 30 ? .soon(next, inDays: n) : .later(next, inDays: n)
    }
    /// How good each week of a year is for getting this into the ground: 0 no, 1 possible, 2 best.
    func weeks(_ c: Climate, year: Int) -> [Int] {
        let w = windows(c, year: year).filter { $0.way != .seedIndoors }
        return (0..<52).map { i in let d = Day(year, 1, 1) + i * 7 + 3; return w.contains { $0.holds(d) } ? 2 : w.contains { d > $0.to && d <= ($0.stretch ?? $0.to) } ? 1 : 0 }
    }
}

/// A suggestion for right now.
public struct Pick: Identifiable, Hashable, Sendable {
    public var plant: Plant, timing: Timing, harvest: Harvest?, spaces: [UUID], score: Double
    public var id: String { plant.id }
}

public enum Fit: Hashable, Sendable { case good, notes([String]), no(String)
    public var works: Bool { if case .no = self { return false }; return true } }

public extension Plant {
    /// Does a space suit this plant? Says why not in plain words.
    func fit(_ s: Space) -> Fit {
        if indoor { return s.indoors ? .good : .no("It lives indoors in most of the country.") }
        if s.indoors {
            guard kind == .herb, pot?.ok == true else { return .no("It needs more sun than a window gives.") }
            return s.sunHours >= 4 ? .notes(["It grows slower inside than out."]) : .no("That window is too dark for it.")
        }
        var notes: [String] = []
        if let sun { if s.sunHours + 0.01 < sun.least - 1 { return .no("It needs \(Say.number(sun.least)) hours of sun. This spot gets \(Say.number(s.sunHours)).") }
            if s.sunHours < sun.least { notes.append("A little short on sun, so expect less.") } }
        if s.kind == .pots {
            guard let pot, pot.ok else { return .no("It gets too big for a pot.") }
            if let g = pot.gallons, g > s.potGallons + 0.01 { return .no("It needs a \(Say.number(g)) gallon pot.") }
        } else if let sp = spacing, sp > max(s.width, s.length) { return .no("It needs more room.") }
        return notes.isEmpty ? .good : .notes(notes)
    }
}

public enum Picks {
    /// What to put in the ground now, best first.
    public static func now(_ c: Climate, on d: Day, spaces: [Space], likes: Set<String> = [], avoidHarmful: Bool = false, lib: Library = .shared) -> [Pick] {
        lib.plants.filter { !$0.indoor }.compactMap { p -> Pick? in
            let t = p.timing(c, on: d); guard t.isNow, let w = t.window else { return nil }
            let fits = spaces.filter { p.fit($0).works }; if !spaces.isEmpty && fits.isEmpty { return nil }
            if avoidHarmful, p.pets?.harmful == true { return nil }
            var s = 0.0
            if case .now(_, let left) = t { s += left <= 10 ? 5 : left <= 21 ? 4 : 3 }
            s += likes.contains(p.id) ? 4 : 0; s += Double(3 - p.difficulty); s += p.kind == .vegetable ? 1 : p.kind == .herb ? 0.5 : 0; s += w.way == .seedIndoors ? -1 : 0
            return Pick(plant: p, timing: t, harvest: p.harvest(start: d, way: w.way, climate: c), spaces: fits.map(\.id), score: s)
        }.sorted { ($1.score, $0.plant.name) < ($0.score, $1.plant.name) }
    }
    public static func soon(_ c: Climate, on d: Day, spaces: [Space], within: Int = 75, lib: Library = .shared) -> [Pick] {
        lib.plants.filter { !$0.indoor }.compactMap { p -> Pick? in
            let t = p.timing(c, on: d); let n: Int; switch t { case .soon(_, let k), .later(_, let k): n = k; default: return nil }
            guard n <= within, let w = t.window, spaces.isEmpty || spaces.contains(where: { p.fit($0).works }) else { return nil }
            return Pick(plant: p, timing: t, harvest: p.harvest(start: w.from, way: w.way, climate: c), spaces: [], score: -Double(n))
        }.sorted { ($1.score, $0.plant.name) < ($0.score, $1.plant.name) }
    }
}
