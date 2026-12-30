import SwiftUI
import MapKit
import GardenKit

/// A plant that was here before the app was.
struct Already: Hashable, Identifiable { var id: String, count: Int, far = FarAlong.growing, kind: SpaceKind }
enum StartStep: Hashable { case welcome, space, place, sun, growing, love, plan }
/// Everything answered so far on first open.
struct StartDraft {
    var step = StartStep.welcome, home = Place.unset(), place: Place?
    var kinds: Set<SpaceKind> = [], width = 4.0, length = 8.0, pots = 4, gallons = 5.0, sun = 8.0
    var growing: [Already] = [], likes: [String] = [], pets = false
    var outside: Bool { kinds.contains { $0 != .sill && $0 != .room } }
    /// Only what this gardener needs. Plants that live inside don't ask for a town or the sun.
    var steps: [StartStep] { [.space] + (kinds.isEmpty || outside ? [.place, .sun] : []) + [.growing, .love, .plan] }
    /// The garden these answers make.
    var garden: Garden {
        var g = Garden(); let p = outside ? place ?? home : home
        g.places = [p]; g.placeID = p.id; g.settings.likes = Set(likes); g.settings.pets = pets
        for k in SpaceKind.allCases where kinds.contains(k) {
            var s = Space(id: UUID(uuidString: "00000000-0000-4000-9000-00000000000\(SpaceKind.allCases.firstIndex(of: k)!)")!, placeID: p.id, name: k.usualName, kind: k)
            if k == .bed || k == .ground { s.width = width * 12; s.length = length * 12 }; if k == .pots { s.pots = pots; s.potGallons = gallons }; if !s.indoors { s.sunHours = sun }
            g.spaces.append(s)
        }
        return g
    }
    /// With the plants that are growing already in their places.
    func planted(on d: Day) -> Garden {
        var g = garden
        for a in growing { if let p = Library.shared[a.id], let s = g.spaces.first(where: { $0.kind == a.kind }) ?? g.spaces.first { g.plantings.append(p.already(a.far, in: s, count: a.count, on: d, among: g)) } }
        return g
    }
    /// Where a plant could be, the likeliest first.
    static func homes(_ p: Plant, _ g: Garden) -> [Space] { g.spaces.filter { p.indoor ? $0.indoors : !$0.indoors || p.kind == .herb }.sorted { p.fit($0).works && !p.fit($1).works } }
}

