import SwiftUI
import MapKit
import GardenKit

/// First open to first plan. Four questions, each one gives something back.
struct StartFlow: View {
    @Environment(AppModel.self) private var m
    @State private var step = Drafts.start
    @State private var place: Place? = Drafts.start > 1 ? Example.garden().place : nil
    @State private var kinds: Set<SpaceKind> = Drafts.start > 1 ? [.bed, .pots] : []
    @State private var width = 4.0
    @State private var length = 8.0
    @State private var pots = 4
    @State private var gallons = 5.0
    @State private var sun = 8.0
    @State private var likes: [String] = Drafts.start > 3 ? ["tomato", "basil", "carrot", "leaf-lettuce", "cucumber"] : []
    @State private var pets = false
    var body: some View {
        NavigationStack {
            Group {
                switch step {
                case 0: Welcome(next: { step = 1 }, example: { m.showExample() })
                case 1: WhereStep(place: $place, next: { step = 2 })
                case 2: SpaceStep(kinds: $kinds, width: $width, length: $length, pots: $pots, gallons: $gallons, next: { step = outside ? 3 : 4 })
                case 3: SunStep(sun: $sun, next: { step = 4 })
                case 4: LikeStep(likes: $likes, pets: $pets, garden: draft, next: { step = 5 })
                default: PlanStep(plan: Plan.make(likes, draft, spaces: draft.spaces, on: m.today), garden: draft, done: finish)
                }
            }
            .toolbar {
                if step > 0 {
                    ToolbarItem(placement: .topBarLeading) { Button("Back", systemImage: "chevron.left") { step = step == 4 && !outside ? 2 : step - 1 }.accessibilityIdentifier("back") }
                    ToolbarItem(placement: .principal) { HStack(spacing: 5) { ForEach(1..<6, id: \.self) { i in Capsule().fill(i <= step ? Ink.green : Ink.line).frame(width: 26, height: 5) } }.accessibilityElement().accessibilityLabel("Step \(step) of 5") }
                }
            }
            .animation(.snappy, value: step)
        }
    }
    private var outside: Bool { kinds.contains { $0 != .sill && $0 != .room } }
    private var draft: Garden {
        var g = Garden(); guard let place else { return g }
        g.places = [place]; g.placeID = place.id; g.settings.likes = Set(likes); g.settings.pets = pets
        for k in SpaceKind.allCases where kinds.contains(k) {
            var s = Space(id: UUID(uuidString: "00000000-0000-4000-9000-00000000000\(SpaceKind.allCases.firstIndex(of: k)!)")!, placeID: place.id, name: k.usualName, kind: k)
            if k == .bed || k == .ground { s.width = width * 12; s.length = length * 12 }; if k == .pots { s.pots = pots; s.potGallons = gallons }; if !s.indoors { s.sunHours = sun }
            g.spaces.append(s)
        }
        return g
    }
    private func finish(_ p: Plan?) {
        var g = draft; var ids: [UUID: UUID] = [:]
        for i in g.spaces.indices { let n = UUID(); ids[g.spaces[i].id] = n; g.spaces[i].id = n }
        if let p { g.plantings = p.rows.map { r in var q = r.planting; q.spaceID = ids[q.spaceID] ?? q.spaceID; return q } }
        m.garden = g; m.change { _ in }; m.phase = .ready; m.tab = .today; Task { await m.loadWeather(force: true) }
    }

