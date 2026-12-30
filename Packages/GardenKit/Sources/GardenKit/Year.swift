import Foundation

public struct CropTotal: Identifiable, Hashable, Sendable { public var plantID: String, pounds: Double, pieces: Int, times: Int; public var id: String { plantID } }
public struct WeekTotal: Identifiable, Hashable, Sendable { public var week: Day, plantID: String, pounds: Double; public var id: String { "\(week)-\(plantID)" } }

/// Looking back over a year.
public struct YearBook: Sendable {
    public var year: Int, grown: Int, kinds: Int, gardenDays: Int, picked: [CropTotal], weeks: [WeekTotal], first: Entry?, last: Entry?, best: CropTotal?, longest: Planting?, sown: Int, came: Int, recovered: Int, lost: Int, photos: [Entry], activity: [Day: Int], spent: Double, worth: Double?
    public var pounds: Double { picked.reduce(0) { $0 + $1.pounds } }
    public init(_ g: Garden, year y: Int, today d: Day) {
        year = y; let a = Day(y, 1, 1), b = Day(y, 12, 31), es = g.entries.filter { $0.day >= a && $0.day <= b && $0.day <= d }.sorted { $0.day < $1.day }
        let ps = g.plantings.filter { p in p.started.map { $0 <= b && $0 <= d && (p.ended ?? d) >= a } ?? false }
        grown = ps.reduce(0) { $0 + $1.count }; kinds = Set(ps.map(\.plantID)).count; gardenDays = Set(es.filter { $0.kind != .photo || $0.plantingID != nil }.map(\.day)).count
        let picks = es.filter { $0.kind == .picked }; func plant(_ e: Entry) -> String? { e.plantID ?? g.planting(e.plantingID)?.plantID }
        picked = Dictionary(grouping: picks.filter { plant($0) != nil }) { plant($0)! }.map { CropTotal(plantID: $0, pounds: $1.reduce(0) { $0 + ($1.amount ?? 0) }, pieces: $1.reduce(0) { $0 + ($1.pieces ?? 0) }, times: $1.count) }.sorted { ($1.pounds, $1.times, $0.plantID) < ($0.pounds, $0.times, $1.plantID) }
        weeks = Dictionary(grouping: picks.filter { ($0.amount ?? 0) > 0 && plant($0) != nil }) { "\(($0.day - $0.day.weekday).number)|\(plant($0)!)" }.map { k, v in let q = k.split(separator: "|"); return WeekTotal(week: Day(number: Int(q[0])!), plantID: String(q[1]), pounds: v.reduce(0) { $0 + ($1.amount ?? 0) }) }.sorted { ($0.week, $0.plantID) < ($1.week, $1.plantID) }
        first = picks.first; last = picks.last; best = picked.first { $0.pounds > 0 }
        longest = ps.filter { $0.added == nil && !($0.plant?.perennial ?? false) && !($0.plant?.indoor ?? false) }.max { (($0.ended ?? d) - $0.started!) < (($1.ended ?? d) - $1.started!) }
        sown = ps.filter { $0.added == nil }.compactMap(\.seedsSown).reduce(0, +); came = ps.filter { $0.added == nil && $0.seedsSown != nil }.compactMap(\.sproutedCount).reduce(0, +)
        recovered = g.troubles.filter { $0.checks.last?.feel == .better && $0.started >= a && $0.started <= b }.count; lost = ps.filter { $0.ending == .died }.count
        photos = es.filter { $0.photo != nil }; activity = Dictionary(es.map { ($0.day, 1) }, uniquingKeysWith: +)
        spent = g.expenses.filter { $0.day >= a && $0.day <= b }.reduce(0) { $0 + $1.dollars }
        let priced = picked.filter { $0.pounds > 0 }.compactMap { t in g.settings.prices[t.plantID].map { $0 * t.pounds } }; worth = priced.isEmpty ? nil : priced.reduce(0, +)
    }
}
public struct MoneyPoint: Identifiable, Hashable, Sendable { public var day: Day, balance: Double; public var id: Day { day } }
public enum Money {
    /// Running balance: what was spent against what the harvest would have cost at the store, at the gardener's own prices.
    public static func line(_ g: Garden, year y: Int, today d: Day) -> [MoneyPoint] {
        var moves: [Day: Double] = [:]; for e in g.expenses where e.day.year == y && e.day <= d { moves[e.day, default: 0] -= e.dollars }
        for e in g.entries where e.kind == .picked && e.day.year == y && e.day <= d { if let id = e.plantID ?? g.planting(e.plantingID)?.plantID, let p = g.settings.prices[id], let a = e.amount { moves[e.day, default: 0] += p * a } }
        var t = 0.0; return moves.keys.sorted().map { k in t += moves[k]!; return MoneyPoint(day: k, balance: t) }
    }
}

