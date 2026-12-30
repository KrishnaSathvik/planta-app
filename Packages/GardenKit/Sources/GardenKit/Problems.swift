import Foundation

public struct Problem: Codable, Hashable, Identifiable, Sendable {
    public var id: String, name: String, proper: String, kind: String, plants: [String], signs: [String], place: [String]
    public var looks: String, tellApart: String?, favors: [String], serious: Int, spreads: Bool, doNow: [String], dont: [String], watch: String?, checkAgainDays: Int, getHelp: String?, sources: [Source]
    enum CodingKeys: String, CodingKey { case id, name, proper, kind, plants, signs, place = "where", looks, tellApart, favors, serious, spreads, doNow, dont, watch, checkAgainDays, getHelp, sources }
    public func affects(_ p: Plant) -> Bool { plants.contains("any") || plants.contains(p.id) || (p.indoor && plants.contains("indoor")) }
}

public struct Sign: Identifiable, Hashable, Sendable { public var id: String, name: String, symbol: String
    public static let all = [
        Sign(id: "spots", name: "Spots", symbol: "circle.dotted"), Sign(id: "yellow", name: "Yellow leaves", symbol: "leaf"), Sign(id: "brown", name: "Brown or dry", symbol: "leaf.fill"), Sign(id: "wilting", name: "Drooping", symbol: "arrow.down.to.line"),
        Sign(id: "holes", name: "Holes or bites", symbol: "circle.grid.cross"), Sign(id: "bugs", name: "I see bugs", symbol: "ladybug"), Sign(id: "powder", name: "White powder", symbol: "aqi.medium"), Sign(id: "curling", name: "Curling leaves", symbol: "hurricane"),
        Sign(id: "fruitSpots", name: "Marks on fruit", symbol: "circle.lefthalf.filled"), Sign(id: "fruitSplit", name: "Split fruit", symbol: "bolt"), Sign(id: "noFruit", name: "No fruit", symbol: "nosign"), Sign(id: "noFlowers", name: "No flowers", symbol: "camera.macro"),
        Sign(id: "dropping", name: "Falling off", symbol: "arrow.down"), Sign(id: "slow", name: "Not growing", symbol: "tortoise"), Sign(id: "pale", name: "Pale", symbol: "circle.dashed"), Sign(id: "leggy", name: "Tall and thin", symbol: "arrow.up"),
        Sign(id: "sticky", name: "Sticky", symbol: "drop"), Sign(id: "webs", name: "Fine webs", symbol: "network"), Sign(id: "rot", name: "Soft or rotting", symbol: "allergens"), Sign(id: "purple", name: "Purple leaves", symbol: "paintpalette"),
    ]
    public static func named(_ id: String) -> Sign? { all.first { $0.id == id } }
    /// The signs a plant can show, most likely first: what its own known troubles look like, then the ones any plant gets.
    public static func likely(on p: Plant, lib: Library = .shared) -> [Sign] {
        var score: [String: Double] = [:]
        for q in lib.problems where q.affects(p) { let own = !q.plants.contains("any") && !q.plants.contains("indoor"); for (i, s) in q.signs.enumerated() { score[s, default: 0] += (own ? 1.6 : 1) / Double(i + 1) } }
        return all.enumerated().filter { score[$0.element.id] != nil }.sorted { (score[$1.element.id]!, $0.offset) < (score[$0.element.id]!, $1.offset) }.map(\.element)
    }
}
public struct Whereabouts: Identifiable, Hashable, Sendable { public var id: String, name: String
    public static let all = [Whereabouts(id: "lowLeaves", name: "Lowest leaves"), Whereabouts(id: "newLeaves", name: "New leaves"), Whereabouts(id: "allLeaves", name: "Leaves all over"), Whereabouts(id: "underLeaves", name: "Under the leaves"), Whereabouts(id: "stem", name: "Stems"), Whereabouts(id: "flower", name: "Flowers"), Whereabouts(id: "fruit", name: "Fruit"), Whereabouts(id: "soil", name: "Around the soil"), Whereabouts(id: "wholePlant", name: "The whole plant")] }

public struct Guess: Identifiable, Hashable, Sendable {
    public enum Sure: Int, Hashable, Sendable, Comparable { case could, likely, veryLikely; public static func < (a: Sure, b: Sure) -> Bool { a.rawValue < b.rawValue } }
    public var problem: Problem, score: Double, sure: Sure, reasons: [String]
    public var id: String { problem.id }
}

