import SwiftUI
import GardenKit

typealias Note = GardenKit.Entry

/// Which day something happened. Today unless changed.
struct DayPick: View {
    @Environment(AppModel.self) private var m
    let title: String; @Binding var day: Day; var past = true
    var body: some View {
        DatePicker(title, selection: Binding { day.date() } set: { day = Day($0) }, in: past ? Date.distantPast...m.today.date() : m.today.date()...Date.distantFuture, displayedComponents: .date).font(.med(17)).tint(Ink.greenText)
    }
}

// MARK: Add a plant

/// Which plant, where, how many, when. Then what happens next.
struct AddFlow: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State var plant: String?
    @State var spaceID: UUID?
    @State private var way: Way?
    @State private var count: Double?
    @State private var day: Day?
    @State private var already = false
    @State private var far = FarAlong.growing
    @State private var picking = false
    @State private var variety: String?
    var body: some View {
        let p = plant.flatMap { Library.shared[$0] }
        SheetFrame(p.map { "Add \($0.many)" } ?? "Add a plant") {
            if let p { form(p) } else { choose }
        } foot: {
            if let p, let s = space(p) { Button(already ? "Add them" : start(p) <= m.today ? "I’m planting them today" : "Add to my plan") { save(p, s) }.buttonStyle(MainButton()).disabled(!fits(p, s)).accessibilityIdentifier("savePlant") }
        }
        .sheet(isPresented: $picking) { PlantPicker(title: "Which plant?") { plant = $0; picking = false } }
    }
    private var choose: some View {
        VStack(alignment: .leading, spacing: 20) {
            Headline(m.garden.space(spaceID).map { "What goes in the \($0.name.lowercased())?" } ?? "What are you adding?")
            Button { picking = true } label: { Row(symbol: "magnifyingglass", "Find a plant", "Search all 50") }.buttonStyle(Press()).accessibilityIdentifier("findPlant")
            let s = m.garden.space(spaceID), rooms = s.map { [$0] } ?? m.garden.here
            if !rooms.isEmpty, rooms.allSatisfy(\.indoors) { VStack(spacing: 14) { ForEach(Library.shared.plants.filter { p in rooms.contains { p.fit($0).works } }.sorted { ($0.indoor ? 0 : 1, $0.name) < ($1.indoor ? 0 : 1, $1.name) }) { p in Button { plant = p.id } label: { Row(photo: .asset(p.id), p.name, p.blurb) }.buttonStyle(Press()).accessibilityIdentifier("choose-\(p.id)") } } }
            else if let c = m.climate {
                    let a = Picks.now(c, on: m.today, spaces: s.map { [$0] } ?? m.garden.here, likes: m.garden.settings.likes)
                    Part(a.isEmpty ? "Coming up" : "Good right now") { VStack(spacing: 14) { ForEach(a.isEmpty ? Picks.soon(c, on: m.today, spaces: s.map { [$0] } ?? m.garden.here, within: 200) : a) { k in Button { plant = k.plant.id } label: { Row(photo: .asset(k.plant.id), k.plant.name, k.timing.say(m.today).text) }.buttonStyle(Press()).accessibilityIdentifier("choose-\(k.plant.id)") } } }
            }
        }
    }
    private func space(_ p: Plant) -> Space? { m.garden.space(spaceID) ?? m.garden.here.first { p.fit($0) == .good } ?? m.garden.here.first { p.fit($0).works } }
    private func room(_ p: Plant) -> Bool { p.indoor || space(p)?.indoors == true }
    private func how(_ p: Plant) -> Way { if let way { return way }; if room(p), p.ways.contains(.plant) { return .plant }; return m.climate.flatMap { Plan.best(p, $0, on: m.today)?.way } ?? p.ways.first ?? .plant }
    private func number(_ p: Plant, _ s: Space) -> Int { count.map { Int($0) } ?? min(Plan.count(p, in: s), max(1, room(p, s))) }
    private func start(_ p: Plant) -> Day { if let day { return day }; guard !already, let c = m.climate, !room(p) else { return m.today }; return max(m.today, p.timing(c, on: m.today, ways: [how(p)]).window?.from ?? m.today) }
    private func room(_ p: Plant, _ s: Space) -> Int { s.indoors ? 20 : GardenKit.Layout.room(for: p, in: s, m.garden, from: start(p), to: start(p) + 60) }
    private func fits(_ p: Plant, _ s: Space) -> Bool { p.fit(s).works }
    @ViewBuilder private func form(_ p: Plant) -> some View {
        PhotoView(.asset(p.id)).frame(height: 190).clipShape(.rect(cornerRadius: 24, style: .continuous))
        if m.garden.settings.pets, p.pets?.harmful == true { Label("Keep pets away from this one. It can make them sick.", systemImage: "pawprint.fill").font(.med(16)).foregroundStyle(Ink.orangeText).fixedSize(horizontal: false, vertical: true) }
        if m.garden.here.isEmpty { Headline("First, add somewhere to grow"); Button("Add a growing spot") { m.panel = .addSpace }.buttonStyle(MainButton()) } else {
            if let w = m.garden.current.first(where: { $0.plantID == p.id && $0.waiting }), let s = m.garden.space(w.spaceID) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(Say.capital(p.many)) are already on your plan for the \(s.name.lowercased())").font(.mid(21, .title3)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true)
                    Button("I’m planting those today") { m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == w.id }) { g.plantings[i].started = m.today; g.entries.append(GardenKit.Entry(day: m.today, kind: .planted, plantingID: w.id, spaceID: s.id, plantID: p.id)) } }; m.panel = nil; m.go(.planting(w.id), in: .garden); m.say("Done. We’ll tell you what they need and when.") }.buttonStyle(SoftButton()).accessibilityIdentifier("plantPlanned")
                    Text("Or add more below.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub)
                }.padding(16).background(Ink.greenSoft, in: .rect(cornerRadius: 22, style: .continuous))
            }
            Part("Where?") { VStack(spacing: 10) { ForEach(m.garden.here) { s in let f = p.fit(s); Choice(s.name, said(f, p, s), on: space(p)?.id == s.id) { spaceID = s.id; count = nil }.disabled(!f.works).opacity(f.works ? 1 : 0.55).accessibilityIdentifier("in-\(s.name)") } } }
            if space(p) == nil { Text("None of your spots suit \(p.many).").font(.med(16)).foregroundStyle(Ink.orangeText); Button("Add a growing spot") { m.panel = .addSpace }.buttonStyle(SoftButton()) }
            if let s = space(p) {
                if !already, p.ways.filter({ !s.indoors || $0 != .seedIndoors }).count > 1, !p.indoor { Part("How are you starting?") { VStack(spacing: 10) { ForEach(p.ways.filter { !s.indoors || $0 != .seedIndoors }, id: \.self) { w in Choice(w == .plant ? Say.capital(p.plantWord.map { $0.hasSuffix("s") ? $0 : $0 + "s" } ?? "small plants") : w == .seedOutdoors ? "Seeds, straight in the soil" : "Seeds, inside first", w == .plant ? "Bought or already grown" : w == .seedIndoors ? "About \(p.frost?.indoorsWeeks.map { "\($0[0]) to \($0[1])" } ?? "6") weeks inside, then out" : nil, on: how(p) == w) { way = w; day = nil }.accessibilityIdentifier("way-\(w.rawValue)") } } } }
                let r = room(p, s)
                Part("How many?", note: s.indoors ? nil : r <= 0 ? "There’s no room there until something finishes. You can still plan it." : "There’s room for \(r).") { Count("Plants", Binding { Double(number(p, s)) } set: { count = $0 }, 1...200, number(p, s) == 1 ? "plant" : "plants", step: number(p, s) >= 20 ? 4 : 1) }
                Part("When?") {
                    VStack(alignment: .leading, spacing: 14) {
                        Toggle(isOn: $already) { Text("They’re already growing").font(.med(17)).foregroundStyle(Ink.main) }.tint(Ink.green).onChange(of: already) { day = nil }.accessibilityIdentifier("already")
                        if already { if p.asksHowFar { Flow { ForEach(FarAlong.allCases, id: \.self) { f in Pill(text: f.say(p), on: far == f) { far = f }.accessibilityIdentifier("far-\(f.rawValue)") } } } }
                        else { DayPick(title: "Start on", day: Binding { start(p) } set: { day = $0 }, past: false) }
                        if !room(p), !already, let c = m.climate, let t = warning(p, c) { Label(t, systemImage: "exclamationmark.circle.fill").font(.med(15, .subheadline)).foregroundStyle(Ink.orangeText).fixedSize(horizontal: false, vertical: true) }
                        if !already, let c = s.indoors ? Climate.indoors : m.climate, let h = p.harvest(start: start(p), way: how(p), variety: days(p), climate: c), p.kind != .flower { Text("You’d pick from \(Say.about(h.from)).").font(.med(17)).foregroundStyle(Ink.greenText).accessibilityIdentifier("eat") }
                    }
                }
                if !p.varieties.isEmpty { Part("Which kind?", note: "Only if you know it.") { Flow { ForEach(p.varieties, id: \.name) { v in Pill(text: v.name, on: variety == v.name) { variety = variety == v.name ? nil : v.name } } } } }
            }
        }
    }
    private func days(_ p: Plant) -> Int? { p.varieties.first { $0.name == variety }?.days }
    private func said(_ f: Fit, _ p: Plant, _ s: Space) -> String { switch f { case .good: s.size; case .notes(let n): n.joined(separator: " "); case .no(let w): w } }
    private func warning(_ p: Plant, _ c: Climate) -> String? {
        let d = start(p), t = p.timing(c, on: d, ways: [how(p)]); switch t { case .now, .late, .anytime: return nil; case .unknown: return "We don’t have planting dates for this here, so ask locally if now is a good time."; case .soon(let w, _), .later(let w, _): return "That’s outside the usual time. The next good start is \(Say.short(w.from))\(w.from.year > d.year ? ", \(w.from.year)" : "")." }
    }
    private func save(_ p: Plant, _ s: Space) {
        if already {
            var q = p.already(far, in: s, count: number(p, s), on: m.today, among: m.garden); q.variety = variety
            m.change { $0.plantings.append(q) }; m.panel = nil; m.go(.planting(q.id), in: .garden); m.say("Added. We’ll tell you what it needs and when."); return
        }
        let w = how(p), n = number(p, s), d = start(p); var q = Planting(plantID: p.id, variety: variety, varietyDays: days(p), spaceID: s.id, count: n, way: w, planned: d, started: d <= m.today ? d : nil)
        if s.kind == .bed || s.kind == .ground { q.spots = GardenKit.Layout.place(p, count: n, in: s, around: GardenKit.Layout.spots(m.garden, s, from: q.outside, to: q.outside + 60)) ?? [] }
        if s.kind == .pots, (p.spacing ?? 12) < 8 { q.seedsSown = n; q.count = 1 }
        m.change { g in g.plantings.append(q); if q.started != nil { g.entries.append(Note(day: d, kind: .planted, plantingID: q.id, spaceID: s.id, plantID: p.id)) } }
        m.panel = nil; m.go(.planting(q.id), in: .garden); m.say(q.started != nil ? "Added. We’ll tell you what it needs and when." : "Planned. We’ll remind you \(Say.near(d, from: m.today)).")
    }
}

