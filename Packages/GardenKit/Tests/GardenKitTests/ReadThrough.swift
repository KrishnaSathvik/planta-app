import Testing
@testable import GardenKit

/// Prints what the screens say, so the words can be read without a phone.
@Test func readThrough() {
    let d = Example.summer, g = Example.garden(d), w = Example.weather(d), c = g.climate!
    func p(_ s: String) { print("SAY \(s)") }
    p("== today"); for j in Jobs.on(d, g, w) { p("\(j.title) | \(j.why)") }
    p("== ahead"); for (x, j) in Jobs.ahead(d, days: 7, g, w) { for k in j { p("\(Say.near(x, from: d)): \(k.title) | \(k.why)") } }
    p("== now"); for k in Picks.now(c, on: d, spaces: g.here, likes: g.settings.likes) { p("\(k.plant.name) \(k.timing.window.map { Say.range($0.from, $0.to) } ?? "") \(k.harvest.map { Say.about($0.from) } ?? "")") }
    p("== soon"); for k in Picks.soon(c, on: d, spaces: g.here, within: 120) { p("\(k.plant.name) \(k.timing.window.map { Say.range($0.from, $0.to) } ?? "")") }
    p("== missed"); for o in Recovery.options(g.planting(Example.broccoli)!, g, on: d) { p("\(o.title) | \(o.say) | \(o.harvest.map { Say.range($0.from, $0.to) } ?? "") | \(o.verdict)") }
    p("== trip"); let t = TripPlan.make(g.trips[0], g, w, today: d); for i in t.before { p("\(i.title) | \(i.why)") }; for v in t.visits { p("\(Say.full(v.day)): \(v.tasks.joined(separator: "; "))") }
    p("== shopping"); for i in Shopping.list(g, on: d) { p("\(i.group): \(i.name), \(i.amount) | \(i.why)") }
    p("== answers"); for q in Ask.ideas + ["Can I grow okra?", "Why are my tomatoes splitting?", "When do I pick peppers?", "What can I plant after cucumbers?", "Is it too late for broccoli?"] { let a = Ask.answer(q, g, w, on: d); p("\(q) -> \(a.text) || \(a.more ?? "") || \(a.actName ?? "")") }
    p("== plan"); var n = g; n.plantings = []; n.entries = []; let k = Plan.make(["tomato", "basil", "carrot", "leaf-lettuce", "cucumber"], n, spaces: n.here, on: d); for r in k.rows { p("\(r.planting.count) \(r.plant.many) \(r.planting.way) \(Say.short(r.planting.planned)) in \(n.space(r.planting.spaceID)!.name) \(r.harvest.map { Say.about($0.from) } ?? "")") }; for l in k.left { p("left \(l.plant.name): \(l.why)") }
    let f = Day(2027, 10, 14), gf = Example.garden(f), wf = Example.weather(f, frost: true)
    p("== frost day"); for j in Jobs.on(f, gf, wf) { p("\(j.title) | \(j.why)") }
    let x = Day(2027, 12, 30), gx = Example.garden(x); p("== winter"); for j in Jobs.on(x, gx, Example.weather(x, frost: true)) { p("\(j.title) | \(j.why)") }
    let q = Day(2027, 7, 30), gq = Example.garden(q); p("== two days on"); for j in Jobs.on(q, gq, Example.weather(q)) { p("\(j.title) | \(j.why)") }
}
