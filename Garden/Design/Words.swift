import SwiftUI
import GardenKit

extension Job {
    /// What the button says once the job is done.
    var did: String {
        switch kind {
        case .pick: "I picked some"
        case .water: "I watered"
        case .plant: "I planted them"
        case .sow, .sowInside: "I sowed them"
        case .moveOut: "They’re outside"
        case .sprouts: "Tell us what came up"
        case .look: "Check it now"
        case .missed: "See my choices"
        case .cover: "They’re covered"
        case .trip: "Get ready"
        case .over: "Yes, they’re done"
        case .care, .heat: "Done"
        }
    }
    var symbol: String {
        switch kind {
        case .pick: "basket"
        case .water: "drop.fill"
        case .plant, .sow, .sowInside, .moveOut: "arrow.down.to.line"
        case .cover: "thermometer.snowflake"
        case .heat: "sun.max.fill"
        case .sprouts, .look: "eye"
        case .missed: "clock.arrow.circlepath"
        case .trip: "suitcase"
        case .over: "checkmark"
        case .care: "scissors"
        }
    }
    var color: Color {
        switch kind {
        case .water, .cover: Ink.blue
        case .pick, .heat, .missed, .look: Ink.orange
        default: Ink.green
        }
    }
    /// True when the tick opens a question instead of finishing at once.
    var asks: Bool { [.pick, .sprouts, .look, .missed, .trip, .over].contains(kind) }
}

extension AppModel {
    func picture(_ j: Job) -> Picture {
        switch j.kind {
        case .cover: return .asset("frost")
        case .trip: return .asset("watering")
        default: break
        }
        if j.kind == .pick, let id = j.plantID { return .asset(id) }
        // No summer leaves on a winter day.
        if let c = climate, c.usualHigh(today) < 48, !j.plantings.contains(where: { garden.planting($0)?.plant?.indoor == true }), garden.space(j.spaceID)?.indoors != true { return .asset("winter") }
        if j.kind == .look, let t = garden.troubles.first(where: { $0.id == j.troubleID }), let p = t.checks.last?.photo { return Picture(p) }
        if let p = garden.planting(j.plantings.first), p.active { return garden.picture(p, on: today) }
        if let id = j.plantID { return .asset(id) }
        return .asset("watering")
    }
    func space(_ p: Planting) -> String { garden.space(p.spaceID)?.name ?? "" }
    /// "Ready to pick", "First ones in 12 days"
    func standing(_ p: Planting) -> (text: String, color: Color) {
        let c = climate(for: p)
        if garden.troubles.contains(where: { $0.plantingID == p.id && $0.closed == nil }) { return ("Keep an eye on it", Ink.orangeText) }
        let g = p.growth(on: today, c)
        if p.waiting { return p.planned < today ? ("Not planted yet", Ink.orangeText) : ("Plant \(Say.near(p.planned, from: today))", Ink.sub) }
        if g.stage == .ready { if let l = garden.lastPicked(p.id), today - l <= 1 { return (l == today ? "Picked today" : "Picked yesterday", Ink.sub) }; return ("Ready to pick", Ink.orangeText) }
        if p.active, let w = nextWater(p) { return (w, w.hasSuffix("today") ? Ink.blueText : Ink.sub) }
        if let h = g.harvest, h.from > today, p.plant?.kind != .flower { return ("\(Say.span(h.from - today)) to go", Ink.sub) }
        // Outside in the cold months nothing is really growing, even what comes back every year.
        if p.plant?.indoor != true, garden.space(p.spaceID)?.indoors != true, c.usualHigh(today) < 48, g.stage != .finished { return ("Resting until spring", Ink.sub) }
        return (g.stage.name(p.plant), Ink.sub)
    }
}

extension Timing {
    /// The answer to "is it a good time", in a few words, with its color.
    func say(_ d: Day) -> (text: String, color: Color) {
        switch self {
        case .now(let w, _) where w.allYear: return ("Good all year", Ink.greenText)
        case .now(_, let left):
            if left == 0 { return ("Last day today", Ink.orangeText) }
            if left <= 14 { return ("\(Say.span(left)) left", Ink.orangeText) }
            return ("Good time now", Ink.greenText)
        case .late(_, let u): return ("Still OK until \(Say.short(u))", Ink.orangeText)
        case .soon(let w, _): return ("From \(Say.near(w.from, from: d))", Ink.blueText)
        case .later(let w, _): return ("\(w.from.year > d.year ? "Next " : "")\(Say.month(w.from))", Ink.sub)
        case .anytime: return ("Any time", Ink.greenText)
        case .unknown: return ("No planting dates here yet", Ink.sub)
        }
    }
}
extension Way {
    func verb(_ p: Plant) -> String {
        switch self {
        case .plant: "Plant \(p.plantWord.map { $0.hasSuffix("s") ? $0 : $0 + "s" } ?? "small plants")"
        case .seedOutdoors: "Sow seeds outside"
        case .seedIndoors: "Start seeds inside"
        }
    }
}
extension String { var small: String { prefix(1).lowercased() + dropFirst() } }
extension Say {
    static func words(_ n: Int) -> String { let w = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine"]; return w.indices.contains(n) ? w[n] : "\(n)" }
}
