import SwiftUI
import GardenKit

struct ScreenFor: View {
    @Environment(AppModel.self) private var m
    let route: Route
    var body: some View {
        switch route {
        case .plant(let i): with(i) { PlantPage(plant: $0) }
        case .howTo(let i): with(i) { HowToView(plant: $0) }
        case .kinds(let i): with(i) { KindsView(plant: $0) }
        case .troubles(let i): with(i) { TroublesView(plant: $0) }
        case .sources(let i): with(i) { SourcesView(title: "Where our facts about \($0.many) come from", sources: $0.sources) }
        case .browse(let k): BrowseView(kind: Kind(rawValue: k) ?? .vegetable)
        case .food(let i): if let f = Food.all.first(where: { $0.id == i }) { FoodView(food: f) } else { Gone() }
        case .compare(let a, let b): CompareView(a: a, b: b)
        case .space(let i): SpaceView(id: i)
        case .planting(let i): PlantingView(id: i)
        case .problem(let i, _): if let p = Library.shared.problem(i) { ProblemView(problem: p) } else { Gone() }
        case .recovery(let i): RecoveryView(id: i)
        default: Gone()
        }
    }
    @ViewBuilder private func with<V: View>(_ id: String, @ViewBuilder _ f: (Plant) -> V) -> some View { if let p = Library.shared[id] { f(p) } else { Gone() } }
}
struct PanelFor: View {
    let panel: Panel
    var body: some View {
        switch panel {
        case .whatsWrong(let i): WhatsWrongFlow(planting: i)
        default: Gone()
        }
    }
}
