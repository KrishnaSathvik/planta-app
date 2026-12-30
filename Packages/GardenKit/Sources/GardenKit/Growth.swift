import Foundation

public enum Stage: Int, Codable, Hashable, Comparable, Sendable, CaseIterable { case planned, seed, sprout, growing, flowering, fruiting, ready, resting, finished
    public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue } }

public struct Growth: Hashable, Sendable {
    public var stage: Stage, part: Double // 0...1 of the way to the first picking
    public var days: Int, next: Stage?, nextDay: Day?, harvest: Harvest?
}

public extension Planting {
    /// Where the plant should be by now. Someone's own notes win over the calendar.
    func growth(on d: Day, _ c: Climate) -> Growth {
        guard let p = plant else { return Growth(stage: .growing, part: 0.5, days: 0, next: nil, nextDay: nil, harvest: nil) }
        let start = started ?? planned, h = expected(c), days = max(0, d - start)
        if let ended, ended <= d { return Growth(stage: .finished, part: 1, days: ended - start, next: nil, nextDay: nil, harvest: h) }
        if d < start || started == nil && d <= planned { return Growth(stage: .planned, part: 0, days: 0, next: way == .plant ? .growing : .seed, nextDay: planned, harvest: h) }
        if p.indoor { return Growth(stage: .growing, part: 0.8, days: days, next: nil, nextDay: nil, harvest: nil) }
        let up: Day = sprouted ?? (way == .plant ? start : start + (p.sproutDays.map { ($0[0] + $0[1]) / 2 } ?? 10))
        if d < up { return Growth(stage: .seed, part: 0, days: days, next: .sprout, nextDay: up, harvest: h) }
        let leafy: Day = way == .plant ? start : up + 14
        guard let h else {
            let cold = p.perennial && c.usualHigh(d) < 50
            return Growth(stage: cold ? .resting : d < leafy ? .sprout : p.kind == .flower && d - leafy > 40 ? .flowering : .growing, part: min(1, Double(d - start) / 90), days: days, next: nil, nextDay: nil, harvest: nil)
        }
        let picked = h.from, span = max(1, picked - start), part = min(1, Double(d - start) / Double(span))
        if d > h.to { return Growth(stage: p.perennial ? .growing : .finished, part: 1, days: days, next: nil, nextDay: nil, harvest: h) }
        if d >= picked { return Growth(stage: p.kind == .flower ? .flowering : .ready, part: 1, days: days, next: .finished, nextDay: h.to, harvest: h) }
        if d < leafy { return Growth(stage: .sprout, part: part, days: days, next: .growing, nextDay: leafy, harvest: h) }
        if p.fruits {
            let bloom = flowering ?? start + Int(Double(span) * 0.5), fruit = min(picked - 7, (flowering ?? bloom) + 14)
            if d >= max(fruit, bloom + 7) { return Growth(stage: .fruiting, part: part, days: days, next: .ready, nextDay: picked, harvest: h) }
            if d >= bloom { return Growth(stage: .flowering, part: part, days: days, next: .fruiting, nextDay: fruit, harvest: h) }
            return Growth(stage: .growing, part: part, days: days, next: .flowering, nextDay: bloom, harvest: h)
        }
        return Growth(stage: .growing, part: part, days: days, next: .ready, nextDay: picked, harvest: h)
    }
    /// First and last picking we expect, from the real start when there is one.
    func expected(_ c: Climate) -> Harvest? {
        guard let p = plant else { return nil }
        let h = way == .seedIndoors && movedOut != nil ? p.harvest(start: movedOut!, way: .plant, variety: varietyDays, climate: c) : p.harvest(start: started ?? planned, way: way, variety: varietyDays, climate: c)
        // Once it's really growing, a plant you pick from again and again carries on until the cold.
        guard let h, active, p.keepsGiving, !p.perennial, let f = p.nextFirstFrost(after: started ?? planned, c) else { return h }
        let end = f + { switch p.frost?.type { case .hardy: 45; case .halfHardy: 14; default: 0 } }()
        return end > h.to ? Harvest(from: h.from, to: end, endsAtFrost: true) : h
    }
    /// True when its season has clearly ended but nobody has said so: well past its last picking, or a tender plant after the freeze.
    func isOver(on d: Day, _ g: Garden) -> Bool {
        guard active, let c = g.climate, let p = plant, !p.indoor, !p.perennial, g.space(spaceID)?.indoors != true else { return false }
        guard let last = expected(c)?.to else { return p.nextFirstFrost(after: started ?? planned, c).map { d > $0 + 14 && (p.frost?.type == .tender || p.frost?.type == .veryTender) } ?? false }
        // Warm places have no frost to end things, so wait longer there before asking.
        return d > max(last, g.lastPicked(id) ?? last) + (c.firstFrost(d.year) == nil && p.keepsGiving ? 45 : 12)
    }
    /// How big it looks from above on a day, 0 (not there) to 1 (full size). For drawing the bed.
    func size(on d: Day, _ c: Climate) -> Double {
        guard let p = plant else { return 0 }
        let out = outside; if d < out { return 0 }; if let ended, d > ended { return 0 }
        if p.indoor { return 0.85 }
        let h = expected(c); if ended == nil, let h, d > h.to, !p.perennial { return 0 }
        let up = way == .seedOutdoors ? (sprouted ?? out + (p.sproutDays.map { ($0[0] + $0[1]) / 2 } ?? 10)) : out
        if d < up { return 0.001 }
        let full = h.map { max(21, Double($0.from - up) * (p.fruits ? 0.75 : 0.95)) } ?? 70, x = min(1, Double(d - up) / full), s = x * x * (3 - 2 * x)
        return (way == .seedOutdoors ? 0.14 : 0.26) + s * (way == .seedOutdoors ? 0.86 : 0.74)
    }
    /// Last day it takes up room.
    func leaves(_ c: Climate) -> Day { if let ended { return ended }; if plant?.perennial == true || plant?.indoor == true { return outside + 3650 }; return expected(c)?.to ?? outside + 110 }
}

