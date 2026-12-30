import SwiftUI
import GardenKit

struct ScreenFor: View {
    @Environment(AppModel.self) private var m
    let route: Route
    /// Who published the planting dates for it where this gardener lives.
    private func planting(_ p: Plant) -> [Source] { guard let c = m.climate?.calendar else { return [] }; return c.sources(for: p.id).map { Source(title: $0.title, url: $0.url, why: "planting dates in \(c.name)") } }
    var body: some View {
        switch route {
        case .job(let i): JobView(id: i)
        case .week: WeekView()
        case .frost: FrostView()
        case .winter: WinterView()
        case .plant(let i): with(i) { PlantPage(plant: $0) }
        case .howTo(let i): with(i) { HowToView(plant: $0) }
        case .kinds(let i): with(i) { KindsView(plant: $0) }
        case .troubles(let i): with(i) { TroublesView(plant: $0) }
        case .sources(let i): if i == "seeds" { SourcesView(title: "How long seeds keep", sources: SeedLife.sources) } else { with(i) { SourcesView(title: "Where our facts about \($0.many) come from", sources: planting($0) + $0.sources) } }
        case .browse(let k): BrowseView(kind: Kind(rawValue: k) ?? .vegetable)
        case .food(let i): if let f = Food.all.first(where: { $0.id == i }) { FoodView(food: f) } else { Gone() }
        case .compare(let a, let b): CompareView(a: a, b: b)
        default: second
        }
    }
    @ViewBuilder private var second: some View {
        switch route {
        case .space(let i): SpaceView(id: i)
        case .planting(let i): PlantingView(id: i)
        case .photos(let i): PhotosView(id: i)
        case .seeds: SeedsView()
        case .journal: JournalView()
        case .past(let y): PastView(year: y)
        case .problem(let i, _): if let p = Library.shared.problem(i) { ProblemView(problem: p) } else { Gone() }
        case .recovery(let i): RecoveryView(id: i)
        case .timeline: TimelineView_()
        case .shopping: ShoppingView()
        case .missed(let i): MissedView(id: i)
        case .whatIf(let i): WhatIfView(id: i)
        default: third
        }
    }
    @ViewBuilder private var third: some View {
        switch route {
        case .harvest: HarvestView()
        case .year(let y): YearView(year: y)
        case .money: MoneyView()
        case .trip(let i): TripView(id: i)
        case .calculator: SoilView()
        case .settings: SettingsView()
        case .reminders: RemindersView()
        case .places: PlacesView()
        case .about: AboutView()
        case .data: DataView()
        default: Gone()
        }
    }
    @ViewBuilder private func with<V: View>(_ id: String, @ViewBuilder _ f: (Plant) -> V) -> some View { if let p = Library.shared[id] { f(p) } else { Gone() } }
}
struct PanelFor: View {
    let panel: Panel
    var body: some View {
        switch panel {
        case .add(let p, let s): AddFlow(plant: p, spaceID: s)
        case .addSpace: SpaceForm(id: nil)
        case .editSpace(let i): SpaceForm(id: i)
        case .plan: PlanFlow(food: nil)
        case .planFood(let f): PlanFlow(food: f)
        case .whatsWrong(let i): WhatsWrongFlow(planting: i)
        case .identify: IdentifyFlow()
        case .packet: PacketFlow()
        case .seed(let i): SeedPanel(id: i)
        case .logHarvest(let i): HarvestPanel(planting: i)
        default: second
        }
    }
    @ViewBuilder private var second: some View {
        switch panel {
        case .note(let i): NotePanel(planting: i)
        case .water(let i): WaterPanel(space: i)
        case .trip: TripPanel()
        case .place: PlacePanel()
        case .expense: ExpensePanel()
        case .end(let i): EndPanel(id: i)
        case .check(let i): CheckPanel(id: i)
        case .sprouts(let i): SproutPanel(id: i)
        case .prices: PricesPanel()
        case .height(let i): HeightPanel(id: i)
        default: Gone()
        }
    }
}
