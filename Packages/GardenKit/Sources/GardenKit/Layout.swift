import Foundation

public enum Layout {
    /// Spots for a number of plants: one circle each, or one-foot patches for small crops sown close together.
    static func pieces(_ p: Plant, _ count: Int) -> [(r: Double, n: Int)] {
        let sp = p.spacing ?? 12
        if sp >= 8 { return Array(repeating: (sp / 2, 1), count: count) }
        let per = max(1, Int((12 / sp) * (12 / max(sp, min(12, p.rowSpacing.map { $0 > 14 ? 6 : max(sp, 3) } ?? sp))))), full = count / per, rest = count % per
        return Array(repeating: (6.0, per), count: full) + (rest > 0 ? [(6.0, rest)] : [])
    }
    /// How many of a small crop a one-foot patch holds.
    public static func perPatch(_ p: Plant) -> Int { (p.spacing ?? 12) >= 8 ? 1 : pieces(p, 999).first!.n }
    static func clear(_ a: Spot, _ others: [Spot]) -> Bool { !others.contains { let need = (a.r + $0.r) * 0.96; return ($0.x - a.x) * ($0.x - a.x) + ($0.y - a.y) * ($0.y - a.y) < need * need } }

    /// Finds room. Tall plants go to the north end (top) so they don't shade the rest. Nil when it doesn't all fit.
    public static func place(_ p: Plant, count: Int, in s: Space, around taken: [Spot]) -> [Spot]? {
        var out: [Spot] = []; let all = pieces(p, count), tall = (p.height ?? 0) >= 48
        for piece in all { guard let spot = find(piece.r, s, taken + out, fromSouth: !tall && (p.height ?? 0) < 20) else { return nil }; var k = spot; k.n = piece.n; out.append(k) }
        return out
    }
    static func find(_ r: Double, _ s: Space, _ taken: [Spot], fromSouth: Bool) -> Spot? {
        guard s.width >= r * 2 - 0.5, s.length >= r * 2 - 0.5 else { return nil }
        let step = 1.5, ys = Array(stride(from: r, through: s.length - r + 0.01, by: step)), xs = Array(stride(from: r, through: s.width - r + 0.01, by: step))
        for y in fromSouth ? ys.reversed() : ys { for x in xs { let k = Spot(x: x, y: y, r: r); if clear(k, taken) { return k } } }
        return nil
    }
    /// How many more of a plant fit on a day.
    public static func room(for p: Plant, in s: Space, _ g: Garden, from a: Day, to b: Day) -> Int {
        guard s.kind == .bed || s.kind == .ground else { return max(0, s.pots - g.inSpace(s.id).filter { $0.outside <= b }.reduce(0) { $0 + $1.count }) }
        var taken = spots(g, s, from: a, to: b), n = 0; let r = (p.spacing ?? 12) >= 8 ? (p.spacing ?? 12) / 2 : 6, tall = (p.height ?? 0) >= 48
        while n < 60, let k = find(r, s, taken, fromSouth: !tall) { taken.append(k); n += 1 }
        return n * perPatch(p)
    }
    /// Spots in use at any time between two days.
    public static func spots(_ g: Garden, _ s: Space, from a: Day, to b: Day, except: UUID? = nil) -> [Spot] {
        guard let c = g.climate else { return [] }
        return g.plantings.filter { $0.spaceID == s.id && $0.id != except && $0.outside <= b && $0.leaves(c) >= a }.flatMap(\.spots)
    }
    /// Part of a bed that's in use on a day.
    public static func used(_ g: Garden, _ s: Space, on d: Day, planned: Bool = true) -> Double {
        let area = s.width * s.length; guard area > 0 else { return 0 }
        var h = g; if !planned { h.plantings.removeAll { $0.started == nil } }
        return min(1, spots(h, s, from: d, to: d).reduce(0) { $0 + 4 * $1.r * $1.r } / area)
    }
}

/// A plan for a space, made from what someone wants to eat.
public struct Plan: Hashable, Sendable {
    public struct Row: Hashable, Sendable, Identifiable { public var plant: Plant, planting: Planting, window: PlantingWindow?, harvest: Harvest?; public var id: UUID { planting.id } }
    public var rows: [Row], left: [Left]
    /// Something that isn't in the plan, and why.
    public struct Left: Hashable, Sendable, Identifiable { public enum Reason: Hashable, Sendable { case spot, dates, room }
        public var plant: Plant, reason: Reason, why: String; public var id: String { plant.id } }