/// How far along something is that was growing before the app knew about it.
public enum FarAlong: String, Codable, Hashable, Sendable, CaseIterable { case small, growing, picking }
public extension Plant {
    /// Houseplants and plants that come back every year don't count down to a harvest, so there's nothing to ask.
    var asksHowFar: Bool { !indoor && !perennial && days != nil }
    /// A start date that fits what the gardener sees today.
    func already(_ far: FarAlong, in s: Space, count n: Int, on d: Day, among g: Garden? = nil) -> Planting {
        let way: Way = ways.contains(.plant) ? .plant : ways.first ?? .plant, t = daysToPick(way).map { ($0.low + $0.high) / 2 } ?? 60
        let left: Int = switch far { case .small: min(14, t / 4); case .growing: t / 2; case .picking: t + 6 }
        let age = asksHowFar ? left : perennial ? 365 : 30
        var q = Planting(plantID: id, spaceID: s.id, count: n, way: way, planned: d - age, started: d - age); q.added = d
        if way != .plant { q.sprouted = min(d, q.started! + (sproutDays.map { ($0[0] + $0[1]) / 2 } ?? 10)) }
        if s.kind == .pots, (spacing ?? 12) < 8 { q.seedsSown = n; q.count = 1 }
        // Give it room in the bed. If the bed is fuller than we'd plant it, draw what fits and keep the real number.
        if let g, s.kind == .bed || s.kind == .ground { var k = n; while k > 0 { if let x = Layout.place(self, count: k, in: s, around: Layout.spots(g, s, from: d, to: d + 60)) { q.spots = x; break }; k = k > 8 ? k * 2 / 3 : k - 1 } }
        return q
    }
}

public extension Stage {
    func name(_ p: Plant?) -> String {
        switch self {
        case .planned: "Planned"; case .seed: "In the soil"; case .sprout: "Seedling"; case .growing: "Growing"; case .flowering: "Flowering"
        case .fruiting: ["tomato", "cherry-tomato"].contains(p?.id ?? "") ? "Green fruit" : ["bush-beans", "peas", "okra"].contains(p?.id ?? "") ? "Pods forming" : "Fruit forming"
        case .ready: "Ready to pick"; case .resting: "Resting"; case .finished: "Finished"
        }
    }
}
