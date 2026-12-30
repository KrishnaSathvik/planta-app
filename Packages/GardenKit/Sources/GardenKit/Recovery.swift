import Foundation

/// A way forward when a date slipped.
public struct WayForward: Identifiable, Hashable, Sendable {
    public enum Act: Hashable, Sendable { case plant(way: Way, variety: String?, days: Int?), swap(String), wait(Day) }
    public enum Verdict: Hashable, Sendable { case works(spare: Int), tight(spare: Int), tooLate(by: Int) }
    public var id: String, title: String, say: String, act: Act, start: Day, harvest: Harvest?, verdict: Verdict
    /// How the cold decides it, in one sentence. Nothing where it never freezes.
    public var cold: String? = nil
    public var works: Bool { if case .tooLate = verdict { false } else { true } }
}

public enum Recovery {
    /// How much slack there is between the last likely picking day and the cold (or heat) that ends it.
    static func verdict(_ p: Plant, _ way: Way, start: Day, days: Int?, _ c: Climate) -> (Harvest?, WayForward.Verdict) {
        let h = p.harvest(start: start, way: way, variety: days, climate: c)
        guard let need = p.daysToPick(way, variety: days), let f = p.nextFirstFrost(after: start, c) else { return (h, .works(spare: 60)) }
        let grace = switch p.frost?.type { case .hardy: 21; case .halfHardy: 7; default: 0 }, spare = f + grace - (start + need.high)
        return (h, spare < 0 ? .tooLate(by: -spare) : spare < 14 ? .tight(spare: spare) : .works(spare: spare))
    }
    /// What the spare time counts to. Hardy plants live through the first frosts but stop growing soon after; tender ones die in them.
    static func cold(_ p: Plant, _ v: WayForward.Verdict, start: Day, _ c: Climate) -> String? {
        guard let f = p.nextFirstFrost(after: start, c), let t = p.frost?.type else { return nil }
        let many = Say.capital(p.many)
        func ready(_ n: Int, _ then: String) -> String { n < 3 ? "A slow plant is ready only just \(then)." : "Even a slow plant is ready \(Say.span(n)) \(then)." }
        switch (t, v) {
        case (.hardy, .works(let n)), (.hardy, .tight(let n)): return "\(many) can take a light frost. \(ready(n, "before growth stops, around \(Say.about(f + 21))"))"
        case (.hardy, .tooLate(let n)): return "\(many) can take a light frost, but growth stops around \(Say.about(f + 21)). A slow plant would be \(Say.span(n)) late."
        case (.halfHardy, .works(let n)), (.halfHardy, .tight(let n)): return "\(many) can take a light frost, not a hard one. \(ready(n, "before that’s likely, around \(Say.about(f + 7))"))"
        case (.halfHardy, .tooLate(let n)): return "\(many) can take a light frost, but a hard one is likely from \(Say.about(f + 7)). A slow plant would be \(Say.span(n)) late."
        case (_, .works(let n)), (_, .tight(let n)): return "Frost kills \(p.many), usually around \(Say.short(f)). \(ready(n, "before that"))"
        case (_, .tooLate(let n)): return "Frost kills \(p.many), usually around \(Say.short(f)). A slow plant would be \(Say.span(n)) late."
        }
    }
    /// Honest options for something that didn't get started, best first. Ones that can't work are shown last so it's clear why.
    public static func options(_ q: Planting, _ g: Garden, on d: Day) -> [WayForward] {
        guard let p = q.plant, let c = g.climate, let s = g.space(q.spaceID) else { return [] }
        var out: [WayForward] = []
        let quick = p.varieties.filter { $0.days != nil }.min { $0.days! < $1.days! }
        if p.ways.contains(.plant), p.frost?.out != nil || q.way != .plant {
            let (h, v) = verdict(p, .plant, start: d + 2, days: nil, c)
            out.append(.init(id: "buy", title: "Buy \(p.plantWord.map { $0.hasSuffix("s") ? $0 : $0 + "s" } ?? "small plants")", say: "They skip the first \(max(3, p.weeksInside)) weeks.", act: .plant(way: .plant, variety: nil, days: nil), start: d + 2, harvest: h, verdict: v, cold: cold(p, v, start: d + 2, c)))
        }
        if p.ways.contains(q.way) || q.way != .plant {
            let way: Way = p.ways.contains(.seedOutdoors) ? .seedOutdoors : q.way
            let (h, v) = verdict(p, way, start: d, days: nil, c)
            out.append(.init(id: "now", title: way == .plant ? "Plant them now anyway" : "Start seeds now anyway", say: way == .plant ? "Later than planned." : "Seeds take the longest.", act: .plant(way: way, variety: nil, days: nil), start: d, harvest: h, verdict: v, cold: cold(p, v, start: d, c)))
            if let quick, let qd = quick.days, qd < (p.days?[0] ?? 0) + 3 {
                let (h2, v2) = verdict(p, way, start: d, days: qd, c)
                if h2 != nil, h2!.from < h?.from ?? .init(number: .max) || v2 != v { out.append(.init(id: "quick", title: "Grow a faster kind", say: "\(quick.name), from seed. \(h.flatMap { a in h2.map { a.from - $0.from } }.flatMap { $0 > 3 ? "Ready about \(Say.span($0)) sooner." : nil } ?? "It’s one of the quickest.")", act: .plant(way: way, variety: quick.name, days: qd), start: d, harvest: h2, verdict: v2, cold: cold(p, v2, start: d, c))) }
            }
        }
        // Something else that suits the same spot and is in season.
        let busy = Set(g.current.map(\.plantID))
        if let alt = Picks.now(c, on: d, spaces: [s]).first(where: { $0.plant.kind == .vegetable && $0.plant.id != p.id && !busy.contains($0.plant.id) && $0.plant.coolSeason == p.coolSeason && $0.timing.window?.way != .seedIndoors }), let w = alt.timing.window {
            let (h, v) = verdict(alt.plant, w.way, start: d, days: nil, c)
            out.append(.init(id: "swap", title: "Grow \(alt.plant.many) instead", say: "Good to start right now in the same spot.", act: .swap(alt.plant.id), start: d, harvest: h, verdict: v, cold: cold(alt.plant, v, start: d, c)))
        }
        let next = (p.windows(c, year: d.year) + p.windows(c, year: d.year + 1)).filter { $0.from > d + 14 }.min { $0.from < $1.from }
        if let next { out.append(.init(id: "wait", title: "Wait for \(next.season.rawValue)", say: "The next good time starts \(Say.short(next.from)).", act: .wait(next.from), start: next.from, harvest: p.harvest(start: next.from, way: next.way, climate: c), verdict: .works(spare: 60))) }
        func rank(_ o: WayForward) -> Int { switch o.verdict { case .works: o.id == "wait" ? 2 : o.id == "swap" ? 1 : 0; case .tight: 1; case .tooLate: 5 } }
        return out.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }
}