    struct Welcome: View {
        let next: () -> Void, example: () -> Void
        var body: some View {
            VStack(spacing: 0) {
                PhotoView(.asset("welcome"), showCredit: true).frame(maxHeight: .infinity).ignoresSafeArea(edges: .top)
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Know what to plant, when, and what to do next").font(.head(34, .largeTitle)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text("Made for where you live. No account, and your garden stays on your phone.").font(.read(17)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(spacing: 10) { Button("Set up my garden", action: next).buttonStyle(MainButton()); Button("Look around an example first", action: example).buttonStyle(SoftButton()) }
                }.padding(.horizontal, 24).padding(.top, 26).padding(.bottom, 12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Ink.page, in: .rect(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)).padding(.top, -28)
            }.background(Ink.page)
        }
    }
}
extension SpaceKind {
    var usualName: String { switch self { case .bed: "Raised bed"; case .pots: "Pots"; case .ground: "Garden plot"; case .sill: "Windowsill"; case .room: "Indoors" } }
    var say: String { switch self { case .bed: "A box of soil"; case .pots: "Patio, balcony or steps"; case .ground: "Straight in the soil"; case .sill: "Herbs by the window"; case .room: "Houseplants" } }
    var photo: String { switch self { case .bed: "space-bed"; case .pots: "space-pots"; case .ground: "space-ground"; case .sill: "space-sill"; case .room: "monstera" } }
}