    /// How many of each to grow for a small household, before looking at the room there is.
    static let usual: [String: Int] = ["tomato": 2, "cherry-tomato": 1, "bell-pepper": 3, "hot-pepper": 2, "cucumber": 2, "zucchini": 1, "bush-beans": 32, "peas": 36, "leaf-lettuce": 6, "spinach": 18, "kale": 3, "broccoli": 4, "cabbage": 2, "carrot": 48, "radish": 24, "beet": 32, "onion": 18, "garlic": 18, "potato": 4, "sweet-potato": 4, "corn": 16, "eggplant": 2, "okra": 4, "pumpkin": 1, "watermelon": 1, "basil": 3, "cilantro": 9, "parsley": 2, "mint": 1, "rosemary": 1, "thyme": 1, "chives": 4, "dill": 2, "curry-leaf": 1, "strawberry": 6, "blueberry": 1, "raspberry": 2]
    public static func count(_ p: Plant, in s: Space) -> Int {
        if s.indoors { return 1 }
        guard s.kind == .pots else { return usual[p.id] ?? (p.kind == .flower ? 4 : 1) }
        let sp = p.spacing ?? 12
        return sp < 8 ? max(1, Int(72 / (sp * sp))) : 1
    }

    public static func make(_ wants: [String], _ g: Garden, spaces: [Space], on d: Day, lib: Library = .shared) -> Plan {
        guard let c = g.climate else { return Plan(rows: [], left: []) }
        var rows: [Row] = [], left: [Left] = [], g = g
        let ps = wants.compactMap { lib[$0] }
        // Big plants first, then small ones into the gaps.
        for p in ps.sorted(by: { ($1.spacing ?? 0) < ($0.spacing ?? 0) }) {
            let fits = spaces.map { ($0, p.fit($0)) }; func far(_ s: Space) -> Int { s.kind == .bed || s.kind == .ground ? 0 : 1 }
            let good: [Space] = fits.filter { $0.1.works }.map(\.0).sorted { far($0) < far($1) }
            guard !good.isEmpty else { if case .no(let why)? = fits.first?.1 { left.append(.init(plant: p, reason: .spot, why: why)) } else { left.append(.init(plant: p, reason: .spot, why: "There’s no spot for it yet.")) }; continue }
            if p.indoor { let q = Planting(plantID: p.id, spaceID: good[0].id, count: 1, way: .plant, planned: d); g.plantings.append(q); rows.append(.init(plant: p, planting: q, window: nil, harvest: nil)); continue }
            let inside = good.first(where: \.indoors), outside = good.contains { !$0.indoors } ? best(p, c, on: d) : nil
            // A pot on the windowsill can start any day.
            func potted(_ s: Space) { var q = Planting(plantID: p.id, spaceID: s.id, count: 1, way: p.ways.contains(.plant) ? .plant : p.ways.first ?? .plant, planned: d); if q.way != .plant { q.seedsSown = 6 }; g.plantings.append(q); rows.append(.init(plant: p, planting: q, window: nil, harvest: q.expected(.indoors))) }
            guard let w = outside else { if let inside { potted(inside) } else { left.append(.init(plant: p, reason: .dates, why: "We couldn’t find published planting dates for it here.")) }; continue }
            let start = max(d, w.from); var done = false
            for s in good where !s.indoors {
                var n = count(p, in: s); let probe = Planting(plantID: p.id, spaceID: s.id, count: n, way: w.way, planned: start), a = probe.outside, b = probe.leaves(c)
                while n > 0, !done {
                    if s.kind == .bed || s.kind == .ground {
                        if let k = Layout.place(p, count: n, in: s, around: Layout.spots(g, s, from: a, to: b)) { let q = Planting(plantID: p.id, spaceID: s.id, count: n, spots: k, way: w.way, planned: start); g.plantings.append(q); rows.append(.init(plant: p, planting: q, window: w, harvest: q.expected(c))); done = true } else { n = n > Layout.perPatch(p) ? max(Layout.perPatch(p), n * 2 / 3 == n ? n - 1 : n * 2 / 3) : 0 }
                    } else if Layout.room(for: p, in: s, g, from: a, to: b) >= 1 { var q = Planting(plantID: p.id, spaceID: s.id, count: 1, way: w.way, planned: start); if (p.spacing ?? 12) < 8 { q.seedsSown = n }; g.plantings.append(q); rows.append(.init(plant: p, planting: q, window: w, harvest: q.expected(c))); done = true } else { n = 0 }
                }
                if done { break }
            }
            if !done { if let inside { potted(inside) } else { left.append(.init(plant: p, reason: .room, why: "There isn’t room for it as well.")) } }
        }
        return Plan(rows: rows.sorted { $0.planting.planned < $1.planting.planned }, left: left)
    }
    /// The next good window, in the easiest way.
    public static func best(_ p: Plant, _ c: Climate, on d: Day) -> PlantingWindow? {
        let easy = p.ways.filter { $0 != .seedIndoors }, t = p.timing(c, on: d, ways: easy.isEmpty ? nil : easy); if let w = t.window { return w }; return p.timing(c, on: d).window
    }
}