/// First open to first plan. What you have comes first, and nobody is asked for more than their plants need.
struct StartFlow: View {
    @Environment(AppModel.self) private var m
    @State private var d = Drafts.begin ?? StartDraft()
    var body: some View {
        NavigationStack {
            Group {
                switch d.step {
                case .welcome: Welcome(next: { d.step = .space }, example: { m.showExample() })
                case .space: SpaceStep(kinds: $d.kinds, width: $d.width, length: $d.length, pots: $d.pots, gallons: $d.gallons, next: next)
                case .place: WhereStep(place: $d.place, next: next)
                case .sun: SunStep(sun: $d.sun, next: next)
                case .growing: GrowingStep(growing: $d.growing, garden: d.garden, next: next)
                case .love: LikeStep(likes: $d.likes, pets: $d.pets, garden: d.planted(on: m.today), next: next, skip: d.growing.isEmpty ? nil : { finish(nil) })
                case .plan: PlanStep(plan: Plan.make(d.likes, d.planted(on: m.today), spaces: d.garden.spaces, on: m.today), garden: d.planted(on: m.today), done: finish, change: { d.step = .love })
                }
            }
            .toolbar {
                if let i = d.steps.firstIndex(of: d.step) {
                    ToolbarItem(placement: .topBarLeading) { Button("Back", systemImage: "chevron.left") { d.step = i == 0 ? .welcome : d.steps[i - 1] }.accessibilityIdentifier("back") }
                    ToolbarItem(placement: .principal) { HStack(spacing: 5) { ForEach(d.steps.indices, id: \.self) { k in Capsule().fill(k <= i ? Ink.green : Ink.line).frame(width: 24, height: 5) } }.accessibilityElement().accessibilityLabel("Step \(i + 1) of \(d.steps.count)") }
                }
            }
            .animation(.snappy, value: d.step)
        }
    }
    private func next() {
        // Someone who comes back and changes where they grow shouldn't keep plants that no longer have a home.
        let g = d.garden
        d.growing = d.growing.compactMap { a in guard let p = Library.shared[a.id], let s = StartDraft.homes(p, g).first else { return nil }; var a = a; if !d.kinds.contains(a.kind) { a.kind = s.kind }; return a }
        d.likes.removeAll { i in d.growing.contains { $0.id == i } || !(Library.shared[i].map { p in g.spaces.contains { p.fit($0).works } } ?? false) }
        if let i = d.steps.firstIndex(of: d.step), i + 1 < d.steps.count { d.step = d.steps[i + 1] }
    }
    private func finish(_ p: Plan?) {
        var g = d.planted(on: m.today); var ids: [UUID: UUID] = [:]
        for i in g.spaces.indices { let n = UUID(); ids[g.spaces[i].id] = n; g.spaces[i].id = n }
        if let p { g.plantings += p.rows.map(\.planting) }
        for i in g.plantings.indices { g.plantings[i].spaceID = ids[g.plantings[i].spaceID] ?? g.plantings[i].spaceID }
        // What has no dates here is kept, so it's easy to find again.
        g.settings.saved.formUnion(p?.left.filter { $0.reason == .dates }.map(\.plant.id) ?? [])
        m.garden = g; m.change { _ in }; m.phase = .ready; m.tab = .today; Task { await m.loadWeather(force: true) }
    }

