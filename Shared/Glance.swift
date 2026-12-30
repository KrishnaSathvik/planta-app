import Foundation

/// The few things the widgets and the watch show. The phone writes it, they only read it.
struct Glance: Codable, Hashable {
    struct Item: Codable, Hashable, Identifiable { var id: String, title: String, why: String, photo: String?, kind: String }
    var day: String, items: [Item], water: String, waterLow: Bool, weeks: String?, example: Bool, quiet: String
    var rain: [Double], need: Double
    var frostStart: Double?, frostEnd: Double?, today: Double // parts of the year, for the season band
    static let group = "group.app.gardencompanion"
    static var folder: URL { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) ?? URL.documentsDirectory }
    static var file: URL { folder.appending(path: "glance.json") }
    static func load() -> Glance? { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Glance.self, from: $0) } }
    func save() { try? JSONEncoder().encode(self).write(to: Self.file, options: .atomic) }
}