// MARK: Spaces

struct SpaceForm: View {
    @Environment(AppModel.self) private var m
    let id: UUID?
    @State private var kinds: Set<SpaceKind> = [.bed]
    @State private var name = ""
    @State private var width = 4.0
    @State private var length = 8.0
    @State private var pots = 4
    @State private var gallons = 5.0
    @State private var sun = 8.0
    @State private var covered = false
    @State private var sure = false
    /// Growing outside for the first time: we need the town before the dates make sense.
    @State private var asking = false
    @State private var town: Place?
    init(id: UUID?) { self.id = id }
    var body: some View {
        if asking {
            NavigationStack { WhereStep(place: $town, next: { if let town { m.settle(town); save(kinds.first ?? .bed); Task { await m.loadWeather(force: true) } } }, action: "Add it").toolbar { ToolbarItem(placement: .topBarLeading) { Button("Back", systemImage: "chevron.left") { asking = false } } } }
        } else { form }
    }
    private var form: some View {
        let k = kinds.first ?? .bed
        return SheetFrame(id == nil ? "New growing spot" : "Change it") {
            if id == nil { Part("What is it?") { VStack(spacing: 10) { ForEach(SpaceKind.allCases, id: \.self) { x in Choice(x.usualName, x.say, on: k == x) { kinds = [x] }.accessibilityIdentifier("kind-\(x.rawValue)") } } } }
            Part("What do you call it?") { TextField(k.usualName, text: $name).font(.read(18)).padding(.horizontal, 18).frame(minHeight: 54).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("spaceName") }
            if k == .bed || k == .ground { SizePick(width: $width, length: $length) }
            if k == .pots { PotPick(pots: $pots, gallons: $gallons) }
            if k != .sill, k != .room { Part("How much sun does it get?") { SunPick(sun: $sun) }; Toggle(isOn: $covered) { VStack(alignment: .leading, spacing: 2) { Text("Something keeps the rain off").font(.semi(17)).foregroundStyle(Ink.main); Text("A roof, a balcony above or a cover.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.tint(Ink.blue) }
            if id != nil { Button("Remove this spot") { sure = true }.font(.semi(17)).foregroundStyle(Ink.orangeText).frame(minHeight: 44).accessibilityIdentifier("removeSpace") }
        } foot: { let need = m.climate == nil && k != .sill && k != .room; Button(id != nil ? "Save" : need ? "Next" : "Add it") { if need { asking = true } else { save(k) } }.buttonStyle(MainButton()).accessibilityIdentifier("saveSpace") }
        .onAppear { if let s = m.garden.space(id) { kinds = [s.kind]; name = s.name; width = s.width / 12; length = s.length / 12; pots = s.pots; gallons = s.potGallons; sun = [8, 6, 4, 2].min { abs($0 - s.sunHours) < abs($1 - s.sunHours) } ?? 8; covered = s.covered } }
        .confirmationDialog("Remove it from your garden?", isPresented: $sure, titleVisibility: .visible) { Button("Remove", role: .destructive) { m.panel = nil; m.pop(); m.change { g in if let i = g.spaces.firstIndex(where: { $0.id == id }) { g.spaces[i].closed = true; for k in g.plantings.indices where g.plantings[k].spaceID == id && g.plantings[k].ended == nil { g.plantings[k].ended = m.today; g.plantings[k].ending = .removed } } } } } message: { Text("What grew there stays in your past plants.") }
    }
    private func save(_ k: SpaceKind) {
        guard let place = m.garden.place else { return }
        var s = m.garden.space(id) ?? Space(placeID: place.id, name: k.usualName, kind: k); let t = name.trimmingCharacters(in: .whitespaces); s.name = t.isEmpty ? k.usualName : t
        s.width = width * 12; s.length = length * 12; s.pots = pots; s.potGallons = gallons; if k != .sill, k != .room { s.sunHours = sun; s.covered = covered }
        let new = id == nil; m.change { g in if let i = g.spaces.firstIndex(where: { $0.id == s.id }) { g.spaces[i] = s } else { g.spaces.append(s) } }
        m.panel = nil; if new { m.go(.space(s.id), in: .garden) }; m.say(new ? "Added." : "Saved.")
    }
}

// MARK: Plan

struct PlanFlow: View {
    @Environment(AppModel.self) private var m
    @State private var likes: [String]
    @State private var step: Int
    @State private var all = false
    init(food: String?) { let f = food.flatMap { i in Food.all.first { $0.id == i }?.plants }; _likes = State(initialValue: f ?? Drafts.plan ?? []); _step = State(initialValue: f != nil ? 1 : Drafts.planStep) }
    var body: some View {
        let base = m.garden
        if step == 0 {
            SheetFrame(m.inside ? "Choose plants" : "Plan my garden") {
                Headline(m.inside ? "Which plants would you love?" : "What would you love to grow?", likes.isEmpty ? (m.garden.growing.isEmpty ? "Pick a few to start with." : m.inside ? "One or two at a time is plenty." : "We’ll fit it around what’s already growing.") : "\(Say.capital(Say.words(likes.count))) picked.")
                LikeGrid(likes: $likes, garden: base, all: all, pets: base.settings.pets)
                if !all { Button("Show every plant") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()) }
            } foot: { Button("Make my plan") { step = 1 }.buttonStyle(MainButton()).disabled(likes.isEmpty).accessibilityIdentifier("next") }
        } else {
            NavigationStack {
                PlanStep(plan: Plan.make(likes, base, spaces: base.here, on: m.today), garden: base, done: { p in
                    if let p { m.change { g in g.plantings += p.rows.map(\.planting); g.settings.likes.formUnion(likes) }; m.say("Your plan is set.") }
                    m.panel = nil; m.tab = .plan; m.paths[.plan] = []
                }, change: { step = 0 }, action: m.inside ? "Add these to my plants" : "Add this to my garden")
                .navigationTitle("Your plan").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { m.panel = nil }.accessibilityIdentifier("close") }; ToolbarItem(placement: .topBarTrailing) { Button("Change") { step = 0 }.accessibilityIdentifier("changePlan") } }
            }
        }
    }
}

// MARK: What plant is this

struct IdentifyFlow: View {
    @Environment(AppModel.self) private var m
    @State private var photo: String?
    @State private var image: UIImage?
    @State private var found: Bool?
    @State private var picking = false
    var body: some View {
        SheetFrame("What plant is this?") {
            if let shown = image {
                Headline(found == nil ? "Looking" : found == true ? "Tap the leaf on your photo" : "Your iPhone couldn’t name this one", found == nil ? nil : found == true ? "Your iPhone shows what it thinks the plant is. Then find it here." : "Try a closer photo of one leaf or a flower. Or look through our pictures.")
                LookUpPhoto(image: shown, found: $found).frame(height: 380).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 26, style: .continuous)).id(photo)
                if found != nil { Button("Find it by name") { picking = true }.buttonStyle(MainButton()).accessibilityIdentifier("findName") }
                PhotoPick(name: .constant(photo), height: 0.01) { image = $0; found = nil; photo = UUID().uuidString }.frame(height: 60, alignment: .bottom).clipped()
            } else {
                Headline("Take a photo of one leaf or flower", Eyes.canLookUp ? "Your iPhone can name many plants by itself. Nothing is sent to us." : "This phone can’t name plants from photos. You can still find yours by looking through our pictures.")
                if Eyes.canLookUp { PhotoPick(name: $photo) { image = $0; found = nil } } else { PhotoView(.asset("monstera")).frame(height: 230).clipShape(.rect(cornerRadius: 24, style: .continuous)) }
            }
            Part("Or look through pictures") {
                VStack(spacing: 14) { ForEach([(Kind.vegetable, "Vegetables", "bush-beans"), (.herb, "Herbs", "basil"), (.fruit, "Fruit", "raspberry"), (.flower, "Flowers", "zinnia"), (.indoor, "Houseplants", "pothos")], id: \.1) { k, n, p in NavigationLink(value: Route.browse(k.rawValue)) { Row(photo: .asset(p), n) }.buttonStyle(Press()) } }
            }
        } foot: { EmptyView() }
        .sheet(isPresented: $picking) { PlantPicker(title: "Which plant is it?") { i in picking = false; m.panel = nil; m.go(.plant(i), in: .explore) } }
    }
}