public struct Food: Identifiable, Hashable, Sendable {
    public var id: String, name: String, say: String, plants: [String]
    /// Gardens built around what people cook.
    public static let all = [
        Food(id: "salsa", name: "Salsa garden", say: "Tomatoes, peppers, onion and cilantro.", plants: ["tomato", "hot-pepper", "bell-pepper", "onion", "cilantro"]),
        Food(id: "indian", name: "Indian kitchen", say: "For curries, dals and chutneys.", plants: ["eggplant", "hot-pepper", "okra", "tomato", "cilantro", "mint", "curry-leaf"]),
        Food(id: "pizza", name: "Pizza garden", say: "Everything but the cheese.", plants: ["tomato", "basil", "bell-pepper", "spinach", "onion"]),
        Food(id: "salad", name: "Salad bowl", say: "Quick crops you can pick all spring and fall.", plants: ["leaf-lettuce", "spinach", "radish", "carrot", "cherry-tomato", "cucumber"]),
        Food(id: "mediterranean", name: "Mediterranean table", say: "Sun lovers and woody herbs.", plants: ["tomato", "eggplant", "zucchini", "basil", "parsley", "thyme", "rosemary"]),
        Food(id: "stirfry", name: "Stir-fry garden", say: "Greens, beans and a little heat.", plants: ["broccoli", "bush-beans", "bell-pepper", "hot-pepper", "cabbage", "garlic"]),
        Food(id: "kids", name: "Snacks for kids", say: "Easy to grow and good straight off the plant.", plants: ["cherry-tomato", "strawberry", "peas", "carrot", "sunflower"]),
        Food(id: "tea", name: "Herbs by the door", say: "Snip what you need, all season.", plants: ["mint", "chives", "parsley", "thyme", "basil", "dill"]),
        Food(id: "bees", name: "Bees and butterflies", say: "Flowers that bring them in and help your vegetables.", plants: ["coneflower", "zinnia", "sunflower", "lavender", "marigold", "nasturtium"]),
    ]
}

public struct ShoppingItem: Identifiable, Hashable, Sendable { public var id: String, group: String, name: String, amount: String, why: String }
public enum Shopping {
    /// What the waiting plantings need, minus the seeds someone already has.
    public static func list(_ g: Garden, on d: Day) -> [ShoppingItem] {
        var out: [ShoppingItem] = []; let wait = g.current.filter(\.waiting)
        for p in wait { guard let q = p.plant else { continue }
            // Once seeds would be too late, small plants are the thing to buy.
            var way = p.way; if way != .plant, p.planned < d, let c = g.climate, q.ways.contains(.plant), !q.timing(c, on: d, ways: q.ways.filter { $0 != .plant }).isNow, q.timing(c, on: d, ways: [.plant]).isNow { way = .plant }
            if way == .plant { out.append(.init(id: "p-\(p.id)", group: "Plants", name: q.indoor ? q.name : "\(q.name) \(q.plantWord == "small plant" ? "plants" : q.plantWord ?? "plants")", amount: "\(p.count)", why: "Plant \(Say.near(max(p.planned, d), from: d))")) }
            else if let s = g.seeds.first(where: { $0.plantID == q.id && $0.amount != "Empty" }) { if case .old = s.age(in: d.year) { out.append(.init(id: "s-\(q.id)", group: "Seeds", name: "\(q.name) seeds", amount: "1 packet", why: "Yours are from \(s.year) and may not sprout well")) } }
            else if !out.contains(where: { $0.id == "s-\(q.id)" }) { out.append(.init(id: "s-\(q.id)", group: "Seeds", name: "\(q.name) seeds", amount: "1 packet", why: p.planned < d ? "On your plan since \(Say.short(p.planned))" : "Sow \(Say.near(p.planned, from: d))")) }
        }
        for s in g.here where s.soil > 0 && g.inSpace(s.id).allSatisfy(\.waiting) && !g.entries.contains(where: { $0.spaceID == s.id }) && !g.inSpace(s.id).isEmpty {
            out.append(.init(id: "soil-\(s.id)", group: "Soil", name: s.kind == .pots ? "Potting mix" : "Soil mix for the \(s.name.lowercased())", amount: "\(Say.number(s.soil.rounded(.up))) cubic feet", why: "\(Int((s.soil / 1.5).rounded(.up))) bags of 1.5 cubic feet to fill it")) }
        let tall = wait.filter { $0.plant?.care.contains { $0.id.contains("stake") || $0.id.contains("support") || $0.id.contains("trellis") } ?? false }.reduce(0) { $0 + $1.count }
        if tall > 0 { out.append(.init(id: "stakes", group: "Supports", name: "Stakes or cages", amount: "\(tall)", why: "For \(Say.list(Array(Set(wait.filter { $0.plant?.care.contains { $0.id.contains("stake") || $0.id.contains("support") || $0.id.contains("trellis") } ?? false }.compactMap { $0.plant?.many })).sorted()))")) }
        return out
    }
}
