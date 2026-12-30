import Foundation

public enum SpaceKind: String, Codable, Hashable, Sendable, CaseIterable { case bed, pots, ground, sill, room }

/// A bed, a group of pots, a patch of ground, a windowsill or a room.
public struct Space: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), placeID: UUID, name: String, kind: SpaceKind
    public var width = 48.0, length = 96.0, depth = 12.0 // inches. Length runs north to south.
    public var pots = 4, potGallons = 5.0
    public var sunHours = 8.0
    /// A roof or balcony above keeps the rain off.
    public var covered = false
    public var closed = false
    public init(id: UUID = UUID(), placeID: UUID, name: String, kind: SpaceKind) { self.id = id; self.placeID = placeID; self.name = name; self.kind = kind; if kind == .sill || kind == .room { sunHours = 4; covered = true } }
    public var indoors: Bool { kind == .sill || kind == .room }
    public var squareFeet: Double { kind == .pots || indoors ? Double(pots) * 1.0 : width * length / 144 }
    /// Cubic feet of soil it takes to fill.
    public var soil: Double { kind == .pots ? Double(pots) * potGallons * 0.1337 : kind == .bed ? width * length * depth / 1728 : 0 }
    public var size: String { switch kind { case .bed, .ground: "\(Say.feet(width)) by \(Say.feet(length)) feet"; case .pots: "\(Say.count(pots, "pot")), \(Say.number(potGallons)) gallons each"; case .sill: "Windowsill"; case .room: "Indoors" } }
}

public struct Place: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), name: String, city: String, state: String, county: String?, lat: Double, lon: Double, climate: Climate
    public init(name: String, city: String, state: String, county: String? = nil, lat: Double, lon: Double, climate: Climate) { self.name = name; self.city = city; self.state = state; self.county = county; self.lat = lat; self.lon = lon; self.climate = climate }
    /// Plants that live inside don't need a town, so nobody is asked for one until they grow something outside.
    public static func unset() -> Place { Place(name: "Home", city: "", state: "", lat: 39.8, lon: -98.6, climate: .nowhere) }
    public var known: Bool { !city.isEmpty }
}

public struct Spot: Codable, Hashable, Sendable { public var x: Double, y: Double, r: Double // centre and radius in inches
    /// How many plants stand in this spot. More than one for small crops sown as a patch.
    public var n = 1
    public init(x: Double, y: Double, r: Double, n: Int = 1) { self.x = x; self.y = y; self.r = r; self.n = n } }

public enum Ending: String, Codable, Hashable, Sendable { case harvested, died, removed, notSprouted }

/// One plant, or a group of the same kind planted together.
public struct Planting: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), plantID: String, variety: String?, varietyDays: Int?, spaceID: UUID, count: Int, spots: [Spot] = []
    public var way: Way, planned: Day
    public var started: Day?          // sowed or planted for real
    public var movedOut: Day?         // seedlings that went outside
    public var sprouted: Day?, sproutedCount: Int?, seedsSown: Int?
    public var flowering: Day?, ended: Day?, ending: Ending?
    public var nickname: String?, seedID: UUID?
    /// The day it was entered when it was already growing by then. Its start date is a guess.
    public var added: Day?
    public init(id: UUID = UUID(), plantID: String, variety: String? = nil, varietyDays: Int? = nil, spaceID: UUID, count: Int, spots: [Spot] = [], way: Way, planned: Day, started: Day? = nil) { self.id = id; self.plantID = plantID; self.variety = variety; self.varietyDays = varietyDays; self.spaceID = spaceID; self.count = count; self.spots = spots; self.way = way; self.planned = planned; self.started = started }
    public var active: Bool { started != nil && ended == nil }
    public var waiting: Bool { started == nil && ended == nil }
    public var plant: Plant? { Library.shared[plantID] }
    /// Day it went, or will go, outside.
    public var outside: Day { if let movedOut { return movedOut }; let s = started ?? planned; return way == .seedIndoors ? s + (plant?.weeksInside ?? 6) * 7 : s }
    public var inTray: Bool { way == .seedIndoors && movedOut == nil && !(plant?.indoor ?? false) }
    public var title: String { nickname ?? plant?.name ?? plantID }
}