// MARK: Seed packets

struct PacketFlow: View {
    @Environment(AppModel.self) private var m
    @State private var photo: String?
    @State private var busy = false
    @State private var facts: PacketFacts? = Drafts.facts
    @State private var plant: String? = Drafts.facts?.plantID
    @State private var variety = Drafts.facts?.variety ?? ""
    @State private var year = Double(Drafts.facts?.year ?? 0)
    @State private var picking = false
    @State private var amount = "Full"
    var body: some View {
        SheetFrame("Seed packet") {
            if let f = facts {
                Headline(f.found == 0 ? "We couldn’t read much" : "Is this right?", f.found == 0 ? "Fill in what you know. A sharper photo of the back can help." : "We read \(Say.count(f.found, "thing")) from the packet. Fix anything that’s off.")
                if let photo { PhotoView(Picture(photo)).frame(height: 190).clipShape(.rect(cornerRadius: 22, style: .continuous)) }
                Button { picking = true } label: { Row(photo: plant.map { .asset($0) }, symbol: plant == nil ? "leaf" : nil, plant.flatMap { Library.shared[$0]?.name } ?? "Which plant is it?", plant == nil ? "Tap to choose" : "Tap to change") }.buttonStyle(Press()).accessibilityIdentifier("packetPlant")
                VStack(alignment: .leading, spacing: 8) { Text("Kind").font(.read(15, .subheadline)).foregroundStyle(Ink.sub); TextField("Not needed", text: $variety).font(.read(18)).padding(.horizontal, 16).frame(minHeight: 52).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("packetKind") }
                Count("Packed for", $year, 2010...Double(m.today.year + 1), "")
                VStack(alignment: .leading, spacing: 8) { Text("How much is left?").font(.read(15, .subheadline)).foregroundStyle(Ink.sub); HStack(spacing: 8) { ForEach(["Full", "Half", "A few"], id: \.self) { a in Pill(text: a, on: amount == a) { amount = a } } } }
                if f.days != nil || f.depth != nil || f.spacing != nil || f.sprout != nil {
                    Part("From the packet") { VStack(alignment: .leading, spacing: 12) {
                        if let d = f.days { fact("Time to food", f.daysHigh.map { "\(d) to \($0) days" } ?? "\(d) days") }
                        if let d = f.depth { fact("How deep", Say.inches(d)) }; if let d = f.spacing { fact("Room between", Say.inches(d)) }
                        if let d = f.sprout { fact("Comes up in", "\(d[0]) to \(d[1]) days") }; if let s = f.sun { fact("Sun", s) }
                    } }
                }
                if let c = m.climate, let p = plant.flatMap({ Library.shared[$0] }) { let t = p.timing(c, on: m.today).say(m.today); Label { Text("Planting time here: \(t.text.small)").font(.med(16)) } icon: { Image(systemName: "calendar") }.foregroundStyle(t.color) }
            } else {
                Headline("Take a photo of the packet", "Front or back, whichever has more words. Your phone reads it, nothing is sent anywhere.")
                PhotoView(.asset("seedtray")).frame(height: 220).clipShape(.rect(cornerRadius: 24, style: .continuous))
                PhotoPick(name: $photo) { read($0) }
                if busy { ProgressView("Reading").frame(maxWidth: .infinity) }
                if m.garden.example { Button("Try it with a sample packet") { use(PacketReader.read(Example.packet, today: m.today.year)) }.buttonStyle(TextButton()).accessibilityIdentifier("samplePacket") }
                Button("Type it in instead") { use(PacketFacts()) }.buttonStyle(TextButton()).accessibilityIdentifier("typePacket")
            }
        } foot: {
            if facts != nil { Button("Put it in my seed box") { save() }.buttonStyle(MainButton()).disabled(plant == nil).accessibilityIdentifier("saveSeed") }
        }
        .onAppear { if year < 2010 { year = Double(m.today.year) } }
        .sheet(isPresented: $picking) { PlantPicker(title: "Which plant?") { plant = $0; picking = false } }
    }
    private func fact(_ a: String, _ b: String) -> some View { HStack { Text(a).font(.read(16)).foregroundStyle(Ink.sub); Spacer(); Text(b).font(.semi(16)).foregroundStyle(Ink.main) } }
    private func read(_ i: UIImage) { busy = true; Task { let w = await Eyes.words(i); busy = false; use(PacketReader.read(w, today: m.today.year)) } }
    private func use(_ f: PacketFacts) { facts = f; plant = f.plantID; variety = f.variety ?? ""; year = Double(f.year ?? m.today.year) }
    private func save() {
        guard let p = plant.flatMap({ Library.shared[$0] }) else { return }; let v = variety.trimmingCharacters(in: .whitespaces)
        var s = SeedPacket(plantID: p.id, name: p.name, variety: v.isEmpty ? nil : v, company: facts?.company, year: Int(year)); s.amount = amount; s.days = facts?.days; s.depth = facts?.depth; s.spacing = facts?.spacing; s.sproutDays = facts?.sprout; s.photo = photo
        m.change { $0.seeds.append(s) }; m.panel = nil; if m.paths[.garden]?.last != .seeds { m.go(.seeds, in: .garden) }; m.say("In your seed box.")
    }
}
struct SeedPanel: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var testing = false
    @State private var sown = 10.0
    @State private var came = 7.0
    var body: some View {
        if let s = m.garden.seeds.first(where: { $0.id == id }), let p = s.plantID.flatMap({ Library.shared[$0] }) {
            SheetFrame("Seeds") {
                PhotoView(s.photo.map { Picture($0) } ?? .asset(p.id)).frame(height: 200).clipShape(.rect(cornerRadius: 24, style: .continuous))
                Headline([s.name, s.variety].compactMap { $0 }.joined(separator: ", "), [s.company, "packed for \(String(s.year))"].compactMap { $0 }.joined(separator: ", "))
                if let c = m.climate { let t = p.timing(c, on: m.today, ways: [.seedOutdoors, .seedIndoors]); Part("Planting time: \(t.say(m.today).text.small)") { PlantYear(plant: p, climate: c, year: m.today.year, today: m.today) } }
                Part("How much is left?") { Flow { ForEach(["Full", "Half", "A few", "Empty"], id: \.self) { a in Pill(text: a, on: s.amount == a) { edit { $0.amount = a } } } } }
                Part(s.sown == nil ? "Not sure they still work?" : "\(Int((Double(s.came ?? 0) / Double(max(1, s.sown!)) * 100).rounded()))% came up last time", note: s.sown == nil ? "Fold ten seeds in a damp paper towel, keep it warm in a bag, and count what sprouts." : "\(s.came ?? 0) of \(s.sown!) seeds.") {
                    if testing { VStack(spacing: 14) { Count("Tried", $sown, 1...100, "seeds"); Count("Came up", $came, 0...sown, "seeds"); Button("Save") { edit { $0.sown = Int(sown); $0.came = Int(min(came, sown)) }; testing = false }.buttonStyle(SoftButton()) } } else { Button("I’ve counted") { withAnimation { testing = true } }.buttonStyle(TextButton()).accessibilityIdentifier("counted") }
                }
                Button("Throw it out") { m.panel = nil; m.change { $0.seeds.removeAll { $0.id == id } } }.font(.semi(17)).foregroundStyle(Ink.orangeText).frame(minHeight: 44)
            } foot: { Button("Plant some") { m.panel = .add(p.id, nil) }.buttonStyle(MainButton()).accessibilityIdentifier("plantSeed") }
        } else { Gone() }
    }
    private func edit(_ f: (inout SeedPacket) -> Void) { m.change { g in if let i = g.seeds.firstIndex(where: { $0.id == id }) { f(&g.seeds[i]) } } }
}