    /// Says what the app is and what it does for someone, before asking for anything.
    struct Welcome: View {
        @Environment(\.dynamicTypeSize) private var type
        let next: () -> Void, example: () -> Void
        var body: some View {
            let words = VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(Brand.name).font(.semi(17)).foregroundStyle(Ink.greenText).accessibilityIdentifier("appName")
                    Text("Know what your plants need, and when").font(.head(31, .largeTitle)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 13) {
                    line("calendar", Ink.green, "What to plant in your area, and the best days for it")
                    line("drop.fill", Ink.blue, "When to water, outside and on the windowsill")
                    line("cross.case.fill", Ink.orange, "What’s wrong with a sick plant, and what to do")
                }
            }.padding(.horizontal, 24).padding(.top, 24).frame(maxWidth: .infinity, alignment: .leading)
            let buttons = VStack(spacing: 10) {
                Button("Set up my plants", action: next).buttonStyle(MainButton()).accessibilityIdentifier("begin")
                Button("Look around an example first", action: example).buttonStyle(SoftButton()).accessibilityIdentifier("tryExample")
                Text("No account. Your garden stays on this phone.").font(.read(14, .footnote)).foregroundStyle(Ink.sub).multilineTextAlignment(.center)
            }.padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 10)
            VStack(spacing: 0) {
                PhotoView(.asset("welcome"), showCredit: true).frame(minHeight: type.isAccessibilitySize ? 120 : 200, maxHeight: type.isAccessibilitySize ? 150 : .infinity).ignoresSafeArea(edges: .top)
                Group { if type.isAccessibilitySize { ScrollView { words } } else { words } }.background(Ink.page, in: .rect(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)).padding(.top, -28)
                buttons
            }.background(Ink.page)
        }
        private func line(_ s: String, _ c: Color, _ t: String) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 14) { Image(systemName: s).font(.system(size: 19, weight: .semibold)).foregroundStyle(c).frame(width: 28); Text(t).font(.med(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) }.accessibilityElement(children: .combine)
        }
    }
}
extension SpaceKind {
    var usualName: String { switch self { case .bed: "Raised bed"; case .pots: "Pots"; case .ground: "Garden plot"; case .sill: "Windowsill"; case .room: "House" } }
    var say: String { switch self { case .bed: "A box of soil"; case .pots: "Patio, balcony or steps"; case .ground: "Straight in the soil"; case .sill: "Herbs by the window"; case .room: "Houseplants, any room" } }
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
                .onAppear { if let p = Drafts.place, place == nil { place = p; text = p.state == "MO" ? "65101" : p.city } }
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
                    Part("It hardly ever freezes in \(place.city)", note: "You can grow almost all year. We use planting dates published for your area.") { SeasonBand(climate: c, lat: place.lat, today: today) }
                } else {
                    Part("We found \(place.city)", note: "We couldn’t find published planting dates for this area, so we won’t guess. Watering, care, layout and help with problems all work.") { EmptyView() }
                }
                if place.state == "HI", c.calendar != nil { Text(c.calendarID == "hi-upland" ? "These are the University of Hawaii’s dates for gardens above 2,000 feet." : "These are the University of Hawaii’s dates for gardens below 2,000 feet.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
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
            Headline("Where do you grow, or want to?", "Pick all that fit. You can add more later.")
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
/// What's in the ground or on the shelf before the app was. Easy to skip.
struct GrowingStep: View {
    @Environment(\.dynamicTypeSize) private var type
    @Binding var growing: [Already]
    let garden: Garden, next: () -> Void
    @State private var all = false
    var body: some View {
        Page("", spacing: 24) {
            Headline(garden.allInside ? "Which plants do you have?" : "Is anything growing already?", growing.isEmpty ? "Tap what you have and we’ll look after it from today. Nothing yet is fine too." : "\(Say.capital(Say.words(growing.count))) picked.")
            PlantGrid(plants: options, on: { i in growing.contains { $0.id == i } }) { p in
                if let i = growing.firstIndex(where: { $0.id == p.id }) { growing.remove(at: i) } else if let s = StartDraft.homes(p, garden).first { growing.append(Already(id: p.id, count: p.indoor ? 1 : min(Plan.count(p, in: s), 12), kind: s.kind)) }
            }
            if !all { Button("Show every plant") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()).accessibilityIdentifier("everyPlant") } else { Text("These are all the plants we know well enough to help with so far.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
            if !growing.isEmpty { Part("A little about each", note: "A rough answer is fine.") { VStack(alignment: .leading, spacing: 20) { ForEach($growing) { $a in AboutOne(a: $a, garden: garden); if a.id != growing.last?.id { Rule() } } } } }
        } foot: { Button(growing.isEmpty ? "Nothing yet" : "Next", action: next).buttonStyle(MainButton()).accessibilityIdentifier("next") }
    }
    private var options: [Plant] {
        let out = ["tomato", "cherry-tomato", "bell-pepper", "cucumber", "leaf-lettuce", "strawberry", "basil", "kale", "rosemary", "zucchini", "marigold", "garlic"], inside = ["pothos", "snake-plant", "monstera", "spider-plant", "peace-lily", "zz-plant", "aloe"], herbs = ["basil", "mint", "chives"]
        let mine = Library.shared.plants.filter { !StartDraft.homes($0, garden).isEmpty }, some = garden.spaces.contains { !$0.indoors }, room = garden.spaces.contains(where: \.indoors)
        let ids = some && room ? Array(out.prefix(6)) + ["basil", "pothos", "snake-plant", "monstera", "spider-plant", "peace-lily"] : some ? out : inside + (garden.spaces.contains { $0.kind == .sill } ? herbs : [])
        let top = (ids + growing.map(\.id).filter { !ids.contains($0) }).compactMap { i in mine.first { $0.id == i } }
        return all ? top + mine.filter { !top.contains($0) }.sorted { $0.name < $1.name } : top
    }
    /// How many, how far along and where, for one of them.
    struct AboutOne: View {
        @Binding var a: Already
        let garden: Garden
        var body: some View {
            if let p = Library.shared[a.id] {
                let homes = StartDraft.homes(p, garden)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) { PhotoView(.asset(p.id)).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 14, style: .continuous)); Count(p.name, Binding { Double(a.count) } set: { a.count = Int($0) }, 1...200, a.count == 1 ? "plant" : "plants", step: a.count >= 20 ? 4 : 1) }
                    if p.asksHowFar { Flow { ForEach(FarAlong.allCases, id: \.self) { f in Pill(text: f.say(p), on: a.far == f) { a.far = f }.accessibilityIdentifier("far-\(p.id)-\(f.rawValue)") } } }
                    if homes.count > 1 { Flow { ForEach(homes) { s in Pill(text: s.name, on: a.kind == s.kind) { a.kind = s.kind } } } }
                }
            }
        }
    }
}
extension FarAlong { func say(_ p: Plant) -> String { switch self { case .small: "Still small"; case .growing: "Growing well"; case .picking: p.kind == .flower ? "In flower" : "Picking already" } } }