public enum EntryKind: String, Codable, Hashable, Sendable { case watered, fed, cared, sprouted, planted, movedOut, flowered, picked, photo, note, problem, better, height, finished, covered }

/// Something that happened. The journal, the watering history and the harvest log are all made of these.
public struct Entry: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), day: Day, kind: EntryKind, plantingID: UUID?, spaceID: UUID?, plantID: String?
    public var amount: Double? // watered: inches in beds. picked: pounds. height: inches
    public var pieces: Int?, text: String?, photo: String?, task: String?
    public init(id: UUID = UUID(), day: Day, kind: EntryKind, plantingID: UUID? = nil, spaceID: UUID? = nil, plantID: String? = nil, amount: Double? = nil, pieces: Int? = nil, text: String? = nil, photo: String? = nil, task: String? = nil) { self.id = id; self.day = day; self.kind = kind; self.plantingID = plantingID; self.spaceID = spaceID; self.plantID = plantID; self.amount = amount; self.pieces = pieces; self.text = text; self.photo = photo; self.task = task }
}

public struct SeedPacket: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), plantID: String?, name: String, variety: String?, company: String?, year: Int, amount = "Full" // Full, Half, A few, Empty
    public var days: Int?, depth: Double?, spacing: Double?, sproutDays: [Int]?, sown: Int?, came: Int?, photo: String?
    public init(plantID: String?, name: String, variety: String? = nil, company: String? = nil, year: Int) { self.plantID = plantID; self.name = name; self.variety = variety; self.company = company; self.year = year }
    public enum Age: Hashable, Sendable { case fresh(Int), old, unknown }
    public func age(in y: Int) -> Age { guard let plantID, let n = SeedLife.years(plantID) else { return .unknown }; let left = year + n - y; return left >= 0 ? .fresh(left) : .old }
}

public struct Check: Codable, Hashable, Sendable { public enum Feel: String, Codable, Hashable, Sendable, CaseIterable { case better, same, worse }
    public var day: Day, feel: Feel?, photo: String?
    public init(day: Day, feel: Feel?, photo: String?) { self.day = day; self.feel = feel; self.photo = photo } }
/// A plant problem someone is keeping an eye on.
public struct Trouble: Codable, Hashable, Identifiable, Sendable {
    public var id = UUID(), plantingID: UUID, problemID: String?, signs: [String], started: Day, checks: [Check], done: Set<Int> = [], next: Day?, closed: Day?
    public init(plantingID: UUID, problemID: String?, signs: [String], started: Day, photo: String?, next: Day?) { self.plantingID = plantingID; self.problemID = problemID; self.signs = signs; self.started = started; checks = [Check(day: started, feel: nil, photo: photo)]; self.next = next }
}

public struct Expense: Codable, Hashable, Identifiable, Sendable { public var id = UUID(), day: Day, what: String, group: String, dollars: Double
    public static let groups = ["Seeds", "Plants", "Soil", "Pots and beds", "Tools", "Water", "Other"]
    public init(day: Day, what: String, group: String, dollars: Double) { self.day = day; self.what = what; self.group = group; self.dollars = dollars } }

public struct Trip: Codable, Hashable, Identifiable, Sendable { public var id = UUID(), leave: Day, back: Day, helper: String?
    public init(leave: Day, back: Day, helper: String? = nil) { self.leave = leave; self.back = back; self.helper = helper }
    public var nights: Int { back - leave } }

public struct Mark: Codable, Hashable, Sendable { public enum What: Codable, Hashable, Sendable { case done, skipped, later(Day) }
    public var job: String, day: Day, what: What
    public init(job: String, day: Day, what: What) { self.job = job; self.day = day; self.what = what } }

