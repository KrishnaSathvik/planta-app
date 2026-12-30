import SwiftUI
import GardenKit

/// What can I grow, and is it the right time?
struct ExploreTab: View {
    @Environment(AppModel.self) private var m
    @State private var text = ""
    @State private var searching = false
    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 32) {
                if text.isEmpty { if inside { Inside() } else { Now(); Foods(); Soon() }; Browse() } else { Found(text: text) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 36)
        }
        .background(Ink.page)
        .navigationTitle("Explore").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $text, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a plant")
        .autocorrectionDisabled()
    }

    /// Someone who only has a windowsill or a room gets plants that live there.
    private var inside: Bool { let s = m.garden.here; return !s.isEmpty && s.allSatisfy(\.indoors) }
    struct Inside: View {
        @Environment(AppModel.self) private var m
        var body: some View {
            let s = m.garden.here, a = Library.shared.plants.filter { p in s.contains { p.fit($0).works } && !(m.garden.settings.pets && p.pets?.harmful == true) }.sorted { ($0.difficulty, $0.name) < ($1.difficulty, $1.name) }
            Headline("These do well inside", m.garden.settings.pets ? "Any time of year. We left out the ones that can harm pets." : "Any time of year. The easiest come first.")
            Tiles(plants: a)
        }
    }

    struct Now: View {
        @Environment(AppModel.self) private var m
        @State private var all = false
        var body: some View {
            if let c = m.climate {
                let s = m.garden.here.filter { !$0.indoors }
                let picks = Picks.now(c, on: m.today, spaces: s, likes: m.garden.settings.likes)
                VStack(alignment: .leading, spacing: 20) {
                    if let f = picks.first {
                        Headline(now(f), why(f))
                        NavigationLink(value: Route.plant(f.plant.id)) {
                            PhotoView(.asset(f.plant.id)).frame(height: 300).clipShape(.rect(cornerRadius: 26, style: .continuous))
                        }.buttonStyle(Press()).accessibilityLabel(f.plant.name)
                        Button("Add \(f.plant.many)") { m.panel = .add(f.plant.id, nil) }.buttonStyle(MainButton())
                        if picks.count > 1 {
                            Part("Also good right now") {
                                VStack(spacing: 16) {
                                    ForEach(all ? Array(picks.dropFirst()) : Array(picks.dropFirst().prefix(6))) { PickRow(pick: $0, today: m.today) }
                                    if picks.count > 7, !all { Button("Show \(picks.count - 7) more") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()) }
                                }
                            }
                        }
                    } else {
                        let next = Picks.soon(c, on: m.today, spaces: s, within: 200).first
                        Headline(c.hasDates ? "Nothing goes in the ground right now" : "We don’t have planting dates for \(m.garden.place?.city ?? "your area")", next.flatMap { n in n.timing.window.map { "\(Say.capital(n.plant.many)) are next, from \(Say.short($0.from))." } } ?? "We only use published dates, and found none here. You can still look up how each plant grows, and add what you plant.")
                        PhotoView(.asset(m.today.month < 3 || m.today.month > 10 ? "winter" : "space-bed")).frame(height: 260).clipShape(.rect(cornerRadius: 26, style: .continuous))
                    }
                }
            }
        }
        private func why(_ p: Pick) -> String {
            let eat = p.harvest.map { p.plant.kind == .flower ? "" : " You’d pick from \(Say.about($0.from))." } ?? ""
            let end: Day? = switch p.timing { case .now(let w, _): w.allYear ? nil : w.to; case .late(_, let u): u; default: nil }
            let seeds = p.plant.ways.filter { $0 != .plant }, late = !seeds.isEmpty && m.climate.map { !p.plant.timing($0, on: m.today, ways: seeds).isNow } ?? false
            let shop = p.timing.window?.way == .plant && p.plant.plantWord == "small plant" && late ? "Buy small plants, it’s too late for seeds. " : ""
            return "\(shop)\(p.timing.window?.allYear == true ? "Any time of year works here." : "")\(end.map { "You have until \(Say.short($0))." } ?? "")\(eat)"
        }
        private func now(_ p: Pick) -> String {
            switch p.timing.window?.way {
            case .seedIndoors: "Start \(p.plant.one) seeds inside now"
            case .seedOutdoors: "Sow \(p.plant.one) seeds now"
            default: p.plant.plantWord == "small plant" ? "\(Say.capital(p.plant.one)) plants can go in now" : "\(Say.capital(p.plant.many)) can go in now"
            }
        }
    }
    struct Soon: View {
        @Environment(AppModel.self) private var m
        var body: some View {
            if let c = m.climate {
                let a = Picks.soon(c, on: m.today, spaces: m.garden.here.filter { !$0.indoors }, within: 120)
                if !a.isEmpty {
                    Part("Coming up next") {
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 12) {
                                ForEach(a.prefix(10)) { p in
                                    NavigationLink(value: Route.plant(p.plant.id)) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            PhotoView(.asset(p.plant.id)).frame(width: 132, height: 150).clipShape(.rect(cornerRadius: 20, style: .continuous))
                                            Text(p.plant.short).font(.semi(16)).foregroundStyle(Ink.main)
                                            Text(p.timing.window.map { "From \(Say.short($0.from))" } ?? "").font(.med(14, .footnote)).foregroundStyle(Ink.blueText)
                                        }.frame(width: 132, alignment: .leading)
                                    }.buttonStyle(Press())
                                }
                            }.padding(.horizontal, 20)
                        }.scrollIndicators(.hidden).padding(.horizontal, -20)
                    }
                }
            }
        }
    }
    struct Foods: View {
        var body: some View {
            Part("Plan around what you cook") {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(Food.all) { f in
                            NavigationLink(value: Route.food(f.id)) {
                                VStack(alignment: .leading, spacing: 10) {
                                    Mosaic(ids: f.plants).frame(width: 210, height: 150).clipShape(.rect(cornerRadius: 22, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) { Text(f.name).font(.semi(17)).foregroundStyle(Ink.main); Text(f.say).font(.read(14, .footnote)).foregroundStyle(Ink.sub) }.multilineTextAlignment(.leading)
                                }.frame(width: 210, alignment: .leading)
                            }.buttonStyle(Press())
                        }
                    }.padding(.horizontal, 20)
                }.scrollIndicators(.hidden).padding(.horizontal, -20)
            }
        }
    }
    struct Browse: View {
        private let kinds: [(Kind, String, String)] = [(.vegetable, "Vegetables", "bush-beans"), (.herb, "Herbs", "basil"), (.fruit, "Fruit", "raspberry"), (.flower, "Flowers", "zinnia"), (.indoor, "Houseplants", "monstera")]
        var body: some View {
            Part("Every plant we know") {
                VStack(spacing: 14) {
                    ForEach(kinds, id: \.1) { k, n, p in
                        NavigationLink(value: Route.browse(k.rawValue)) { Row(photo: .asset(p), n, "\(Library.shared.plants.filter { $0.kind == k }.count) plants") }.buttonStyle(Press())
                    }
                }
            }
        }
    }
    struct Found: View {
        @Environment(AppModel.self) private var m
        let text: String
        var body: some View {
            let a = Library.shared.search(text)
            if a.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    Headline("We don’t know “\(text)” yet", "We’d rather say so than guess. We know 50 plants well. Try another name, or look through them below.")
                    ExploreTab.Browse()
                }
            } else { VStack(spacing: 12) { ForEach(a) { PlantRow(plant: $0) } } }
        }
    }
}