// MARK: Quick logs

struct HarvestPanel: View {
    @Environment(AppModel.self) private var m
    @State var planting: UUID?
    @State private var lb = 0.5
    @State private var pieces = 0.0
    @State private var byCount = false
    @State private var day: Day?
    @State private var photo: String?
    var body: some View {
        let p = m.garden.planting(planting), ps = m.garden.growing.filter { !($0.plant?.indoor ?? true) && $0.plant?.kind != .flower }
        SheetFrame("Log a harvest") {
            if let p {
                PhotoView(.asset(p.plantID)).frame(height: 180).clipShape(.rect(cornerRadius: 24, style: .continuous))
                Headline("How much did you pick?", p.title)
                VStack(spacing: 18) {
                    Text(byCount ? "\(Int(pieces))" : Say.pounds(lb)).font(.head(54, .largeTitle)).foregroundStyle(Ink.orangeText).contentTransition(.numericText()).frame(maxWidth: .infinity).accessibilityIdentifier("amount")
                    if !byCount { Slider(value: $lb, in: 0.0625...10, step: 0.0625).tint(Ink.orange).accessibilityLabel("Pounds").accessibilityValue(Say.pounds(lb)) }
                    HStack(spacing: 8) { ForEach(byCount ? [1.0, 3, 6, 12] : [0.25, 0.5, 1, 2], id: \.self) { v in Pill(text: byCount ? "\(Int(v))" : Say.pounds(v), on: byCount ? pieces == v : abs(lb - v) < 0.01) { withAnimation(.snappy) { if byCount { pieces = v } else { lb = v } } } } }
                    if byCount { Count("How many", $pieces, 1...200, "") }
                    Button(byCount ? "Weigh it instead" : "Count it instead") { byCount.toggle(); if pieces == 0 { pieces = 3 } }.buttonStyle(TextButton())
                }
                DayPick(title: "Picked on", day: Binding { day ?? m.today } set: { day = $0 })
                PhotoPick(name: $photo, height: 200, say: "Add a photo")
            } else {
                Headline("What did you pick?")
                VStack(spacing: 14) { ForEach(ps.sorted { ($0.growth(on: m.today, m.climate(for: $0)).stage == .ready ? 0 : 1) < ($1.growth(on: m.today, m.climate(for: $1)).stage == .ready ? 0 : 1) }) { q in Button { planting = q.id } label: { Row(photo: m.garden.picture(q, on: m.today), q.title, m.standing(q).text) }.buttonStyle(Press()).accessibilityIdentifier("harvest-\(q.plantID)") } }
                if ps.isEmpty { Text("Nothing’s growing yet. Add a plant first.").font(.read(17)).foregroundStyle(Ink.sub) }
            }
        } foot: { if let p { Button("Save") { save(p) }.buttonStyle(MainButton()).accessibilityIdentifier("saveHarvest") } }
    }
    private func save(_ p: Planting) {
        let first = m.garden.lastPicked(p.id) == nil, job = m.jobs.first { $0.kind == .pick && $0.plantings.contains(p.id) }.map { j in j.id.hasPrefix("pick-rain-") ? j.id.dropFirst(10).split(separator: "+").first { $0.contains(p.id.uuidString) }.map(String.init) ?? j.id : j.id }
        m.change { g in g.entries.append(Note(day: day ?? m.today, kind: .picked, plantingID: p.id, spaceID: p.spaceID, plantID: p.plantID, amount: byCount ? nil : lb, pieces: byCount ? Int(pieces) : nil, photo: photo)); if let job { g.marks.append(GardenKit.Mark(job: job, day: m.today, what: .done)) } }
        m.panel = nil; let all = YearBook(m.garden, year: m.today.year, today: m.today).pounds; m.say(first ? "Your first \(p.plant?.many ?? "harvest")!" : byCount ? "Saved." : "Saved. \(Say.pounds(all)) this year.")
    }
}
struct NotePanel: View {
    @Environment(AppModel.self) private var m
    @State var planting: UUID?
    @State private var text = ""
    @State private var photo: String?
    @State private var day: Day?
    var body: some View {
        SheetFrame(m.garden.planting(planting).map { "Note on \($0.title.lowercased())" } ?? "New note") {
            PhotoPick(name: $photo, height: 280)
            TextField("What’s happening?", text: $text, axis: .vertical).font(.read(18)).lineLimit(3...8).padding(18).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)).accessibilityIdentifier("noteText")
            Part("About") { ScrollView(.horizontal) { HStack(spacing: 8) { Pill(text: "The garden", on: planting == nil) { planting = nil }; ForEach(m.garden.growing) { p in Pill(text: p.title, on: planting == p.id) { planting = p.id } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20) }
            DayPick(title: "When", day: Binding { day ?? m.today } set: { day = $0 })
        } foot: { Button("Save") { let p = m.garden.planting(planting), t = text.trimmingCharacters(in: .whitespacesAndNewlines); m.change { $0.entries.append(Note(day: day ?? m.today, kind: photo != nil ? .photo : .note, plantingID: p?.id, spaceID: p?.spaceID, plantID: p?.plantID, text: t.isEmpty ? nil : t, photo: photo)) }; m.panel = nil; m.say("Saved in your journal.") }.buttonStyle(MainButton()).disabled(photo == nil && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityIdentifier("saveNote") }
    }
}
struct WaterPanel: View {
    @Environment(AppModel.self) private var m
    let space: UUID
    @State private var amount = 0.5
    @State private var day: Day?
    var body: some View {
        if let s = m.garden.space(space) {
            let bed = s.kind == .bed || s.kind == .ground
            SheetFrame("Watering") {
                Headline("You watered the \(s.name.lowercased())", bed ? "About how much?" : "We’ll count from today.")
                if bed { VStack(spacing: 10) { ForEach([(0.25, "A little", "Just the top"), (0.5, "A good soak", "Damp a few inches down"), (1.0, "A deep soak", "Damp six inches down")], id: \.0) { a, n, t in Choice(n, "\(t). About \(Say.gallons(Water.gallons(a, s.squareFeet))).", on: amount == a) { amount = a }.accessibilityIdentifier("soak-\(n)") } } }
                DayPick(title: "When", day: Binding { day ?? m.today } set: { day = $0 })
            } foot: { Button("Save") { m.change { g in g.entries.append(Note(day: day ?? m.today, kind: .watered, spaceID: s.id, amount: bed ? amount : nil)); if let j = m.jobs.first(where: { $0.kind == .water && $0.spaceID == s.id }), (day ?? m.today) == m.today { g.marks.append(GardenKit.Mark(job: j.id, day: m.today, what: .done)) } }; m.panel = nil; m.say("Noted. We’ll count that water.") }.buttonStyle(MainButton()).accessibilityIdentifier("saveWater") }
        } else { Gone() }
    }
}
struct HeightPanel: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var inches: Double?
    var body: some View {
        if let p = m.garden.planting(id) {
            let last = m.garden.entries.filter { $0.plantingID == id && $0.kind == .height }.max { $0.day < $1.day }, v = inches ?? last?.amount ?? 12
            SheetFrame("Measure") { Headline("How tall is it now?", last.map { "It was \(Say.inches($0.amount ?? 0)) on \(Say.short($0.day))." }); Count("Height", Binding { v } set: { inches = $0 }, 1...180, "inches"); Slider(value: Binding { min(120, v) } set: { inches = $0.rounded() }, in: 1...120).tint(Ink.green).accessibilityLabel("Height") } foot: { Button("Save") { m.change { $0.entries.append(Note(day: m.today, kind: .height, plantingID: id, spaceID: p.spaceID, plantID: p.plantID, amount: v)) }; m.panel = nil; m.say("Saved.") }.buttonStyle(MainButton()).accessibilityIdentifier("saveHeight") }
        } else { Gone() }
    }
}
struct SproutPanel: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var came: Double?
    @State private var none = false
    var body: some View {
        if let p = m.garden.planting(id), let q = p.plant {
            let sown = Double(max(p.seedsSown ?? 0, p.count)), v = came ?? (sown * 0.8).rounded()
            SheetFrame("Seedlings") {
                PhotoView(Pictures.stage(q.id, .sprout)).frame(height: 230).clipShape(.rect(cornerRadius: 24, style: .continuous))
                if none { Headline("Nothing yet?", "Give it a few more days if the soil’s been cool or dry. Keep the top damp. If nothing shows after that, sow again."); Button("I’ll wait a few more days") { m.change { g in for j in m.jobs where j.kind == .sprouts && j.plantings.first == id { g.marks.append(GardenKit.Mark(job: j.id, day: m.today, what: .later(m.today + 4))) } }; m.panel = nil }.buttonStyle(MainButton()); Button("I’ve sown again") { m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == id }) { g.plantings[i].started = m.today } }; m.panel = nil; m.say("Starting the count again from today.") }.buttonStyle(SoftButton()) } else {
                    Headline("How many \(q.many) came up?", "A rough count is fine.")
                    Text("\(Int(v))").font(.head(60, .largeTitle)).foregroundStyle(Ink.greenText).contentTransition(.numericText()).frame(maxWidth: .infinity)
                    Slider(value: Binding { v } set: { came = $0.rounded() }, in: 0...max(1, sown), step: 1).tint(Ink.green).accessibilityLabel("Came up")
                    Text("Out of \(Int(sown)).").font(.read(16)).foregroundStyle(Ink.sub)
                    Button("Nothing’s up yet") { withAnimation { none = true } }.buttonStyle(TextButton()).accessibilityIdentifier("nothingUp")
                }
            } foot: { if !none { Button("Save") { m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == id }) { g.plantings[i].sprouted = m.today; g.plantings[i].sproutedCount = Int(v); if g.plantings[i].seedsSown == nil { g.plantings[i].seedsSown = Int(sown) } }; g.entries.append(Note(day: m.today, kind: .sprouted, plantingID: id, spaceID: p.spaceID, plantID: q.id, text: "\(Int(v)) of \(Int(sown)) came up")) }; m.panel = nil; m.say("They’re off.") }.buttonStyle(MainButton()).disabled(v < 1).accessibilityIdentifier("saveSprouts") } }
        } else { Gone() }
    }
}
struct CheckPanel: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var feel: Check.Feel?
    @State private var photo: String?
    var body: some View {
        if let t = m.garden.troubles.first(where: { $0.id == id }), let p = m.garden.planting(t.plantingID) {
            let q = t.problemID.flatMap { Library.shared.problem($0) }
            SheetFrame("Another look") {
                Headline("How \(p.plant?.be == "is" ? "does" : "do") your \(p.plant?.many ?? "plant") look now?", q?.watch)
                if let o = t.checks.last(where: { $0.photo != nil }) { VStack(alignment: .leading, spacing: 8) { PhotoView(Picture(o.photo)).frame(height: 190).clipShape(.rect(cornerRadius: 22, style: .continuous)); Text("How it looked \(Say.ago(o.day, from: m.today))").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }
                VStack(spacing: 10) { ForEach([(Check.Feel.better, "Better", "New leaves are clean"), (.same, "About the same", nil), (.worse, "Worse", "It’s spreading")] as [(Check.Feel, String, String?)], id: \.0) { f, n, s in Choice(n, s, on: feel == f) { feel = f }.accessibilityIdentifier("feel-\(f.rawValue)") } }
                PhotoPick(name: $photo, height: 240, say: "Add today’s photo")
                if feel == .worse, let h = q?.getHelp { Text(h).font(.read(16)).foregroundStyle(Ink.main).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Ink.orangeSoft, in: .rect(cornerRadius: 20, style: .continuous)) }
            } foot: { Button("Save") { save(t, q) }.buttonStyle(MainButton()).disabled(feel == nil).accessibilityIdentifier("saveCheck") }
        } else { Gone() }
    }
    private func save(_ t: GardenKit.Trouble, _ q: Problem?) {
        let next = m.today + (feel == .worse ? 3 : q?.checkAgainDays ?? 7), twice = feel == .better && t.checks.last?.feel == .better
        m.change { g in guard let i = g.troubles.firstIndex(where: { $0.id == id }) else { return }; g.troubles[i].checks.append(Check(day: m.today, feel: feel, photo: photo)); g.troubles[i].next = twice ? nil : next; if twice { g.troubles[i].closed = m.today }; if feel == .better { g.entries.append(Note(day: m.today, kind: .better, plantingID: t.plantingID, plantID: g.planting(t.plantingID)?.plantID)) } }
        m.panel = nil; m.say(twice ? "Better twice in a row. All clear." : feel == .worse ? "We’ll ask again in 3 days." : "We’ll ask again \(Say.near(next, from: m.today)).")
    }
}
struct EndPanel: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var how: Ending?
    @State private var text = ""
    var body: some View {
        if let p = m.garden.planting(id) {
            let c = m.climate(for: p)
            SheetFrame("Finished") {
                Headline("How did the \(p.plant?.many ?? "plant") end?")
                VStack(spacing: 10) { ForEach([(Ending.harvested, "It did its job", "Picked or enjoyed"), (.died, "It died", "It happens to everyone"), (.removed, "I pulled it out", nil), (.notSprouted, "It never came up", nil)] as [(Ending, String, String?)], id: \.0) { e, n, s in Choice(n, s, on: how == e) { how = e }.accessibilityIdentifier("end-\(e.rawValue)") } }
                TextField("Anything to remember for next time?", text: $text, axis: .vertical).font(.read(17)).lineLimit(2...5).padding(16).background(Ink.soft, in: .rect(cornerRadius: 18, style: .continuous))
                if let s = m.garden.space(p.spaceID), !s.indoors { let next = Picks.now(c, on: m.today, spaces: [s]).filter { $0.plant.id != p.plantID && $0.timing.window?.way != .seedIndoors }.prefix(3); if !next.isEmpty { Part("What could go there next") { VStack(spacing: 14) { ForEach(next) { k in Row(photo: .asset(k.plant.id), k.plant.name, k.timing.say(m.today).text, arrow: false) } } } } }
            } foot: { Button("Save") { let t = text.trimmingCharacters(in: .whitespacesAndNewlines); m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == id }) { g.plantings[i].ended = m.today; g.plantings[i].ending = how; if g.plantings[i].started == nil { g.plantings[i].started = min(p.planned, m.today) } }; for k in g.troubles.indices where g.troubles[k].plantingID == id { g.troubles[k].closed = g.troubles[k].closed ?? m.today }; g.entries.append(Note(day: m.today, kind: .finished, plantingID: id, spaceID: p.spaceID, plantID: p.plantID, text: t.isEmpty ? nil : t)) }; m.panel = nil; m.say("Moved to your past plants.") }.buttonStyle(MainButton()).disabled(how == nil).accessibilityIdentifier("saveEnd") }
        } else { Gone() }
    }
}
struct TripPanel: View {
    @Environment(AppModel.self) private var m
    @State private var leave = Drafts.trip?.leave
    @State private var back = Drafts.trip?.back
    @State private var helper = Drafts.trip?.helper ?? ""
    var body: some View {
        let a = leave ?? m.today + 3, b = max(a + 1, back ?? a + 7)
        SheetFrame("Going away") {
            Headline("When are you away?", "We’ll work out what to do before you go, and whether someone needs to stop by.")
            VStack(spacing: 14) { DayPick(title: "Leaving", day: Binding { a } set: { leave = $0 }, past: false); DayPick(title: "Back", day: Binding { b } set: { back = $0 }, past: false) }
            Part("Who’s looking after it?", note: "Leave it empty if you don’t have anyone.") { TextField("Name", text: $helper).font(.read(18)).textContentType(.givenName).padding(.horizontal, 18).frame(minHeight: 54).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("helper") }
        } foot: { Button("Show my plan") { let h = helper.trimmingCharacters(in: .whitespaces), t = Trip(leave: a, back: b, helper: h.isEmpty ? nil : h); m.change { $0.trips.append(t) }; m.panel = nil; m.go(.trip(t.id)) }.buttonStyle(MainButton()).accessibilityIdentifier("saveTrip") }
    }
}
struct PlacePanel: View {
    @Environment(AppModel.self) private var m
    @State private var place: Place?
    var body: some View {
        NavigationStack { WhereStep(place: $place, next: { guard var p = place else { return }; if m.climate == nil { m.settle(p) } else { p.name = p.city; m.change { g in g.places.append(p); g.placeID = p.id } }; m.weather = nil; m.panel = nil; m.say("Now showing \(p.city)."); Task { await m.loadWeather(force: true) } }, action: m.climate == nil ? "Use this town" : "Add this place").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { m.panel = nil } } } }
    }
}
struct ExpensePanel: View {
    @Environment(AppModel.self) private var m
    @State private var what = ""
    @State private var cost = ""
    @State private var group = "Seeds"
    @State private var day: Day?
    var body: some View {
        SheetFrame("Bought") {
            Part("What did you buy?") { TextField("Tomato plants", text: $what).font(.read(18)).padding(.horizontal, 18).frame(minHeight: 54).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).accessibilityIdentifier("what") }
            Part("How much was it?") { HStack(spacing: 6) { Text("$").font(.head(34, .largeTitle)).foregroundStyle(Ink.sub); TextField("0", text: $cost).font(.head(34, .largeTitle)).keyboardType(.decimalPad).foregroundStyle(Ink.main).accessibilityIdentifier("cost") }.padding(.horizontal, 18).padding(.vertical, 10).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)) }
            Part("Sort it under") { Flow { ForEach(Expense.groups, id: \.self) { g in Pill(text: g, on: group == g) { group = g } } } }
            DayPick(title: "When", day: Binding { day ?? m.today } set: { day = $0 })
        } foot: { Button("Save") { let t = what.trimmingCharacters(in: .whitespaces); m.change { $0.expenses.append(Expense(day: day ?? m.today, what: t.isEmpty ? group : t, group: group, dollars: Self.number(cost) ?? 0)) }; m.panel = nil; m.say("Saved.") }.buttonStyle(MainButton()).disabled((Self.number(cost) ?? 0) <= 0).accessibilityIdentifier("saveExpense") }
    }
    static func number(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." }) }
}
struct PricesPanel: View {
    @Environment(AppModel.self) private var m
    @State private var text: [String: String] = [:]
    var body: some View {
        let ids = Set(m.garden.plantings.map(\.plantID) + Array(m.garden.settings.prices.keys)).compactMap { Library.shared[$0] }.filter { !$0.indoor && $0.kind != .flower }.sorted { $0.name < $1.name }
        SheetFrame("Store prices") {
            Headline("What would these cost at your store?", "Per pound. Fill in only what you know. We don’t guess prices.")
            VStack(spacing: 14) { ForEach(ids) { p in HStack(spacing: 14) { PhotoView(.asset(p.id)).frame(width: 48, height: 48).clipShape(.rect(cornerRadius: 12, style: .continuous)); Text(p.name).font(.semi(17)).foregroundStyle(Ink.main); Spacer(); HStack(spacing: 2) { Text("$").foregroundStyle(Ink.sub); TextField("0.00", text: Binding { text[p.id] ?? m.garden.settings.prices[p.id].map { String(format: "%.2f", $0) } ?? "" } set: { text[p.id] = $0 }).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70).accessibilityLabel("\(p.name) price") }.font(.med(17)).padding(.horizontal, 14).frame(minHeight: 46).background(Ink.soft, in: .rect(cornerRadius: 14, style: .continuous)) } } }
            if ids.isEmpty { Text("Add some food plants first.").font(.read(17)).foregroundStyle(Ink.sub) }
        } foot: { Button("Save") { m.change { g in for (k, v) in text { g.settings.prices[k] = ExpensePanel.number(v).flatMap { $0 > 0 ? $0 : nil } } }; m.panel = nil; m.say("Saved.") }.buttonStyle(MainButton()).accessibilityIdentifier("savePrices") }
    }
}
