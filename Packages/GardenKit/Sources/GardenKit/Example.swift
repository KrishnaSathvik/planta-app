import Foundation

/// A made-up garden to look around in, and for pictures. It never mixes with someone's own garden.
public enum Example {
    public static let summer = Day(2027, 7, 28)
    static func id(_ n: Int) -> UUID { UUID(uuidString: "00000000-0000-4000-8000-" + String(repeating: "0", count: 12 - String(n).count) + "\(n)")! }
    public static let bed = id(1), pots = id(2), sill = id(3)
    public static let tomato = id(11), pepper = id(12), cucumber = id(13), basil = id(14), marigold = id(15), cherry = id(16), strawberry = id(17), mint = id(18), snake = id(19), pothos = id(20), broccoli = id(21), carrot = id(22), beans = id(23)
    public static let trouble = id(40)

    public static func garden(_ d: Day = summer) -> Garden {
        let y = d.year; var g = Garden(); g.example = true
        func D(_ m: Int, _ k: Int, _ dy: Int = 0) -> Day { Day(y + dy, m, k) }
        let c = Climate.at(lat: 38.577, lon: -92.174, state: "MO", county: "Cole")
        var place = Place(name: "Home", city: "Jefferson City", state: "MO", county: "Cole", lat: 38.577, lon: -92.174, climate: c); place.id = id(9); g.places = [place]; g.placeID = place.id
        var b = Space(id: bed, placeID: place.id, name: "Raised bed", kind: .bed); b.width = 48; b.length = 96; b.depth = 12; b.sunHours = 8
        var p = Space(id: pots, placeID: place.id, name: "Patio pots", kind: .pots); p.pots = 6; p.potGallons = 5; p.sunHours = 7
        let s = Space(id: sill, placeID: place.id, name: "Living room", kind: .room); g.spaces = [b, p, s]
        g.settings.likes = ["tomato", "cucumber", "basil", "carrot", "strawberry"]; g.settings.saved = ["raspberry", "garlic", "sweet-potato"]; g.settings.pets = true
        g.settings.prices = ["tomato": 2.49, "cherry-tomato": 4.99, "cucumber": 1.79, "bell-pepper": 2.99, "strawberry": 3.99, "leaf-lettuce": 3.49, "peas": 4.49, "radish": 2.29, "bush-beans": 2.99]
        func add(_ i: UUID, _ plant: String, _ v: String?, _ vd: Int?, _ space: UUID, _ n: Int, _ way: Way, _ day: Day, _ spots: [Spot], started: Bool = true, edit: (inout Planting) -> Void = { _ in }) {
            var q = Planting(id: i, plantID: plant, variety: v, varietyDays: vd, spaceID: space, count: n, spots: spots, way: way, planned: day, started: started ? day : nil); edit(&q); g.plantings.append(q) }
        add(cucumber, "cucumber", "Marketmore", 58, bed, 3, .seedOutdoors, D(5, 14), [9, 24, 39].map { Spot(x: $0, y: 8, r: 7.5) }) { $0.sprouted = D(5, 22); $0.seedsSown = 6; $0.sproutedCount = 5; $0.flowering = D(6, 24) }
        add(tomato, "tomato", "Celebrity", 70, bed, 2, .plant, D(5, 12), [Spot(x: 12, y: 29, r: 12), Spot(x: 36, y: 29, r: 12)]) { $0.flowering = D(6, 12) }
        add(pepper, "bell-pepper", "California Wonder", 75, bed, 3, .plant, D(5, 18), [Spot(x: 9, y: 50, r: 8), Spot(x: 24, y: 50, r: 8), Spot(x: 39, y: 50, r: 8)]) { $0.flowering = D(6, 28) }
        add(basil, "basil", nil, nil, bed, 2, .plant, D(5, 20), [Spot(x: 7, y: 65, r: 6), Spot(x: 41, y: 65, r: 6)])
        add(marigold, "marigold", nil, nil, bed, 2, .plant, D(5, 20), [Spot(x: 6.5, y: 77, r: 6), Spot(x: 41.5, y: 77, r: 6)])
        add(cherry, "cherry-tomato", "Sungold", 57, pots, 1, .plant, D(5, 12), []) { $0.flowering = D(6, 5) }
        add(strawberry, "strawberry", "Albion", nil, pots, 2, .plant, D(4, 10), []) { $0.flowering = D(5, 25) }
        add(mint, "mint", nil, nil, pots, 1, .plant, D(4, 24), [])
        add(snake, "snake-plant", nil, nil, sill, 1, .plant, D(2, 6, -1), [])
        add(pothos, "pothos", nil, nil, sill, 1, .plant, D(9, 12, -1), [])
        // Meant to start in June, and slipped.
        add(broccoli, "broccoli", nil, nil, bed, 2, .seedIndoors, D(6, 18), [Spot(x: 16, y: 87.5, r: 8), Spot(x: 32, y: 87.5, r: 8)], started: false)
        add(carrot, "carrot", "Danvers", 75, bed, 32, .seedOutdoors, D(7, 26), [Spot(x: 18.5, y: 67, r: 6, n: 16), Spot(x: 29.5, y: 67, r: 6, n: 16)], started: false)
        // Spring crops that are done, and last year.
        add(id(24), "leaf-lettuce", "Black Seeded Simpson", 46, bed, 8, .seedOutdoors, D(3, 20), [Spot(x: 12, y: 86, r: 6), Spot(x: 24, y: 86, r: 6), Spot(x: 36, y: 86, r: 6)]) { $0.sprouted = D(3, 29); $0.ended = D(6, 8); $0.ending = .harvested }
        add(id(25), "peas", "Sugar Ann", 56, bed, 36, .seedOutdoors, D(3, 18), [Spot(x: 8, y: 74, r: 6, n: 12), Spot(x: 20, y: 74, r: 6, n: 12), Spot(x: 32, y: 74, r: 6, n: 12)]) { $0.sprouted = D(3, 30); $0.seedsSown = 40; $0.sproutedCount = 34; $0.ended = D(6, 12); $0.ending = .harvested }
        add(id(26), "radish", "Cherry Belle", 24, bed, 24, .seedOutdoors, D(3, 28), [Spot(x: 42, y: 60, r: 6, n: 24)]) { $0.sprouted = D(4, 3); $0.seedsSown = 30; $0.sproutedCount = 27; $0.ended = D(5, 2); $0.ending = .harvested }
        add(id(27), "tomato", "Early Girl", 57, bed, 2, .plant, D(5, 16, -1), []) { $0.ended = D(10, 20, -1); $0.ending = .harvested }
        add(id(28), "bush-beans", "Provider", 50, bed, 32, .seedOutdoors, D(5, 10, -1), []) { $0.ended = D(8, 2, -1); $0.ending = .harvested }
        add(id(29), "zucchini", nil, nil, bed, 1, .plant, D(5, 20, -1), []) { $0.ended = D(7, 18, -1); $0.ending = .died }

        var es: [Entry] = []; func note(_ k: EntryKind, _ day: Day, _ p: UUID?, _ sp: UUID? = nil, _ a: Double? = nil, _ n: Int? = nil, _ t: String? = nil, _ photo: String? = nil, task: String? = nil) { if day <= d { es.append(Entry(id: id(1000 + es.count), day: day, kind: k, plantingID: p, spaceID: sp ?? g.planting(p)?.spaceID, plantID: g.planting(p)?.plantID, amount: a, pieces: n, text: t, photo: photo.map { "asset:\($0)" }, task: task)) } }
        note(.photo, D(5, 12), tomato, nil, nil, nil, "Planting day. They look tiny.", "tomato-seedling"); note(.photo, D(6, 2), tomato, nil, nil, nil, nil, "tomato-young"); note(.flowered, D(6, 12), tomato, nil, nil, nil, "First flower", "tomato-flower"); note(.photo, D(7, 3), tomato, nil, nil, nil, "So many green ones", "tomato-green"); note(.photo, D(7, 25), tomato, nil, nil, nil, "Turning red at last", "tomato-ripe")
        for (m, k, h) in [(5, 12, 7.0), (5, 26, 13), (6, 9, 24), (6, 23, 37), (7, 7, 48), (7, 21, 56)] { note(.height, D(m, k), tomato, nil, h) }
        note(.photo, D(5, 18), pepper, nil, nil, nil, nil, "bell-pepper-young"); note(.flowered, D(6, 28), pepper, nil, nil, nil, "Little white flowers", "bell-pepper-flower"); note(.photo, D(7, 20), pepper, nil, nil, nil, nil, "bell-pepper")
        note(.sprouted, D(5, 22), cucumber, nil, nil, nil, "5 of 6 came up", "cucumber-seedling"); note(.flowered, D(6, 24), cucumber, nil, nil, nil, nil, "cucumber-flower"); note(.photo, D(7, 12), cucumber, nil, nil, nil, nil, "cucumber")
        note(.photo, D(7, 14), basil, nil, nil, nil, "Pesto again", "basil"); note(.photo, D(5, 30), strawberry, nil, nil, nil, "First berries!", "strawberry"); note(.photo, D(5, 24), id(24), nil, nil, nil, "Best salad all year", "leaf-lettuce"); note(.photo, D(7, 16), marigold, nil, nil, nil, nil, "marigold")
        note(.photo, D(7, 10), cherry, nil, nil, nil, "Kids ate them all", "cherry-tomato")
        note(.problem, D(7, 21), tomato, nil, nil, nil, "Spots on the low leaves", "spotted-leaf"); note(.cared, D(7, 21), tomato, nil, nil, nil, "Cut off the spotted leaves"); note(.better, D(7, 28) - 0, tomato, nil, nil, nil, nil)
        es.removeAll { $0.kind == .better }
        for (m, k, l) in [(5, 6, 0.4), (5, 13, 0.7), (5, 20, 0.9), (5, 28, 0.8), (6, 4, 0.5)] { note(.picked, D(m, k), id(24), nil, l) }
        for (m, k, l) in [(5, 24, 0.5), (5, 30, 0.9), (6, 6, 0.6)] { note(.picked, D(m, k), id(25), nil, l) }
        note(.picked, D(4, 26), id(26), nil, 0.6); for (m, k, l) in [(5, 30, 0.4), (6, 6, 0.7), (6, 13, 0.6), (6, 27, 0.3), (7, 18, 0.4)] { note(.picked, D(m, k), strawberry, nil, l) }
        for (m, k, l) in [(7, 8, 0.4), (7, 12, 0.6), (7, 17, 0.9), (7, 22, 1.1), (7, 26, 0.8)] { note(.picked, D(m, k), cherry, nil, l) }; for (m, k, l) in [(7, 11, 0.8), (7, 15, 1.4), (7, 19, 1.9), (7, 23, 2.2), (7, 27, 1.6)] { note(.picked, D(m, k), cucumber, nil, l) }
        note(.picked, D(7, 24), tomato, nil, 1.3)
        for i in stride(from: 0, to: 70, by: 5) { note(.watered, D(5, 15) + i, nil, bed, 0.6) }; note(.watered, D(7, 24), nil, bed, 0.4)
        for i in stride(from: 0, to: 58, by: 2) { note(.watered, D(6, 1) + i, nil, pots) }; note(.watered, D(7, 27), nil, pots)
        for i in stride(from: 0, to: 170, by: 14) { note(.watered, D(2, 2) + i, nil, sill) }; note(.watered, D(7, 22), nil, sill)
        note(.cared, D(5, 26), tomato, nil, nil, nil, "Tied to the stake", task: "stake"); note(.cared, D(6, 20), tomato, nil, nil, nil, "Tied to the stake", task: "stake"); note(.cared, D(7, 24), tomato, nil, nil, nil, "Tied to the stake", task: "stake"); note(.cared, D(6, 4), tomato, nil, nil, nil, "Straw down", task: "mulch"); note(.fed, D(6, 24), tomato, nil, nil, nil, "Plant food", task: "feed")
        for q in g.plantings where q.active && q.id != tomato { for k in q.plant?.care ?? [] { note(.cared, d - 3, q.id, nil, nil, nil, k.title, task: k.id) } }
        note(.note, D(7, 4), nil, bed, nil, nil, "Neighbor’s cat sleeps under the peppers. Moving on.")
        for (m, k, l) in [(7, 20, 2.0), (8, 3, 4.5), (8, 20, 6.0), (9, 8, 3.8), (9, 30, 2.1)] { es.append(Entry(id: id(1000 + es.count), day: D(m, k, -1), kind: .picked, plantingID: id(27), spaceID: bed, plantID: "tomato", amount: l)) }
        for (m, k, l) in [(7, 1, 1.2), (7, 10, 1.6), (7, 21, 0.9)] { es.append(Entry(id: id(1000 + es.count), day: D(m, k, -1), kind: .picked, plantingID: id(28), spaceID: bed, plantID: "bush-beans", amount: l)) }
        // Later in the year the example has moved on too.
        if d > D(8, 5) {
            for i in stride(from: 0, to: min(d, D(10, 20)) - D(7, 29), by: 5) { note(.watered, D(7, 29) + i, nil, bed, 0.6) }
            for i in stride(from: 0, to: min(d, D(10, 26)) - D(7, 29), by: 2) { note(.watered, D(7, 29) + i, nil, pots) }
            for i in stride(from: 0, to: d - D(8, 1), by: 12) { note(.watered, D(8, 1) + i, nil, sill) }
            for (p, m, k, l) in [(tomato, 8, 2, 2.4), (tomato, 8, 10, 3.6), (tomato, 8, 22, 4.1), (tomato, 9, 6, 3.0), (tomato, 9, 24, 1.9), (tomato, 10, 11, 1.2), (cherry, 8, 6, 1.5), (cherry, 8, 20, 1.8), (cherry, 9, 12, 1.1), (cherry, 10, 12, 0.5), (cucumber, 8, 3, 2.0), (cucumber, 8, 14, 1.2), (pepper, 8, 15, 1.4), (pepper, 9, 8, 1.9), (pepper, 10, 12, 1.6)] { note(.picked, D(m, k), p, nil, l) }
            for i in g.plantings.indices { switch g.plantings[i].id {
                case carrot: g.plantings[i].started = D(7, 28); g.plantings[i].sprouted = D(8, 10); if d > D(11, 5) { g.plantings[i].ended = D(11, 5); g.plantings[i].ending = .harvested }
                case cucumber: if d > D(8, 28) { g.plantings[i].ended = D(8, 28); g.plantings[i].ending = .harvested }
                case tomato, pepper, cherry, basil, marigold: if d > D(10, 28) { g.plantings[i].ended = D(10, 28); g.plantings[i].ending = .harvested }
                default: break } }
            g.plantings.removeAll { $0.id == broccoli }
        }
        g.entries = es
        var t = Trouble(plantingID: tomato, problemID: "septoria", signs: ["spots", "yellow"], started: D(7, 21), photo: "asset:spotted-leaf", next: D(7, 28)); t.id = trouble; t.done = [0, 1]; g.troubles = d >= D(7, 21) && d < D(9, 1) ? [t] : []
        func seed(_ p: String, _ v: String, _ co: String, _ yr: Int, _ amt: String, _ sown: Int? = nil, _ came: Int? = nil) { var k = SeedPacket(plantID: p, name: Library.shared[p]!.name, variety: v, company: co, year: yr); k.id = id(200 + g.seeds.count); k.amount = amt; k.sown = sown; k.came = came; g.seeds.append(k) }
        seed("carrot", "Danvers", "Seed Savers Exchange", y, "Full"); seed("leaf-lettuce", "Black Seeded Simpson", "Botanical Interests", y, "Half", 24, 21); seed("spinach", "Bloomsdale", "Ferry-Morse", y - 1, "Half"); seed("radish", "Cherry Belle", "Burpee", y, "Half", 30, 27); seed("cucumber", "Marketmore", "High Mowing", y - 2, "A few", 6, 5); seed("onion", "Walla Walla", "Territorial Seed", y - 2, "Half"); seed("sunflower", "Autumn Beauty", "Botanical Interests", y - 1, "Full")
        for (m, k, w, gr, a) in [(2, 20, "Seeds", "Seeds", 14.6), (3, 6, "Compost, 6 bags", "Soil", 33.0), (4, 10, "Strawberry plants", "Plants", 12.0), (5, 11, "Tomato, pepper and herb plants", "Plants", 31.5), (5, 13, "Stakes and twine", "Tools", 11.2), (6, 3, "Straw", "Soil", 8.0)] as [(Int, Int, String, String, Double)] where D(m, k) <= d { g.expenses.append(Expense(day: D(m, k), what: w, group: gr, dollars: a)) }
        var trip = Trip(leave: D(8, 7), back: D(8, 14), helper: "Maya"); trip.id = id(50); g.trips = d <= trip.back ? [trip] : []
        return g
    }
    /// Made-up weather that goes with the example. Rain comes tonight.
    /// Someone's own garden right after they accepted their first plan. For tests and pictures.
    public static func firstDay(_ d: Day = summer) -> Garden {
        var g = Garden(); g.places = garden(d).places; g.placeID = g.places[0].id
        var a = Space(id: id(60), placeID: g.places[0].id, name: "Raised bed", kind: .bed), b = Space(id: id(61), placeID: g.places[0].id, name: "Pots", kind: .pots)
        a.width = 48; a.length = 96; a.sunHours = 8; b.pots = 4; b.potGallons = 5; b.sunHours = 8; g.spaces = [a, b]
        let likes = ["tomato", "basil", "carrot", "leaf-lettuce", "cucumber"]; g.settings.likes = Set(likes)
        g.plantings = Plan.make(likes, g, spaces: g.spaces, on: d).rows.map(\.planting); return g
    }
    public static func weather(_ d: Day = summer, frost: Bool = false, now: Date = .now) -> Weather {
        var days: [WeatherDay] = []
        if frost {
            let hi: [Double] = [55, 49, 52, 58, 61, 63, 64, 61], lo: [Double] = [31, 34, 40, 43, 45, 46, 44, 41]
            for i in 0..<14 { days.append(WeatherDay(day: d - 14 + i, high: 68 - Double(i % 5), low: 47 - Double(i % 4), rain: i == 6 ? 0.8 : i == 10 ? 0.3 : 0, chance: 0, seen: true)) }
            for i in 0..<8 { days.append(WeatherDay(day: d + i, high: hi[i], low: lo[i], rain: 0, chance: 0.05, wind: 9, seen: false)) }
            return Weather(days: days, temperature: 54, updated: now)
        }
        if d.month >= 12 || d.month <= 2 {
            let hi: [Double] = [41, 38, 35, 39, 44, 46, 42, 40], lo: [Double] = [24, 21, 19, 22, 27, 29, 26, 23]
            for i in 0..<14 { days.append(WeatherDay(day: d - 14 + i, high: 42 - Double(i % 5), low: 25 - Double(i % 4), rain: i == 4 ? 0.4 : i == 9 ? 0.2 : 0, chance: 0, seen: true)) }
            for i in 0..<8 { days.append(WeatherDay(day: d + i, high: hi[i], low: lo[i], rain: i == 5 ? 0.3 : 0, chance: i == 5 ? 0.6 : 0.1, wind: 10, seen: false)) }
            return Weather(days: days, temperature: 36, updated: now)
        }
        let past: [Double] = [0, 0.5, 0, 0, 0.9, 0.2, 0, 0.6, 0, 0.1, 0, 0, 0, 0], hi: [Double] = [88, 84, 83, 86, 87, 90, 91, 88], lo: [Double] = [71, 68, 65, 66, 68, 70, 71, 69]
        let rain: [Double] = [0.8, 0.15, 0, 0, 0, 0.2, 0, 0], chance: [Double] = [0.8, 0.5, 0.1, 0.05, 0.1, 0.4, 0.2, 0.1]
        for i in 0..<14 { days.append(WeatherDay(day: d - 14 + i, high: 86 + Double(i % 4), low: 68 + Double(i % 3), rain: past[i], chance: past[i] > 0 ? 1 : 0, seen: true)) }
        for i in 0..<8 { days.append(WeatherDay(day: d + i, high: hi[i], low: lo[i], rain: rain[i], chance: chance[i], wind: 11, humidity: 66, seen: false)) }
        return Weather(days: days, temperature: 86, updated: now, rainStarts: 21)
    }
    public static let packet = ["SEED SAVERS EXCHANGE", "HEIRLOOM", "CARROT", "Danvers", "Certified Organic", "75 days", "Direct sow outdoors 1/4\" deep, 2 weeks before last frost.", "Thin to 3\" apart.", "Germinates in 12-21 days.", "Full Sun", "Packed for 2027", "Net Wt 1 g"]
}
