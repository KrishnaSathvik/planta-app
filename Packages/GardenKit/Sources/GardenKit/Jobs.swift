import Foundation

public enum JobKind: String, Codable, Hashable, Sendable { case cover, pick, water, plant, sow, sowInside, moveOut, care, sprouts, look, missed, heat, trip, over }

/// Something to do in the garden, with the reason.
public struct Job: Identifiable, Hashable, Sendable {
    public var id: String, kind: JobKind, title: String, why: String, due: Day, until: Day?, weight: Int
    public var plantings: [UUID], spaceID: UUID?, plantID: String?, careID: String?, troubleID: UUID?
    public var steps: [String]
    public init(id: String, kind: JobKind, title: String, why: String, due: Day, until: Day? = nil, weight: Int, plantings: [UUID] = [], spaceID: UUID? = nil, plantID: String? = nil, careID: String? = nil, troubleID: UUID? = nil, steps: [String] = []) { self.id = id; self.kind = kind; self.title = title; self.why = why; self.due = due; self.until = until; self.weight = weight; self.plantings = plantings; self.spaceID = spaceID; self.plantID = plantID; self.careID = careID; self.troubleID = troubleID; self.steps = steps }
}

public enum Jobs {
    /// What needs doing on a day, most pressing first.
    public static func on(_ d: Day, _ g: Garden, _ w: Weather?) -> [Job] {
        guard let c = g.climate else { return [] }
        var out: [Job] = []
        out += cold(d, g, w) + heat(d, g, w)
        for s in g.here { if let j = water(s, d, g, w) { out.append(j) } }
        for p in g.current { out += forPlanting(p, d, g, w, g.climate(for: p) ?? c) }
        for t in g.troubles where t.closed == nil { if let n = t.next, n <= d, let p = g.planting(t.plantingID), p.ended == nil {
            let name = t.problemID.flatMap { Library.shared.problem($0)?.name.lowercased() }
            out.append(Job(id: "look-\(t.id)-\(n)", kind: .look, title: "See how your \(p.plant?.many ?? "plant") \(p.plant?.be ?? "is") doing", why: name.map { "You saw \($0) \(Say.ago(t.started, from: d)). Is it better?" } ?? "You saw a problem \(Say.ago(t.started, from: d)).", due: n, weight: 70, plantings: [p.id], spaceID: p.spaceID, plantID: p.plantID, troubleID: t.id))
        } }
        // A joined job's mark counts for each part of it, whatever is joined next time.
        func marked(_ id: String) -> Bool { g.marks.contains { m in (m.job == id || m.job.hasPrefix("pick-rain-") && m.job.dropFirst(10).split(separator: "+").contains { $0 == id }) && { if case .later(let x) = m.what { x > d } else { true } }() } }
        out.removeAll { marked($0.id) }
        // Two kinds to pick before the same rain is one trip outside, so it's one job.
        let wet = out.filter { $0.id.hasPrefix("pick-") && $0.title.hasSuffix("before the rain") }
        if wet.count > 1, let first = wet.first {
            let all = wet.compactMap { $0.plantID.flatMap { Library.shared[$0]?.many } }, tomatoes = all.allSatisfy { $0.hasSuffix("tomatoes") }
            out.removeAll { wet.contains($0) }
            out.append(Job(id: "pick-rain-\(wet.map(\.id).sorted().joined(separator: "+"))", kind: .pick, title: "Pick ripe \(tomatoes ? "tomatoes" : Say.list(all)) before the rain", why: tomatoes ? "Big ones and cherry ones both split when they soak." : first.why, due: first.due, weight: first.weight, plantings: wet.flatMap(\.plantings), spaceID: first.spaceID, plantID: first.plantID, steps: first.steps))
        }
        if let t = g.trips.first(where: { $0.leave > d && $0.leave - d <= 4 }), !marked("trip-\(t.id)") { out.append(Job(id: "trip-\(t.id)", kind: .trip, title: "Get the garden ready for your trip", why: "You leave \(Say.near(t.leave, from: d)) for \(Say.count(t.nights, "night")).", due: d, until: t.leave, weight: 60)) }
        return out.sorted { ($1.weight, $0.due, $0.id) < ($0.weight, $1.due, $1.id) }
    }
    /// The next few days, without what today already shows.
    public static func ahead(_ d: Day, days: Int, _ g: Garden, _ w: Weather?) -> [(day: Day, jobs: [Job])] {
        let now = on(d, g, w)
        // Watering comes round again and again, so the week shows it once for each spot.
        var seen = Set(now.map(\.id)), watered = Set(now.filter { $0.kind == .water }.map(\.spaceID)), out: [(Day, [Job])] = []
        for i in 1...days { let j = on(d + i, g, w).filter { k in !seen.contains(k.id) && !(k.kind == .water && watered.contains(k.spaceID)) && k.kind != .missed && k.kind != .over }; seen.formUnion(j.map(\.id)); watered.formUnion(j.filter { $0.kind == .water }.map(\.spaceID)); if !j.isEmpty { out.append((d + i, j)) } }
        return out
    }
    static func those(_ p: Planting) -> String { "your \(p.plant?.many ?? p.title.lowercased())" }

