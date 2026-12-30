import SwiftUI
import GardenKit

enum MainTab: String, Hashable { case today, plant, garden, season, help }

/// Every screen that is pushed onto a tab.
enum Route: Hashable {
    case job(String), week, frost, winter
    case plant(String), howTo(String), kinds(String), troubles(String), sources(String), browse(String), food(String), compare(String, String)
    case space(UUID), planting(UUID), photos(UUID), seeds, journal, past(Int)
    case problem(String, UUID?), recovery(UUID)
    case timeline, shopping, missed(UUID), whatIf(UUID), harvest, year(Int), money, trip(UUID), calculator
    case settings, reminders, places, about, pro, data
}
/// Every screen that slides up and asks for something.
enum Panel: Identifiable, Hashable {
    case add(String?, UUID?), addSpace, editSpace(UUID), plan, planFood(String), whatsWrong(UUID?), identify, packet, logHarvest(UUID?), note(UUID?), water(UUID), trip, place, expense, seed(UUID?), end(UUID), check(UUID), sprouts(UUID), later(String), prices, height(UUID)
    var id: String { "\(self)" }
}