public enum Diagnosis {
    /// What the last two weeks and the care log say about conditions.
    public static func conditions(_ p: Planting, _ g: Garden, _ w: Weather?, on d: Day) -> Set<String> {
        var out: Set<String> = []; guard let s = g.space(p.spaceID) else { return out }
        let past = (w?.days ?? []).filter { $0.day <= d && $0.day > d - 14 && $0.seen }
        if !s.indoors, past.count >= 5 {
            let rain = past.reduce(0) { $0 + $1.rain }, wet = past.filter { $0.rain >= 0.1 }.count, highs = past.compactMap(\.high)
            if rain >= 2.5 || wet >= 5 { out.formUnion(["wet", "humid"]) }; if rain < 0.4 { out.insert("dry") }
            if highs.filter({ $0 >= 88 }).count >= 4 { out.insert("hot") }; if past.compactMap(\.low).contains(where: { $0 <= 38 }) { out.insert("cold") }
        }
        let poured = g.entries.filter { $0.kind == .watered && ($0.plantingID == p.id || ($0.plantingID == nil && $0.spaceID == s.id)) && $0.day > d - 14 }.count
        if s.indoors { if poured >= 5 { out.insert("overwatered") }; if poured == 0 { out.insert("underwatered") } } else { if poured >= 9 { out.insert("overwatered") }; if poured == 0, out.contains("dry") { out.insert("underwatered") } }
        if d - p.outside <= 14 { out.insert("newlyPlanted") }; if s.kind == .pots || s.indoors { out.insert("pot") }
        if let q = p.plant, let sun = q.sun, s.sunHours < sun.least { out.insert("shade") }
        return out
    }
    static let because = ["wet": "It’s been wet", "humid": "The air’s been damp", "dry": "It’s been dry", "hot": "It’s been hot", "cold": "It’s been cold", "newlyPlanted": "It was planted recently", "overwatered": "It’s been watered often", "underwatered": "It hasn’t been watered lately", "shade": "The spot is short on sun", "pot": "It’s in a pot"]
    /// Likely causes, best first. Only what fits this plant and at least one thing someone saw.
    public static func rank(_ p: Plant, signs: Set<String>, places: Set<String> = [], conditions: Set<String> = [], lib: Library = .shared) -> [Guess] {
        guard !signs.isEmpty else { return [] }
        let all = lib.problems.filter { $0.affects(p) }.compactMap { q -> Guess? in
            let hit = q.signs.enumerated().filter { signs.contains($0.element) }; guard !hit.isEmpty else { return nil }
            var s = 0.0
            for h in hit { s += max(0.4, 1 - Double(h.offset) * 0.18) } // the most telling sign comes first
            s = s / Double(signs.count) * 3
            if q.signs.first.map({ signs.contains($0) }) ?? false { s += 0.7 }
            if !places.isEmpty {
                let all = q.place.contains("wholePlant") || q.place.contains("allLeaves")
                if !places.isDisjoint(with: q.place) { s += 1.3 } else { s += all ? 0.1 : -1.2 }
            }
            let fav = conditions.intersection(q.favors), damp = fav.contains("wet") && fav.contains("humid")
            s += min(1.2, Double(fav.count - (damp ? 1 : 0)) * 0.6) + 0.3 - Double(q.signs.count) * 0.03 // fewer signs means a closer match
            if !q.plants.contains("any"), !q.plants.contains("indoor") { s += 0.5 } // known on this very plant
            var why = [String](); why += fav.sorted().compactMap { because[$0] }
            return Guess(problem: q, score: s, sure: .could, reasons: Array(why.prefix(2)))
        }.sorted { ($1.score, $0.id) < ($0.score, $1.id) }
        guard let top = all.first else { return [] }
        let gap = top.score - (all.dropFirst().first?.score ?? 0)
        func sure(_ i: Int, _ s: Double) -> Guess.Sure {
            if i == 0 { return s > 4.6 && gap > 1.1 && all[0].problem.kind != "disease" ? .veryLikely : s > 3 ? .likely : .could }
            return s > top.score - 0.35 && s > 3 ? .likely : .could
        }
        return all.prefix(6).enumerated().map { i, g in var g = g; g.sure = sure(i, g.score); return g }
    }
}