public struct WhatIf: Hashable, Sendable {
    public var plant: Plant, shift: Int, way: Way, frostEarly: Bool, count: Int
    public init(plant: Plant, shift: Int = 0, way: Way, frostEarly: Bool = false, count: Int = 1) { self.plant = plant; self.shift = shift; self.way = way; self.frostEarly = frostEarly; self.count = count }
    public struct Outcome: Hashable, Sendable { public var start: Day, from: Day?, to: Day?, frost: Day?, weeks: Double, pounds: Double?, fails: Bool }
    public func run(from base: Day, _ c: Climate) -> Outcome {
        let s = base + shift; guard let need = plant.daysToPick(way) else { return Outcome(start: s, from: nil, to: nil, frost: nil, weeks: 0, pounds: nil, fails: false) }
        let usual = plant.nextFirstFrost(after: s, c), f = frostEarly ? usual.map { u in c.station.firstFrost?.early.map { m in let e = m.on(u.year); return e < s ? u : e } ?? u - 14 } : usual
        let from = s + (need.low + need.high) / 2, whole = max(1, plant.pickWeeks ?? 4), grace = switch plant.frost?.type { case .hardy: 45; case .halfHardy: 14; default: 0 }
        let end = f.map { min(from + Int(whole * 7), $0 + grace) } ?? from + Int(whole * 7), weeks = max(0, Double(end - from) / 7)
        let part = min(1, weeks / whole), one = plant.yield.map { $0.per == "plant" ? $0.pounds : $0.pounds * (plant.spacing ?? 12) / 12 }
        return Outcome(start: s, from: from, to: max(from, end), frost: f, weeks: weeks, pounds: one.map { $0 * Double(count) * part }, fails: weeks <= 0)
    }
}