    static func cold(_ d: Day, _ g: Garden, _ w: Weather?) -> [Job] {
        guard let w, let n = (0...2).compactMap({ i in w[d + i].flatMap { x in x.low.map { (x.day, $0) } } }).filter({ $0.1 <= 36 }).min(by: { $0.0 < $1.0 }) else { return [] }
        let risk = atRisk(g, low: n.1, on: d); guard !risk.isEmpty else { return [] }
        let when = n.0 == d ? "tonight" : "\(Say.near(n.0, from: d)) night"
        return [Job(id: "cold-\(n.0)", kind: .cover, title: "Cover plants \(when)", why: "It could drop to \(Int(n.1.rounded()))°. \(Say.capital(Say.list(Array(Set(risk.compactMap { $0.plant?.many })).sorted()))) can’t take that.", due: d, until: n.0, weight: 100, plantings: risk.map(\.id), plantID: risk.first?.plantID, steps: ["Water the soil in the afternoon. Damp soil holds warmth.", "Lay a sheet or light blanket over the plants, down to the ground.", "Bring small pots inside or against the house.", "Take covers off in the morning once it’s above freezing."])]
    }
    /// Plants outside that a low could hurt.
    public static func atRisk(_ g: Garden, low: Double, on d: Day) -> [Planting] {
        g.growing.filter { p in guard let q = p.plant, let s = g.space(p.spaceID), !s.indoors, !p.inTray, p.outside <= d, !p.isOver(on: d, g) else { return false }
            let limit: Double = switch q.frost?.type { case .hardy: 20; case .halfHardy: 28; case .tender: 33; case .veryTender: 36; case nil: 33 }
            return low <= max(limit, min(q.frost?.survivesF ?? 0, 45)) }
    }
    static func heat(_ d: Day, _ g: Garden, _ w: Weather?) -> [Job] {
        guard let hot = w?[d]?.high ?? w?[d + 1]?.high, hot >= 95, !g.growing.filter({ !(g.space($0.spaceID)?.indoors ?? true) }).isEmpty else { return [] }
        return [Job(id: "heat-\(d)", kind: .heat, title: "Water early, it’ll hit \(Int(hot.rounded()))°", why: "Leaves droop on a day like this and usually pick up by evening. Early water helps most.", due: d, weight: 50, steps: ["Water at the soil before 10 in the morning.", "Give lettuce and new plants some shade in the afternoon.", "Don’t feed or cut plants back today."])]
    }
    static func water(_ s: Space, _ d: Day, _ g: Garden, _ w: Weather?) -> Job? {
        if s.indoors {
            let due = g.inSpace(s.id).filter { p in guard p.active, let q = p.plant else { return false }; let gap = Water.gapInside(q, on: d)?.first ?? 9; return d - (g.lastWatered(s.id, p.id) ?? p.started ?? d) >= gap }
            guard !due.isEmpty else { return nil }
            let names = due.compactMap { $0.plant?.name.lowercased() }, inch = due.compactMap { $0.plant?.indoorWater?.whenDryInches }.min() ?? 1
            return Job(id: "water-\(s.id)-\(d)", kind: .water, title: names.count > 2 ? "Check your houseplants" : "Check the \(Say.list(names))", why: due.contains { $0.plant?.indoorWater?.whenDryInches == nil } ? "Push a finger in. Water only the ones that are dry." : "Water only if the top \(Say.inches(max(1, inch))) of soil \(inch > 1 ? "are" : "is") dry.", due: d, weight: 30, plantings: due.map(\.id), spaceID: s.id, plantID: due.first?.plantID)
        }
        guard let k = Water.check(s, g, w, on: d) else { return nil }
        let name = s.name.lowercased()
        switch k.call {
        case .water(_, let gal): return Job(id: "water-\(s.id)-\(d)", kind: .water, title: "Water the \(name)", why: k.last == nil && k.had < 1 ? "Rain gave it \(Say.number(k.had)) of the \(Say.number(k.need)) \(k.need <= 1.04 ? "inch" : "inches") it needs. If you haven’t watered this week, give it about \(Say.gallons(gal))." : "\(k.last.map { "Last watered \(Say.ago($0, from: d)). " } ?? "")It’s had \(Say.number(k.had)) of the \(Say.number(k.need)) \(k.need <= 1.04 ? "inch" : "inches") it needs. Give it about \(Say.gallons(gal)).", due: d, weight: 80, plantings: g.inSpace(s.id).filter(\.active).map(\.id), spaceID: s.id, plantID: g.inSpace(s.id).first(where: \.active)?.plantID)
        case .feel: return Job(id: "water-\(s.id)-\(d)", kind: .water, title: "Check the \(name)", why: "\((w?[d]?.high ?? g.climate?.usualHigh(d) ?? 70) >= 80 ? "Pots dry out fast in the heat. " : "")If the top inch is dry, water until it runs out the bottom.", due: d, weight: 65, plantings: g.inSpace(s.id).filter(\.active).map(\.id), spaceID: s.id, plantID: g.inSpace(s.id).first(where: \.active)?.plantID)
        default: return nil
        }
    }
    static func forPlanting(_ p: Planting, _ d: Day, _ g: Garden, _ w: Weather?, _ c: Climate) -> [Job] {
        guard let q = p.plant else { return [] }
        var out: [Job] = []; let them = those(p)
        if p.waiting {
            guard p.planned <= d else { return [] }
            let t = q.timing(c, on: d, ways: [p.way]), open: Day? = switch t { case .now(let w, _): w.allYear ? d + 60 : w.to; case .late(_, let u): u; case .anytime, .unknown: d + 30; default: nil }
            // Long past, it stops being urgent.
            if open == nil, d - p.planned > 75 { return [Job(id: "missed-\(p.id)-\(p.planned)-old", kind: .missed, title: "\(Say.capital(q.many)) still on your plan", why: "The date was \(Say.short(p.planned)). Move it or take it off.", due: p.planned, weight: 20, plantings: [p.id], spaceID: p.spaceID, plantID: q.id)] }
            guard let open else { return [Job(id: "missed-\(p.id)-\(p.planned)", kind: .missed, title: "\(Say.capital(q.many)) didn’t get started", why: late(q, p, d, c), due: p.planned, weight: 75, plantings: [p.id], spaceID: p.spaceID, plantID: q.id)] }
            let left = open - d, tail = left <= 14 ? " You have \(left == 0 ? "today" : Say.span(left)) left for this." : ""
            switch p.way {
            case .plant: out.append(Job(id: "plant-\(p.id)", kind: .plant, title: q.indoor ? "Bring home \(p.count > 1 ? q.many : "a \(q.name.lowercased())")" : "Plant \(p.count > 1 || q.many == q.name.lowercased() ? "\(p.count) \(q.one) \(word(q, p.count))" : "a \(q.one) plant")", why: q.indoor || c.inside ? "Any time of year is fine." : t == .unknown ? "We don’t have checked dates for it here, so ask locally if now is a good time." : "\(open - d > 14 ? "It’s a good time." : "It’s time.")\(tail)", due: p.planned, until: open, weight: left <= 5 ? 90 : 72, plantings: [p.id], spaceID: p.spaceID, plantID: q.id, steps: q.how.map { "\($0.title). \($0.text)" }))
            case .seedOutdoors: out.append(Job(id: "sow-\(p.id)", kind: .sow, title: "Sow \(q.one == q.name.lowercased() ? q.one : q.one) seeds", why: "\(q.seedDepth.map { "\(Say.capital(Say.inches($0))) deep, straight in the soil." } ?? "Straight in the soil.")\(tail)", due: p.planned, until: open, weight: left <= 5 ? 90 : 72, plantings: [p.id], spaceID: p.spaceID, plantID: q.id, steps: q.how.map { "\($0.title). \($0.text)" }))
            case .seedIndoors: out.append(Job(id: "sowin-\(p.id)", kind: .sowInside, title: "Start \(q.one) seeds inside", why: "They need about \(q.weeksInside) weeks indoors before they go out.\(tail)", due: p.planned, until: open, weight: 72, plantings: [p.id], spaceID: p.spaceID, plantID: q.id))
            }
            return out
        }
        guard p.active, let started = p.started, started <= d else { return [] }
        if p.isOver(on: d, g) { return [Job(id: "over-\(p.id)", kind: .over, title: "\(Say.capital(q.be)) your \(q.many) finished?", why: "Their season has usually ended by now. Tell us and we’ll stop asking about them.", due: d, weight: 45, plantings: [p.id], spaceID: p.spaceID, plantID: q.id)] }
        let grow = p.growth(on: d, c)
        if p.inTray, !q.indoor, p.outside <= d { out.append(Job(id: "out-\(p.id)", kind: .moveOut, title: "Move \(them) outside", why: "They’ve had their weeks inside and it’s warm enough. Set them out for a few hours a day first.", due: p.outside, weight: 74, plantings: [p.id], spaceID: p.spaceID, plantID: q.id, steps: ["Put them outside in shade for two hours.", "Add an hour or two each day for a week.", "Then plant them on a cloudy afternoon and water well."])) }
        if p.way != .plant, p.sprouted == nil, let s = q.sproutDays, d >= started + s[1] { out.append(Job(id: "sprouts-\(p.id)", kind: .sprouts, title: "Have \(them) come up?", why: "\(Say.capital(q.many)) usually show within \(s[1]) days. It’s been \(d - started).", due: started + s[1], weight: 68, plantings: [p.id], spaceID: p.spaceID, plantID: q.id)) }
        if grow.stage == .ready, let h = grow.harvest {
            let last = g.lastPicked(p.id), splits = ["tomato", "cherry-tomato", "watermelon", "cabbage"].contains(q.id)
            let rain = w?[d + 1].map { $0.rain >= 0.5 && $0.chance >= 0.5 } ?? false || w?[d].map { !$0.seen && $0.rain >= 0.5 && $0.chance >= 0.5 } ?? false
            let gap = q.pickOften || (rain && splits) ? 2 : q.keepsGiving ? 5 : 7
            if last == nil || (q.pickWeeks ?? 1) > 1 || q.keepsGiving, d - (last ?? h.from - gap) >= gap {
                let first = last == nil && p.added == nil && d - h.from < 4
                out.append(Job(id: "pick-\(p.id)-\(last?.description ?? "first")", kind: .pick, title: rain && splits ? "Pick ripe \(q.many) before the rain" : first ? "Look for your first \(q.many)" : "Pick your \(q.many)", why: rain && splits ? "A soaking can split them." : q.pickOften ? "Picking often keeps more coming." : q.ready?.signs.first.map { "Look for: \($0.prefix(1).lowercased() + $0.dropFirst())." } ?? "They should be ready.", due: (last ?? h.from - gap) + gap, weight: rain && splits ? 95 : 78, plantings: [p.id], spaceID: p.spaceID, plantID: q.id, steps: (q.ready?.signs.map { "Ready when: \($0.prefix(1).lowercased() + $0.dropFirst())." } ?? []) + [q.ready?.how, q.ready?.keep.map { "Keeps: \($0)" }].compactMap { $0 }))
            }
        }
        if grow.stage != .ready || q.fruits, grow.stage != .finished {
            for care in q.care where !Plant.covered.contains(care.id) { guard let from = care.fromDay, !p.inTray else { continue }
                let first = p.outside + from; guard d >= first, care.until.map({ d <= p.outside + $0 }) ?? true else { continue }
                // What was due before the app knew the plant has been seen to, or it no longer matters.
                if let a = p.added, care.every == nil, first <= a { continue }
                let done = g.entries.filter { $0.plantingID == p.id && $0.task == care.id }.map(\.day).max() ?? (first <= (p.added ?? first - 1) ? p.added : nil)
                let due: Day; if let done { guard let e = care.every else { continue }; due = done + e } else { due = first; if care.every == nil, d - first > 21 { continue } }
                guard d >= due else { continue }
                // A round that was never logged shouldn't pile up: ask once per round.
                let round = care.every.map { max(0, (d - first) / max(1, $0)) } ?? 0
                out.append(Job(id: "care-\(p.id)-\(care.id)-\(done.map(\.description) ?? "r\(round)")", kind: .care, title: care.title, why: "\(Say.capital(q.many)). \(care.why)", due: due, weight: 40, plantings: [p.id], spaceID: p.spaceID, plantID: q.id, careID: care.id))
            }
        }
        return out
    }
    static func word(_ q: Plant, _ n: Int) -> String { switch q.plantWord { case "sets": "sets"; case "cloves": "cloves"; case "slips": "slips"; case "seed potatoes": "pieces"; default: n == 1 ? "plant" : "plants" } }
    /// Why a start date passed, and what still works, so this never argues with what the Explore tab says.
    static func late(_ q: Plant, _ p: Planting, _ d: Day, _ c: Climate) -> String {
        let last = lastDay(q, p, c), seeds = p.way != .plant
        if seeds, let w = q.timing(c, on: d, ways: [.plant]).window, q.timing(c, on: d, ways: [.plant]).isNow { return "It’s too late for seeds, but small plants can go in until \(Say.short(w.stretch ?? w.to))." }
        return "\(seeds ? "Seeds" : "They") needed to go in \(Say.by(last, from: d)). There are still ways to do it."
    }
    static func lastDay(_ q: Plant, _ p: Planting, _ c: Climate) -> Day {
        (q.windows(c, year: p.planned.year) + q.windows(c, year: p.planned.year - 1)).filter { $0.way == p.way && $0.from <= p.planned + 21 }.map { $0.stretch ?? $0.to }.filter { $0 >= p.planned }.min() ?? p.planned
    }
}