struct LikeStep: View {
    @Environment(AppModel.self) private var m
    @Binding var likes: [String]
    @Binding var pets: Bool
    let garden: Garden, next: () -> Void
    var skip: (() -> Void)?
    @State private var all = false
    var body: some View {
        Page("", spacing: 24) {
            Headline(skip == nil ? "What would you love to grow?" : "What else would you love to grow?", likes.isEmpty ? (garden.allInside ? "Pick one or two to start with." : "Pick a few. Three to six is a good first garden.") : "\(Say.capital(Say.words(likes.count))) picked.")
            LikeGrid(likes: $likes, garden: garden, all: all, pets: pets)
            if !all { Button("Show every plant") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()) }
            Toggle(isOn: $pets) { VStack(alignment: .leading, spacing: 2) { Text("I have a cat or dog").font(.semi(17)).foregroundStyle(Ink.main); Text("We’ll mark plants that can make them sick.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.tint(Ink.green).padding(16).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)).accessibilityIdentifier("pets")
        } foot: {
            Button("Make my plan", action: next).buttonStyle(MainButton()).disabled(likes.isEmpty).accessibilityIdentifier("next")
            if let skip { Button("Just the plants I have", action: skip).buttonStyle(TextButton()).accessibilityIdentifier("justMine") }
        }
    }
}
/// Pictures of plants to tap, with a tick on the picked ones.
struct PlantGrid: View {
    @Environment(\.dynamicTypeSize) private var type
    let plants: [Plant], on: (String) -> Bool
    var note: (Plant) -> String? = { _ in nil }
    let tap: (Plant) -> Void
    init(plants: [Plant], on: @escaping (String) -> Bool, note: @escaping (Plant) -> String? = { _ in nil }, tap: @escaping (Plant) -> Void) { self.plants = plants; self.on = on; self.note = note; self.tap = tap }
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: type.isAccessibilitySize ? 2 : 3), spacing: 16) {
            ForEach(plants) { p in
                let on = on(p.id)
                Button { tap(p) } label: {
                    VStack(spacing: 7) {
                        PhotoView(.asset(p.id)).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 20, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Ink.green, lineWidth: 4) } }
                            .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(.white, Color(hex: 0x137A38)).padding(8) } }
                        VStack(spacing: 1) { Text(p.short).font(on ? .semi(15, .subheadline) : .med(15, .subheadline)).foregroundStyle(Ink.main); if let n = note(p) { Text(n).font(.med(13, .caption)).foregroundStyle(Ink.orangeText) } }.multilineTextAlignment(.center)
                    }
                }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("like-\(p.id)")
            }
        }
    }
}
struct LikeGrid: View {
    @Environment(AppModel.self) private var m
    @Binding var likes: [String]
    let garden: Garden, all: Bool
    var pets = false
    var body: some View {
        if options.isEmpty { Text("Nothing we know grows well with that little sun. Go back and check the sun, or add a windowsill.").font(.med(17)).foregroundStyle(Ink.orangeText).fixedSize(horizontal: false, vertical: true) }
        PlantGrid(plants: options, on: { likes.contains($0) }, note: note) { p in if let i = likes.firstIndex(of: p.id) { likes.remove(at: i) } else { likes.append(p.id) } }
    }
    /// Said before someone picks it, not after.
    private func note(_ p: Plant) -> String? {
        if pets, p.pets?.harmful == true { return "Not safe for pets" }
        guard !p.indoor, let c = garden.climate, c.hasDates, !garden.spaces.contains(where: { $0.indoors && p.fit($0).works }) else { return nil }
        return p.timing(c, on: m.today) == .unknown ? "No dates here yet" : nil
    }
    private var options: [Plant] {
        let first = ["tomato", "basil", "carrot", "leaf-lettuce", "cucumber", "bell-pepper", "strawberry", "bush-beans", "mint", "sunflower", "zucchini", "cherry-tomato"], inside = ["snake-plant", "pothos", "monstera", "peace-lily", "aloe", "spider-plant", "basil", "mint", "chives"]
        let have = Set(garden.growing.map(\.plantID)), fits = Library.shared.plants.filter { p in !have.contains(p.id) && garden.spaces.contains { p.fit($0).works } }
        let ids = garden.spaces.allSatisfy(\.indoors) ? inside : garden.spaces.contains(where: \.indoors) ? Array(first.prefix(9)) + ["snake-plant", "pothos", "monstera"] : first
        let top = (likes.filter { !ids.contains($0) } + ids).compactMap { i in fits.first { $0.id == i } }
        return all ? top + fits.filter { p in !top.contains(p) }.sorted { $0.name < $1.name } : top
    }
}