public struct ShoppingMark: Codable, Hashable, Sendable { public var bought: Set<String> = [], extra: [String] = [] }

public struct Settings: Codable, Hashable, Sendable {
    public var pets = false, likes: Set<String> = [], saved: Set<String> = [], recent: [String] = []
    public var remind = false, remindHour = 8, frostAlerts = true, plantingAlerts = true, wateringAlerts = true, checkAlerts = true
    public var quietFrom = 21, quietTo = 7
    /// Dollars a pound the gardener pays at the store, for working out what the garden saved.
    public var prices: [String: Double] = [:]
    public init() {}
}

/// Everything someone has told the app. One file on the phone.
public struct Garden: Codable, Hashable, Sendable {
    public var places: [Place] = [], placeID: UUID?, spaces: [Space] = [], plantings: [Planting] = [], entries: [Entry] = [], seeds: [SeedPacket] = []
    public var troubles: [Trouble] = [], expenses: [Expense] = [], trips: [Trip] = [], marks: [Mark] = [], shopping = ShoppingMark(), settings = Settings()
    public var example = false, version = 1
    public init() {}
    public var place: Place? { places.first { $0.id == placeID } ?? places.first }
    public var climate: Climate? { place?.climate }
    /// What a planting lives in: the weather outside, or the steady warmth of a room.
    public func climate(for p: Planting) -> Climate? { space(p.spaceID)?.indoors == true ? .indoors : climate }
    /// Every spot here is inside, so frost, rain and planting seasons don't matter.
    public var allInside: Bool { !here.isEmpty && here.allSatisfy(\.indoors) }
    public var here: [Space] { let p = place?.id; return spaces.filter { $0.placeID == p && !$0.closed } }
    public func space(_ id: UUID?) -> Space? { spaces.first { $0.id == id } }
    public func planting(_ id: UUID?) -> Planting? { plantings.first { $0.id == id } }
    public func inSpace(_ id: UUID) -> [Planting] { plantings.filter { $0.spaceID == id && $0.ended == nil } }
    /// Plants growing or planned at the current place.
    public var current: [Planting] { let s = Set(here.map(\.id)); return plantings.filter { $0.ended == nil && s.contains($0.spaceID) } }
    public var growing: [Planting] { current.filter(\.active) }
    public func history(_ id: UUID) -> [Entry] {
        let s = planting(id)?.spaceID, from = planting(id)?.started
        func mine(_ e: Entry) -> Bool {
            if e.plantingID == id { return true }
            guard e.plantingID == nil, let s, e.spaceID == s, let from else { return false }
            return e.day >= from
        }
        return entries.filter(mine).sorted { $0.day > $1.day }
    }
    public func lastWatered(_ s: UUID, _ p: UUID? = nil) -> Day? { entries.filter { $0.kind == .watered && $0.spaceID == s && ($0.plantingID == nil || p == nil || $0.plantingID == p) }.map(\.day).max() }
    public func lastPicked(_ p: UUID) -> Day? { entries.filter { $0.kind == .picked && $0.plantingID == p }.map(\.day).max() }
    public func latestPhoto(_ p: UUID) -> Entry? { entries.filter { $0.plantingID == p && $0.photo != nil }.max { $0.day < $1.day } }

    // Older files may miss newer lists. A garden should always open.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); func v<T: Decodable>(_ k: CodingKeys, _ def: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? def }
        places = try v(.places, []); placeID = try c.decodeIfPresent(UUID.self, forKey: .placeID); spaces = try v(.spaces, []); plantings = try v(.plantings, []); entries = try v(.entries, []); seeds = try v(.seeds, [])
        troubles = try v(.troubles, []); expenses = try v(.expenses, []); trips = try v(.trips, []); marks = try v(.marks, []); shopping = try v(.shopping, .init()); settings = try v(.settings, .init()); example = try v(.example, false); version = try v(.version, 1)
    }
}
