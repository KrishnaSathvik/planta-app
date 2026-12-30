import Foundation

/// The few things the widgets and the watch show. The phone writes it, they only read it.
struct Glance: Codable, Hashable {
    struct Item: Codable, Hashable, Identifiable { var id: String, title: String, why: String, photo: String?, kind: String }
    var day: String, items: [Item], water: String, waterLow: Bool, weeks: String?, example: Bool, quiet: String
    var rain: [Double], need: Double
    var frostStart: Double?, frostEnd: Double?, today: Double // parts of the year, for the season band
    var inside: Bool? // every plant is indoors, so rain and frost are left out
    static let group = "group.app.gardencompanion"
    static var folder: URL { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) ?? URL.documentsDirectory }
    static var file: URL { folder.appending(path: "glance.json") }
    static func load() -> Glance? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Glance.self, from: $0) } }
    func save() { try? JSONEncoder().encode(self).write(to: Self.file, options: .atomic) }
}
extension Glance {
    static let sample = Glance(day: "2027-07-28", items: [.init(id: "1", title: "Pick ripe tomatoes before the rain", why: "They split when they soak.", photo: nil, kind: "pick"), .init(id: "2", title: "See how your tomatoes are doing", why: "You saw leaf spot a week ago.", photo: nil, kind: "look"), .init(id: "3", title: "Sow carrot seeds", why: "You have 2 days left.", photo: nil, kind: "sow")], water: "Skip watering, rain is coming tonight", waterLow: false, weeks: "13 weeks until the first frost", example: true, quiet: "Next up Friday: tie up your tomatoes", rain: [0, 0, 0, 0.4, 0.1, 0, 0, 1, 0.1, 0, 0, 0], need: 1.4, frostStart: 0.274, frostEnd: 0.8192, today: 0.57)
}