/// The finished plan: the bed with everything in it, and the first date.
struct PlanStep: View {
    @Environment(AppModel.self) private var m
    let plan: Plan, garden: Garden
    let done: (Plan?) -> Void
    /// Back to picking plants.
    let change: () -> Void
    var action = "Start with this plan"
    @State private var out: Set<UUID> = []
    private var first: Bool { action == "Start with this plan" }
    var body: some View {
        let rows = plan.rows.filter { !out.contains($0.id) }
        Page("", spacing: 26) {
            if let f = rows.first {
                Headline(title(f), start(rows))
            } else { Headline(none.title, none.why) }
            ForEach(garden.spaces.filter { s in rows.contains { $0.planting.spaceID == s.id } }) { s in
                let here = rows.filter { $0.planting.spaceID == s.id }
                Part(s.name, note: s.kind == .bed || s.kind == .ground ? "How it could look around \(Say.short(PlanBed.best(here, garden.climate, m.today)))." : nil) {
                    if s.kind == .bed || s.kind == .ground { PlanBed(space: s, rows: here, climate: garden.climate) }
                    VStack(spacing: 10) {
                        ForEach(here) { r in
                            HStack(spacing: 4) {
                                Row(photo: .asset(r.plant.id), title(r, s), when(r, s), arrow: false)
                                Button { withAnimation(.snappy) { _ = out.insert(r.id) } } label: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.sub).frame(width: 44, height: 44) }.accessibilityLabel("Leave out \(r.plant.many)")
                            }
                        }
                    }
                }
            }
            if !plan.left.isEmpty { Part(rows.isEmpty ? "What you picked" : "Not in this plan") { VStack(alignment: .leading, spacing: 12) { ForEach(plan.left) { l in HStack(alignment: .top, spacing: 14) { PhotoView(.asset(l.plant.id)).frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 12)); VStack(alignment: .leading, spacing: 2) { Text(l.plant.name).font(.semi(16)).foregroundStyle(Ink.main); Text(l.why).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true) } } } } }
        } foot: {
            if rows.isEmpty {
                if nowhere { Button("Start without dates") { done(plan) }.buttonStyle(MainButton()).accessibilityIdentifier("startWithout"); Button("Pick other plants", action: change).buttonStyle(TextButton()).accessibilityIdentifier("pickOthers") }
                else { Button("Pick other plants", action: change).buttonStyle(MainButton()).accessibilityIdentifier("pickOthers"); if first { Button("Start without a plan") { done(plan) }.buttonStyle(TextButton()).accessibilityIdentifier("startWithout") } else if plan.left.contains(where: { $0.reason != .dates }) { Button("Add a growing spot") { m.panel = .addSpace }.buttonStyle(TextButton()) } }
            } else {
                Button(action) { var p = plan; p.rows = rows; done(p) }.buttonStyle(MainButton()).accessibilityIdentifier("usePlan")
                if first { Button(garden.growing.isEmpty ? "Start empty instead" : "Just the plants I have") { done(nil) }.buttonStyle(TextButton()).accessibilityIdentifier("startEmpty") }
            }
        }
    }
    /// No published dates for anything here, so picking other plants wouldn't help.
    private var nowhere: Bool { garden.climate?.hasDates == false && !garden.allInside && plan.left.contains { $0.reason == .dates } }
    /// Why there is nothing in the plan, in the order that helps most.
    private var none: (title: String, why: String) {
        let city = garden.place?.known == true ? garden.place!.city : "your area", dates = plan.left.filter { $0.reason == .dates }, room = plan.left.filter { $0.reason == .room }
        if !plan.rows.isEmpty { return ("You took everything out", "Pick other plants, or start without a plan and add them one at a time.") }
        if nowhere { return ("We don’t have planting dates for \(city)", "We only use dates published by a university or its garden experts, and found none for your area. Your county’s extension office gives free local garden advice and can tell you when. Tell us the day you plant, and we’ll take it from there.") }
        if !dates.isEmpty, dates.count == plan.left.count { return ("No planting dates for \(dates.count == 1 ? "this one" : "these") in \(city) yet", "We won’t guess. Other plants do have dates here, and you can still add \(Say.list(dates.map(\.plant.many))) yourself any time.") }
        if !room.isEmpty { return ("Your garden is full", "There’s no room for \(Say.list(room.map(\.plant.many))) until something finishes. Pick smaller plants\(first ? "." : ", or add another spot.")") }
        return ("These don’t suit your spot", "Here’s why for each. Pick others that do, or \(first ? "go back and check the sun and size." : "add another spot.")")
    }
    private func title(_ f: Plan.Row) -> String {
        if garden.allInside { return "Any day is a good day to start" }
        return f.planting.planned <= m.today ? "You can start today" : "Your first job is \(Say.near(f.planting.planned, from: m.today))"
    }
    private func start(_ rows: [Plan.Row]) -> String {
        if garden.allInside { let a = rows.map { $0.plant.indoor ? "a \($0.plant.one)" : "a pot of \($0.plant.many)" }; return "Bring home \(Say.list(a)). We’ll tell you when to water." }
        let d = rows[0].planting.planned, a = rows.filter { $0.planting.planned <= max(d, m.today) }.map(\.plant.many)
        return d <= m.today ? "\(Say.capital(Say.list(a))) can go in now." : "\(rows[0].planting.way.verb(rows[0].plant)): \(Say.list(a))."
    }
    private func title(_ r: Plan.Row, _ s: Space) -> String {
        if s.indoors { return r.plant.indoor ? "One \(r.plant.one)" : "One pot of \(r.plant.many)" }
        if s.kind == .pots, r.planting.count == 1 { return "\(r.planting.seedsSown.map { "One pot of \($0)" } ?? "One pot of") \(r.plant.many)" }
        if r.planting.count == 1 { return "1 \(r.plant.one) plant" }
        return "\(r.planting.count) \(r.plant.many == r.plant.name.lowercased() || r.plant.many == r.plant.short.lowercased() ? "\(r.plant.one) plants" : r.plant.many)"
    }
    private func when(_ r: Plan.Row, _ s: Space) -> String {
        let eat = r.harvest.map { r.plant.kind == .flower ? "" : ". Pick from \(Say.about($0.from))" } ?? ""
        if s.indoors { return "Any time you like\(eat)" }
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