/// Four plants in one picture.
struct Mosaic: View {
    let ids: [String]
    var body: some View {
        let a = Array(ids.prefix(3))
        GeometryReader { g in
            HStack(spacing: 2) {
                PhotoView(.asset(a[0])).frame(width: g.size.width * 0.6)
                VStack(spacing: 2) { ForEach(a.dropFirst(), id: \.self) { PhotoView(.asset($0)) } }
            }
        }
    }
}

/// A plant with how long its window stays open, as a bar that runs out.
struct PickRow: View {
    @Environment(\.dynamicTypeSize) private var type
    let pick: Pick, today: Day
    var body: some View {
        let s = pick.timing.say(today)
        NavigationLink(value: Route.plant(pick.plant.id)) {
            HStack(spacing: 14) {
                PhotoView(.asset(pick.plant.id)).frame(width: 76, height: 76).clipShape(.rect(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    let line = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                    line { Text(pick.plant.short).font(.semi(17)).foregroundStyle(Ink.main); if !type.isAccessibilitySize { Spacer(minLength: 6) }; Stamp(until ?? s.text, until == nil ? s.color : Ink.greenText) }
                    GeometryReader { g in
                        ZStack(alignment: .leading) { Capsule().fill(Ink.soft); Capsule().fill(until != nil || s.color == Ink.greenText ? Ink.green : Ink.orange).frame(width: max(8, g.size.width * left)) }
                    }.frame(height: 7)
                    Text(pick.harvest.map { pick.plant.kind == .flower ? "Flowers from \(Say.about($0.from))" : "\(way)Pick from \(Say.about($0.from))" } ?? pick.plant.blurb).font(.read(14, .footnote)).foregroundStyle(Ink.sub).lineLimit(type.isAccessibilitySize ? 3 : 1).multilineTextAlignment(.leading)
                }
            }.contentShape(.rect)
        }.buttonStyle(Press())
    }
    private var way: String { switch pick.timing.window?.way { case .plant where pick.plant.plantWord == "small plant": "Small plants. "; case .seedOutdoors: "Seeds. "; case .seedIndoors: "Seeds inside. "; default: "" } }
    private var until: String? { switch pick.timing { case .now(let w, let l) where l > 14 && !w.allYear: "Until \(Say.short(w.to))"; case .late(_, let u): "Until \(Say.short(u))"; default: nil } }
    private var left: Double {
        switch pick.timing { case .now(let w, _) where w.allYear: return 1; case .now(let w, let l): return min(1, Double(l + 1) / Double(max(1, w.to - w.from + 1))); case .late(let w, let u): return min(1, Double(u - today + 1) / Double(max(1, u - w.to))); default: return 1 }
    }
}

struct PlantRow: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    var body: some View {
        NavigationLink(value: Route.plant(plant.id)) { Row(photo: .asset(plant.id), plant.name, plant.indoor ? plant.blurb : m.timing(plant)?.text ?? plant.blurb) }.buttonStyle(Press())
    }
}
