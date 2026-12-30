import Foundation

public enum Way: String, Codable, Hashable, Sendable, CaseIterable { case plant, seedIndoors, seedOutdoors }
public enum Kind: String, Codable, Hashable, Sendable, CaseIterable { case vegetable, herb, fruit, flower, indoor }

public struct Source: Codable, Hashable, Sendable { public var title: String, url: String, why: String?
    /// In a planting calendar, the plants this one speaks for.
    public var crops: [String]?
    public init(title: String, url: String, why: String? = nil, crops: [String]? = nil) { self.title = title; self.url = url; self.why = why; self.crops = crops }
    enum CodingKeys: String, CodingKey { case title, url, why = "for", crops } }

public struct Plant: Codable, Hashable, Identifiable, Sendable {
    public struct Sun: Codable, Hashable, Sendable { public var least: Double, best: Double, note: String? }
    public struct Light: Codable, Hashable, Sendable { public var level: String, note: String? }
    public struct Water: Codable, Hashable, Sendable { public var inchesLow: Double?, inchesHigh: Double?, note: String? }
    public struct IndoorWater: Codable, Hashable, Sendable { public var whenDryInches: Double?, summerDays: [Int]?, winterDays: [Int]?, note: String? }
    public struct Pot: Codable, Hashable, Sendable { public var ok: Bool, gallons: Double? }
    public enum Hardiness: String, Codable, Hashable, Sendable { case hardy, halfHardy, tender, veryTender }
    public struct Frost: Codable, Hashable, Sendable { public var type: Hardiness, out: [Int]?, sow: [Int]?, indoorsWeeks: [Int]?, soilF: Double?, survivesF: Double? }
    public struct Fall: Codable, Hashable, Sendable { public var ok: Bool, lastDaysBeforeFrost: Int? }
    public struct Autumn: Codable, Hashable, Sendable { public var daysBeforeFirstFrost: [Int] }
    public struct Yield: Codable, Hashable, Sendable { public var pounds: Double, per: String }
    public struct Step: Codable, Hashable, Sendable { public var title: String, text: String
        enum CodingKeys: String, CodingKey { case title = "do", text = "say" } }
    public struct Care: Codable, Hashable, Identifiable, Sendable { public var id: String, title: String, why: String, fromDay: Int?, every: Int?, until: Int? }
    public struct Ready: Codable, Hashable, Sendable { public var signs: [String], how: String?, keep: String? }
    public struct Friend: Codable, Hashable, Sendable { public var id: String, why: String }
    public struct Pets: Codable, Hashable, Sendable { public var dogs: String, cats: String, note: String?
        public var harmful: Bool { dogs == "toxic" || cats == "toxic" }
        public var safe: Bool { dogs == "safe" && cats == "safe" } }
    public struct Variety: Codable, Hashable, Sendable { public var name: String, days: Int?, say: String? }

    public var id: String, name: String, scientific: String, kind: Kind, otherNames: [String], blurb: String, life: String
    public var difficulty: Int, difficultyWhy: String?
    public var sun: Sun?, light: Light?, water: Water?, indoorWater: IndoorWater?
    public var spacing: Double?, rowSpacing: Double?, spread: Double?, height: Double?, seedDepth: Double?
    public var pot: Pot?, ways: [Way], plantWord: String?, frost: Frost?, fall: Fall?, autumnPlanted: Autumn?, heatF: Double?
    public var days: [Int]?, daysFrom: String?, sproutDays: [Int]?, pickWeeks: Double?, yield: Yield?
    public var how: [Step], care: [Care], ready: Ready?, mistakes: [String], goodWith: [Friend], keepApart: [Friend]
    public var pets: Pets?, people: String?, zones: [Int]?, goodFor: [String], varieties: [Variety], sources: [Source]

    public var indoor: Bool { kind == .indoor }
    /// "tomatoes", "basil"
    public var many: String { Self.plurals[id] ?? name.lowercased() }
    /// "your tomatoes are", "your basil is"
    public var be: String { many.hasSuffix("s") ? "are" : "is" }
    /// "tomato plant", "carrot"
    public var one: String { Self.singles[id] ?? name.lowercased() }
    static let plurals = ["bush-beans": "green beans", "leaf-lettuce": "lettuce", "corn": "sweet corn", "tomato": "tomatoes", "cherry-tomato": "cherry tomatoes", "bell-pepper": "bell peppers", "hot-pepper": "hot peppers", "cucumber": "cucumbers", "zucchini": "zucchini", "carrot": "carrots", "radish": "radishes", "beet": "beets", "onion": "onions", "potato": "potatoes", "sweet-potato": "sweet potatoes", "eggplant": "eggplants", "pumpkin": "pumpkins", "watermelon": "watermelons", "strawberry": "strawberries", "blueberry": "blueberries", "raspberry": "raspberries", "sunflower": "sunflowers", "zinnia": "zinnias", "marigold": "marigolds", "nasturtium": "nasturtiums", "coneflower": "coneflowers"]
    static let singles = ["corn": "corn", "bush-beans": "green bean", "peas": "pea", "leaf-lettuce": "lettuce", "curry-leaf": "curry leaf plant"]
    public var coolSeason: Bool { !indoor && (frost?.type == .hardy || frost?.type == .halfHardy) && zones == nil }
    public var perennial: Bool { life == "perennial" }
    /// Short name for headings.
    public var short: String { id == "bush-beans" ? "Green beans" : id == "leaf-lettuce" ? "Lettuce" : name }
    /// Care that the watering and picking jobs already cover.
    static let covered: Set<String> = ["water", "pick", "dry", "outer"]
    public static let fruiting: Set<String> = ["tomato", "cherry-tomato", "bell-pepper", "hot-pepper", "cucumber", "zucchini", "bush-beans", "peas", "corn", "eggplant", "okra", "pumpkin", "watermelon", "strawberry", "blueberry", "raspberry"]
    public var fruits: Bool { Self.fruiting.contains(id) }
    /// Crops that go tough or stop when you leave them.
    public var pickOften: Bool { ["bush-beans", "peas", "zucchini", "cucumber", "okra", "cherry-tomato", "raspberry", "strawberry"].contains(id) }
    /// Pick some and it makes more, so it carries on until cold or heat stops it.
    public var keepsGiving: Bool { (pickWeeks ?? 1) > 1.5 || id == "basil" || id == "parsley" }
    /// Width a grown plant takes from above.
    public var width: Double { spread ?? spacing ?? 12 }
}