/// What to do before a trip, and what someone else should do meanwhile.
public struct TripPlan: Hashable, Sendable {
    public struct Item: Hashable, Sendable, Identifiable { public var id: String, title: String, why: String, plantID: String? }
    public struct Visit: Hashable, Sendable, Identifiable { public var day: Day, tasks: [String]; public var id: Day { day } }
    public var before: [Item], visits: [Visit], alone: Bool, dryDays: Int
    public static func make(_ t: Trip, _ g: Garden, _ w: Weather?, today d: Day) -> TripPlan {
        guard let c = g.climate else { return TripPlan(before: [], visits: [], alone: true, dryDays: 0) }
        var before: [Item] = [], visits: [Day: [String]] = [:]; let grow = g.growing, days = t.nights
        let pick = grow.filter { p in p.expected(c).map { $0.from <= t.back && $0.to >= d } ?? false && (p.plant?.kind != .flower) }
        for p in pick where p.plant!.pickWeeks ?? 1 > 1 || p.expected(c)!.from <= t.leave { let q = p.plant!; before.append(.init(id: "pick-\(p.id)", title: "Pick all the ripe \(q.many)", why: q.pickOften ? "Left on, they slow the plant down." : "So nothing spoils while you’re gone.", plantID: q.id)) }
        let high = (0...days).map { c.usualHigh(t.leave + $0) }.max() ?? 80
        for s in g.here where !g.inSpace(s.id).filter(\.active).isEmpty {
            let live = g.inSpace(s.id).filter(\.active), n = s.name.lowercased()
            let gap: Int; if s.indoors { gap = live.compactMap { $0.plant.flatMap { Water.gapInside($0, on: t.leave)?.first } }.min() ?? 9 } else if s.kind == .pots { gap = high >= 85 ? 1 : high >= 70 ? 2 : 4 } else { gap = high >= 85 ? 4 : 6 }
            before.append(.init(id: "water-\(s.id)", title: s.indoors ? "Water your houseplants the evening before" : "Water the \(n) the evening before", why: s.kind == .pots ? "Then group the pots in shade. They dry out slower together." : s.indoors ? "Move them out of strong sun." : "A deep soak lasts longer than a splash.", plantID: live.first?.plantID))
            if gap < days { for x in stride(from: gap, to: days, by: gap) { visits[t.leave + x, default: []].append(s.kind == .pots ? "Water the \(n) until it runs out the bottom" : s.indoors ? "Check the \(n), water if the top inch is dry" : "Water the \(n) with about \(Say.gallons(Water.gallons(0.7, s.squareFeet))) unless it rained") } }
        }
        if let s = g.here.first(where: { $0.kind == .bed || $0.kind == .ground }), !g.inSpace(s.id).filter(\.active).isEmpty, high >= 75 { before.append(.init(id: "mulch", title: "Cover bare soil with straw or leaves", why: "It keeps the soil damp for days longer.", plantID: nil)) }
        for p in pick where p.plant!.pickOften { let q = p.plant!; for x in stride(from: 3, to: days, by: 3) { visits[t.leave + x, default: []].append("Pick ripe \(q.many) and keep them") } }
        for tr in g.troubles where tr.closed == nil { if let p = g.planting(tr.plantingID), let q = p.plant { before.append(.init(id: "look-\(tr.id)", title: "Look over your \(q.many) once more", why: "You’re watching a problem there.", plantID: q.id)) } }
        let v = visits.keys.sorted().map { Visit(day: $0, tasks: visits[$0]!) }
        return TripPlan(before: before, visits: v, alone: v.isEmpty, dryDays: days)
    }
    /// A plain sheet anyone can follow.
    public func sheet(_ t: Trip, _ g: Garden) -> String {
        var s = "Garden care, \(Say.range(t.leave, t.back))\n\nThank you for looking after the garden.\n"
        for v in visits { s += "\n\(Say.full(v.day))\n" + v.tasks.map { "- \($0)" }.joined(separator: "\n") + "\n" }
        if visits.isEmpty { s += "\nNothing needs doing while we’re away.\n" }
        return s + "\nIf it rained well the day before, skip the garden bed. Pots still need a check."
    }
}