/// Finds a place by ZIP code, town or location, and shows its frost dates straight away.
struct WhereStep: View {
    @Environment(AppModel.self) private var m
    @Binding var place: Place?
    let next: () -> Void
    var action = "Next"
    @State private var text = ""
    @State private var busy = false
    @State private var trouble: String?
    @State private var locator = Locator()
    var body: some View {
        Page("", spacing: 24) {
            Headline("Where’s your garden?", "Frost dates and planting times are different in every town.")
                .onAppear { if let p = Drafts.place, place == nil { place = p; text = "65101" } }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    TextField("ZIP code or town", text: $text).font(.read(18)).textContentType(.postalCode).autocorrectionDisabled().submitLabel(.search).onSubmit { find() }.padding(.horizontal, 18).frame(minHeight: 54).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("whereField")
                    if !text.isEmpty { Button("Find") { find() }.font(.semi(17)).foregroundStyle(Ink.onGreen).padding(.horizontal, 18).frame(minHeight: 54).background(Ink.greenFill, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("find") }
                }
                Button { here() } label: { Label("Use where I am now", systemImage: "location.fill") }.buttonStyle(TextButton()).accessibilityIdentifier("useLocation")
                if busy { ProgressView().frame(maxWidth: .infinity, minHeight: 60) }
                if let trouble { Label(trouble, systemImage: "exclamationmark.circle.fill").font(.med(16)).foregroundStyle(Ink.orangeText).fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("trouble") }
            }
            if let p = place, !busy { Found(place: p, today: m.today) }
        } foot: { Button(action) { next() }.buttonStyle(MainButton()).disabled(place == nil || busy).accessibilityIdentifier("next") }
    }
    private func find() { let q = text.trimmingCharacters(in: .whitespaces); guard q.count > 1 else { return }; go { try await Finder.place(q) } }
    private func here() { go { try await Finder.make(try await locator.here()) } }
    private func go(_ f: @escaping () async throws -> Place) {
        busy = true; trouble = nil; place = nil
        Task {
            do { place = try await f() } catch let e as Finder.Trouble {
                trouble = switch e { case .notFound: "We couldn’t find that. Try your ZIP code."; case .notUS: "We only have planting dates for the United States so far."; case .offline: "We couldn’t reach the map just now. Check your connection and try again."; case .denied: "Location is off for this app. Type your ZIP code instead." }
                if ProcessInfo.processInfo.arguments.contains("-test") { trouble! += " \(Finder.why)" }
            } catch { trouble = "That didn’t work. Try your ZIP code." }
            busy = false
        }
    }
    struct Found: View {
        let place: Place, today: Day
        var body: some View {
            let c = place.climate, y = today.year
            VStack(alignment: .leading, spacing: 18) {
                if let a = c.lastFrost(y), let b = c.firstFrost(y) {
                    Part("\(place.city) has about \(Say.span(b - a)) without frost", note: "Usually from \(Say.short(a)) to \(Say.short(b)).") { SeasonBand(climate: c, lat: place.lat, today: today); Key(("No frost", Ink.green), ("Can freeze", Ink.blue), ("Today", Ink.main)) }
                } else if c.calendar != nil {
                    Part("It hardly ever freezes in \(place.city)", note: "You can grow almost all year. Summer heat is what to plan around, so we use your area’s own planting calendar.") { SeasonBand(climate: c, lat: place.lat, today: today) }
                } else {
                    Part("We found \(place.city)", note: "We don’t have checked planting dates for it yet. You can still use everything else, like watering, layout and care.") { EmptyView() }
                }
            }
        }
    }
}
struct SpaceStep: View {
    @Environment(\.dynamicTypeSize) private var type
    @Binding var kinds: Set<SpaceKind>
    @Binding var width: Double
    @Binding var length: Double
    @Binding var pots: Int
    @Binding var gallons: Double
    let next: () -> Void
    var body: some View {
        Page("", spacing: 26) {
            Headline("What do you have to grow in?", "Pick all that fit. You can add more later.")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: type.isAccessibilitySize ? 1 : 2), spacing: 16) {
                ForEach(SpaceKind.allCases, id: \.self) { k in
                    let on = kinds.contains(k)
                    Button { if kinds.remove(k) == nil { kinds.insert(k); if k == .bed { kinds.remove(.ground) }; if k == .ground { kinds.remove(.bed) } } } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            PhotoView(.asset(k.photo)).frame(height: 118).clipShape(.rect(cornerRadius: 20, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Ink.green, lineWidth: 4) } }
                                .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 28)).foregroundStyle(.white, Color(hex: 0x137A38)).padding(10) } }
                            VStack(alignment: .leading, spacing: 1) { Text(k == .room ? "Inside the house" : k.usualName).font(.semi(17)).foregroundStyle(Ink.main); Text(k.say).font(.read(14, .footnote)).foregroundStyle(Ink.sub) }
                        }
                    }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("kind-\(k.rawValue)")
                }
            }
            if kinds.contains(.bed) || kinds.contains(.ground) { SizePick(width: $width, length: $length) }
            if kinds.contains(.pots) { PotPick(pots: $pots, gallons: $gallons) }
        } foot: { Button("Next", action: next).buttonStyle(MainButton()).disabled(kinds.isEmpty).accessibilityIdentifier("next") }
    }
}
/// Bed size with a drawing that changes as you go.
struct SizePick: View {
    @Binding var width: Double
    @Binding var length: Double
    var body: some View {
        Part("How big is it?", note: "That’s \(Say.number(width * length)) square feet, about \(Int(width * length / 4)) tomato plants or \(Int(width * length * 16)) carrots.") {
            HStack(alignment: .center, spacing: 22) {
                GeometryReader { g in
                    let k = min(g.size.width / 12, g.size.height / 12)
                    Tile("soil", 180).frame(width: max(12, width * k), height: max(12, length * k)).overlay { Rectangle().stroke(Color(hex: 0xA9764A), lineWidth: 5) }.position(x: g.size.width / 2, y: g.size.height / 2)
                }.frame(width: 130, height: 130).accessibilityHidden(true)
                VStack(spacing: 12) { Count("Wide", $width, 1...12, "feet"); Count("Long", $length, 1...40, "feet") }
            }
        }
    }
}
struct Count: View {
    let name: String; @Binding var value: Double; let range: ClosedRange<Double>, unit: String, step: Double, say: ((Double) -> String)?
    init(_ n: String, _ v: Binding<Double>, _ r: ClosedRange<Double>, _ u: String, step: Double = 1, say: ((Double) -> String)? = nil) { name = n; _value = v; range = r; unit = u; self.step = step; self.say = say }
    private var shown: String { say?(value) ?? (unit.isEmpty ? "\(Int(value))" : "\(Say.number(value)) \(unit)") }
    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) { Text(name).font(.read(14, .footnote)).foregroundStyle(Ink.sub); Text(shown).font(.mid(20, .title3)).foregroundStyle(Ink.main).contentTransition(.numericText()) }
            Spacer(minLength: 4)
            b("minus", value > range.lowerBound) { value = max(range.lowerBound, value - step) }
            b("plus", value < range.upperBound) { value = min(range.upperBound, value + step) }
        }.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .ignore).accessibilityLabel(name).accessibilityValue(shown).accessibilityAdjustableAction { value = min(range.upperBound, max(range.lowerBound, value + ($0 == .increment ? step : -step))) }
    }
    private func b(_ s: String, _ on: Bool, _ f: @escaping () -> Void) -> some View { Button { withAnimation(.snappy) { f() } } label: { Image(systemName: s).font(.system(size: 16, weight: .bold)).foregroundStyle(on ? Ink.main : Ink.faint).frame(width: 44, height: 44).background(Ink.soft, in: .circle) }.buttonStyle(Press()).disabled(!on).accessibilityIdentifier("\(name)-\(s)") }
}
struct PotPick: View {
    @Binding var pots: Int
    @Binding var gallons: Double
    var body: some View {
        Part("How many pots?") {
            VStack(alignment: .leading, spacing: 18) {
                Count("Pots", Binding { Double(pots) } set: { pots = Int($0) }, 1...30, pots == 1 ? "pot" : "pots")
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach([(1.0, "Small", "1 gallon"), (3.0, "Medium", "3 gallons"), (5.0, "Large", "5 gallons"), (10.0, "Extra large", "10 gallons")], id: \.0) { g, n, s in
                        let on = gallons == g, d = 26 + g.squareRoot() * 14
                        Button { gallons = g } label: { VStack(spacing: 8) { PotShape().fill(on ? Color(hex: 0xC8693C) : Ink.faint).frame(width: d, height: d * 0.92); Text(n).font(on ? .semi(14, .footnote) : .read(14, .footnote)).foregroundStyle(Ink.main).multilineTextAlignment(.center); Text(s).font(.read(13, .caption)).foregroundStyle(Ink.sub) }.frame(maxWidth: .infinity) }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
        }
    }
}
struct PotShape: Shape { func path(in r: CGRect) -> Path { Path { p in p.addRoundedRect(in: .init(x: r.minX, y: r.minY, width: r.width, height: r.height * 0.22), cornerSize: .init(width: 3, height: 3)); p.move(to: .init(x: r.minX + r.width * 0.08, y: r.minY + r.height * 0.22)); p.addLine(to: .init(x: r.maxX - r.width * 0.08, y: r.minY + r.height * 0.22)); p.addLine(to: .init(x: r.maxX - r.width * 0.2, y: r.maxY)); p.addLine(to: .init(x: r.minX + r.width * 0.2, y: r.maxY)); p.closeSubpath() } } }

/// Hours of sun, set by dragging the sun over the garden.
struct SunStep: View {
    @Binding var sun: Double
    let next: () -> Void
    var body: some View {
        Page("", spacing: 26) {
            Headline("How much sun does it get?", "A rough guess is fine. Think of a summer day.")
            SunPick(sun: $sun)
        } foot: { Button("Next", action: next).buttonStyle(MainButton()).accessibilityIdentifier("next") }
    }
}
struct SunPick: View {
    @Binding var sun: Double
    private let picks: [(Double, String, String)] = [(8, "Sun all day", "Nothing shades it. 8 hours or more."), (6, "Sun most of the day", "About 6 hours."), (4, "Half and half", "About 4 hours, often morning sun."), (2, "Mostly shade", "2 hours or less.")]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SunArc(least: sun, best: sun).frame(height: 130).animation(.snappy, value: sun)
            VStack(spacing: 10) { ForEach(picks, id: \.0) { h, n, s in Choice(n, s, on: sun == h) { sun = h }.accessibilityIdentifier("sun-\(Int(h))") } }
            let n = Library.shared.plants.filter { !$0.indoor && ($0.sun?.least ?? 99) <= sun }.count
            Text(n == Library.shared.plants.filter { !$0.indoor }.count ? "Every outdoor plant we know would do well there." : "That suits \(n) of the \(Library.shared.plants.filter { !$0.indoor }.count) outdoor plants we know.").font(.med(16)).foregroundStyle(Ink.greenText)
        }
    }
}
struct LikeStep: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dynamicTypeSize) private var type
    @Binding var likes: [String]
    @Binding var pets: Bool
    let garden: Garden, next: () -> Void
    var action = "Make my plan"
    @State private var all = false
    var body: some View {
        Page("", spacing: 24) {
            Headline("What would you love to grow?", likes.isEmpty ? "Pick a few. Three to six is a good first garden." : "\(Say.capital(Say.words(likes.count))) picked.")
            LikeGrid(likes: $likes, garden: garden, all: all)
            if !all { Button("Show every plant") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()) }
            Toggle(isOn: $pets) { VStack(alignment: .leading, spacing: 2) { Text("I have a cat or dog").font(.semi(17)).foregroundStyle(Ink.main); Text("We’ll warn you about plants that can make them sick.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.tint(Ink.green).padding(16).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)).accessibilityIdentifier("pets")
        } foot: { Button(action, action: next).buttonStyle(MainButton()).disabled(likes.isEmpty).accessibilityIdentifier("next") }
    }
}
struct LikeGrid: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dynamicTypeSize) private var type
    @Binding var likes: [String]
    let garden: Garden, all: Bool
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: type.isAccessibilitySize ? 2 : 3), spacing: 16) {
            ForEach(options) { p in
                let on = likes.contains(p.id)
                Button { if let i = likes.firstIndex(of: p.id) { likes.remove(at: i) } else { likes.append(p.id) } } label: {
                    VStack(spacing: 7) {
                        PhotoView(.asset(p.id)).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 20, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Ink.green, lineWidth: 4) } }
                            .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(.white, Color(hex: 0x137A38)).padding(8) } }
                        Text(p.short).font(on ? .semi(15, .subheadline) : .med(15, .subheadline)).foregroundStyle(Ink.main).multilineTextAlignment(.center)
                    }
                }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("like-\(p.id)")
            }
        }
    }
    private var options: [Plant] {
        let first = ["tomato", "basil", "carrot", "leaf-lettuce", "cucumber", "bell-pepper", "strawberry", "bush-beans", "mint", "sunflower", "zucchini", "cherry-tomato"], inside = ["snake-plant", "pothos", "monstera", "peace-lily", "aloe", "spider-plant", "basil", "mint", "chives"]
        let fits = Library.shared.plants.filter { p in garden.spaces.contains { p.fit($0).works } }, ids = garden.spaces.allSatisfy(\.indoors) ? inside : first
        let top = (likes.filter { !ids.contains($0) } + ids).compactMap { i in fits.first { $0.id == i } }
        return all ? top + fits.filter { p in !top.contains(p) }.sorted { $0.name < $1.name } : top
    }
}