public struct SeedLife: Sendable {
    /// Years seed usually keeps, cool and dry. The lower number where the two tables differ.
    static let years: [String: Int] = ["bush-beans": 3, "beet": 4, "broccoli": 3, "cabbage": 4, "carrot": 3, "cucumber": 5, "eggplant": 4, "kale": 4, "leaf-lettuce": 1, "okra": 2, "onion": 1, "parsley": 1, "peas": 3, "bell-pepper": 2, "hot-pepper": 2, "pumpkin": 4, "radish": 4, "spinach": 3, "zucchini": 4, "corn": 2, "tomato": 3, "cherry-tomato": 3, "watermelon": 4]
    public static func years(_ id: String) -> Int? { years[id] }
    public static let sources = [Source(title: "University of Nebraska Extension G2090, storing seeds", url: "https://extensionpubs.unl.edu/publication/g2090/na/html/view", why: "years seed keeps"), Source(title: "Colorado State University Extension, storing seeds", url: "https://extension.colostate.edu/resource/storing-vegetable-and-flower-seeds/", why: "years seed keeps")]
}

/// Everything that ships with the app.
public final class Library: @unchecked Sendable {
    public static let shared = Library()
    public let plants: [Plant], problems: [Problem], stations: [Station], calendars: [PlantingCalendar]
    let byID: [String: Plant]
    static func load<T: Decodable>(_ name: String, _: T.Type) -> T {
        let u = Bundle.module.url(forResource: name, withExtension: "json")!
        do { return try JSONDecoder().decode(T.self, from: Data(contentsOf: u)) } catch { fatalError("\(name): \(error)") }
    }
    init() {
        plants = Self.load("plants-vegetables", [Plant].self) + Self.load("plants-others", [Plant].self)
        problems = Self.load("problems", [Problem].self); stations = Self.load("climate", [Station].self); calendars = Self.load("calendars", [PlantingCalendar].self)
        byID = Dictionary(uniqueKeysWithValues: plants.map { ($0.id, $0) })
    }
    public subscript(id: String) -> Plant? { byID[id] }
    public func problem(_ id: String) -> Problem? { problems.first { $0.id == id } }

    /// Finds plants by name, other names and small spelling slips.
    public func search(_ text: String) -> [Plant] {
        let q = Self.plain(text); guard !q.isEmpty else { return [] }
        func score(_ p: Plant) -> Int? {
            let names = ([p.name, p.many, p.one] + p.otherNames + [p.scientific]).map(Self.plain)
            if names.contains(q) { return 0 }
            if names.contains(where: { $0.hasPrefix(q) }) { return 1 }
            if names.contains(where: { $0.split(separator: " ").contains { $0.hasPrefix(q) } }) { return 2 }
            if q.count > 3, names.contains(where: { $0.contains(q) }) { return 3 }
            if q.count > 4, names.contains(where: { n in Self.slips(n, q) <= (q.count > 7 ? 2 : 1) }) { return 4 }
            return nil
        }
        return plants.compactMap { p in score(p).map { (p, $0) } }.sorted { ($0.1, $0.0.name) < ($1.1, $1.0.name) }.map(\.0)
    }
    public static func plain(_ s: String) -> String { String(s.lowercased().folding(options: .diacriticInsensitive, locale: nil).map { $0.isLetter || $0.isNumber ? $0 : " " }).split(separator: " ").joined(separator: " ") }
    static func slips(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b); if abs(a.count - b.count) > 2 { return 9 }
        var row = Array(0...b.count)
        for i in 1...max(1, a.count) where a.count > 0 { var last = row[0]; row[0] = i; for j in 1...max(1, b.count) where b.count > 0 { let t = row[j]; row[j] = min(row[j] + 1, row[j - 1] + 1, last + (a[i - 1] == b[j - 1] ? 0 : 1)); last = t } }
        return row[b.count]
    }
}