/// The finished plan: the bed with everything in it, and the first date.
struct PlanStep: View {
    @Environment(AppModel.self) private var m
    let plan: Plan, garden: Garden
    let done: (Plan?) -> Void
    var action = "Start with this plan"
    @State private var out: Set<UUID> = []
    var body: some View {
        let rows = plan.rows.filter { !out.contains($0.id) }
        Page("", spacing: 26) {
            if let f = rows.first {
                Headline(f.planting.planned <= m.today ? "You can start today" : "Your first job is \(Say.near(f.planting.planned, from: m.today))", first(rows))
            } else { Headline("Nothing fits yet", "Try other plants, or a sunnier or bigger spot.") }
            ForEach(garden.spaces.filter { s in rows.contains { $0.planting.spaceID == s.id } }) { s in
                let here = rows.filter { $0.planting.spaceID == s.id }
                Part(s.name, note: s.kind == .bed || s.kind == .ground ? "How it could look around \(Say.short(PlanBed.best(here, garden.climate, m.today)))." : nil) {
                    if s.kind == .bed || s.kind == .ground { PlanBed(space: s, rows: here, climate: garden.climate) }
                    VStack(spacing: 10) {
                        ForEach(here) { r in
                            HStack(spacing: 4) {
                                Row(photo: .asset(r.plant.id), title(r, s), when(r), arrow: false)
                                Button { withAnimation(.snappy) { _ = out.insert(r.id) } } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.sub).frame(width: 44, height: 44) }.accessibilityLabel("Leave out \(r.plant.many)")
                            }
                        }
                    }
                }
            }
            if !plan.left.isEmpty { Part("Not this time") { VStack(alignment: .leading, spacing: 12) { ForEach(plan.left) { l in HStack(alignment: .top, spacing: 14) { PhotoView(.asset(l.plant.id)).frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 12)); VStack(alignment: .leading, spacing: 2) { Text(l.plant.name).font(.semi(16)).foregroundStyle(Ink.main); Text(l.why).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true) } } } } }
        } foot: {
            Button(action) { var p = plan; p.rows = rows; done(p) }.buttonStyle(MainButton()).disabled(rows.isEmpty).accessibilityIdentifier("usePlan")
            if action == "Start with this plan" { Button("Start empty instead") { done(nil) }.buttonStyle(TextButton()).accessibilityIdentifier("startEmpty") }
        }
    }
    private func first(_ rows: [Plan.Row]) -> String {
        let d = rows[0].planting.planned, a = rows.filter { $0.planting.planned <= max(d, m.today) }.map(\.plant.many)
        return d <= m.today ? "\(Say.capital(Say.list(a))) can go in now." : "\(rows[0].planting.way.verb(rows[0].plant)): \(Say.list(a))."
    }
    private func title(_ r: Plan.Row, _ s: Space) -> String {
        let same = r.plant.many == r.plant.name.lowercased() || r.plant.many == r.plant.short.lowercased()
        return "\(amount(r, s)) \(same && !(s.kind == .pots && r.planting.count == 1 && r.planting.seedsSown == nil) ? "\(r.plant.one) plants" : r.plant.many)"
    }
    private func amount(_ r: Plan.Row, _ s: Space) -> String { s.kind == .pots && r.planting.count == 1 ? (r.planting.seedsSown.map { "One pot of \($0)" } ?? "One pot of") : "\(r.planting.count)" }
    private func when(_ r: Plan.Row) -> String {
        if r.plant.indoor { return "Any time you like" }
        let eat = r.harvest.map { r.plant.kind == .flower ? "" : ". Pick from \(Say.about($0.from))" } ?? ""
        return "\(r.planting.way.verb(r.plant)) \(Say.near(r.planting.planned, from: m.today))\(eat)"
    }
}
struct PlanBed: View {
    @Environment(AppModel.self) private var m
    let space: Space, rows: [Plan.Row], climate: Climate?
    var body: some View {
        BedPicture(space: space, day: Self.best(rows, climate, m.today), sideways: space.length > space.width, tags: true, extra: rows.map(\.planting), climate: climate, only: true)
    }
    /// The day in the coming year when the most of it is grown.
    static func best(_ rows: [Plan.Row], _ c: Climate?, _ today: Day) -> Day {
        guard let c else { return today + 60 }
        func full(_ d: Day) -> Double { rows.reduce(0) { t, r in t + r.planting.size(on: d, c) * r.planting.spots.reduce(0) { $0 + $1.r * $1.r } } }
        // If something can start soon, show this season. Otherwise the next one.
        let first = rows.map(\.planting.planned).min() ?? today, near = first <= today + 45
        return stride(from: today + 14, through: near ? first + 100 : today + 360, by: 7).max { full($0) < full($1) } ?? today + 60
    }
}
