#if DEBUG
import SwiftUI
import GardenKit

/// Used only by tests and for taking pictures. Never part of the app people get.
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static func has(_ s: String) -> Bool { args.contains(s) }
    static func value(_ s: String) -> String? { args.firstIndex(of: s).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
    static func model() -> AppModel {
        guard has("-test") else { return AppModel() }
        let s = Store(file: Store.folder.appending(path: "test.json")); if has("-clean") { try? FileManager.default.removeItem(at: s.file) }
        return AppModel(store: s, now: value("-now").map { date($0) })
    }
    /// Local time, so the pictures say the same on every machine.
    static func date(_ s: String) -> Date { let f = DateFormatter(); f.locale = .init(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; return f.date(from: s) ?? .now }
    /// True when the app was opened straight into a state and must not load anything itself.
    static func run(_ m: AppModel) async -> Bool {
        guard has("-test") else { return false }
        if has("-tall") { await Tall.run(); return true }
        guard has("-example") else { return false }
        if let n = value("-shot"), let s = Gallery.all.first(where: { $0.name == n }) { s.go(m) } else { m.showExample() }
        return true
    }
}

/// Every screen worth a picture, by name.
struct Shot {
    var name: String, tab = MainTab.today, routes: [Route] = [], panel: Panel?, day = Example.summer, frost = false, noWeather = false
    var adjust: (inout Garden) -> Void = { _ in }
    var before: () -> Void = {}
    /// Someone's own garden, so without the bar that says it's an example.
    var own = false
    init(_ n: String, _ t: MainTab = .today, _ r: Route..., panel: Panel? = nil, day: Day = Example.summer, frost: Bool = false, noWeather: Bool = false, adjust: @escaping (inout Garden) -> Void = { _ in }, before: @escaping () -> Void = {}, own: Bool = false) { self.own = own; name = n; tab = t; routes = r; self.panel = panel; self.day = day; self.frost = frost; self.noWeather = noWeather; self.adjust = adjust; self.before = before }
    func go(_ m: AppModel) {
        Drafts.wrong = nil; Drafts.facts = nil; Drafts.plan = nil; Drafts.planStep = 0; Drafts.begin = nil; Drafts.place = nil; Drafts.shift = 0; Drafts.trip = nil; before()
        var g = Example.garden(day); adjust(&g); m.noBar = own || g.plantings.isEmpty || name == "today-first-day"; m.fixedNow = day.date(hour: 9); m.showExample(g, weather: g.place.flatMap { $0.state == "MO" ? nil : Gallery.usual($0.climate, day) } ?? Example.weather(day, frost: frost, now: day.date(hour: 8)), day: day)
        if noWeather { m.weather = nil; m.sky = .failed }
        // A job's name changes with the day, so pictures ask for it by kind.
        let r: [Route] = routes.map { x in if case .job(let k) = x, let j = m.jobs.first(where: { $0.kind.rawValue == k }) { .job(j.id) } else { x } }
        m.tab = tab; m.paths[tab] = r; m.panel = panel
        if name == "answers" { m.chat = ["Can I grow curry leaves here?", "Should I water today?"].map { Said(question: $0, photo: nil, answer: Ask.answer($0, m.garden, m.weather, on: day)) } }
    }
}
enum Gallery {
    static let t = Example.tomato
    static let fall = Day(2027, 10, 14), cold = Day(2027, 12, 30)
    static func wrong(_ step: Int) -> () -> Void { { Drafts.wrong = .init(planting: t, photo: "asset:spotted-leaf", signs: step < 2 ? [] : ["spots", "yellow"], places: step < 3 ? [] : ["lowLeaves"], step: step) } }
    static func empty(_ g: inout Garden) { g.plantings = []; g.entries = []; g.troubles = []; g.trips = []; g.seeds = []; g.expenses = []; g.settings.saved = [] }
    /// First open, part way through, for the pictures.
    static func start(_ s: StartStep, _ f: @escaping (inout StartDraft) -> Void) -> () -> Void { { var d = StartDraft(); f(&d); d.step = s; Drafts.begin = d } }
    static func new(_ d: inout StartDraft) { d.place = Example.garden().place; d.kinds = [.bed, .pots]; d.likes = ["tomato", "basil", "carrot", "leaf-lettuce", "cucumber"] }
    /// Only houseplants and a sunny windowsill.
    static func rooms(_ d: inout StartDraft) { d.kinds = [.sill, .room]; d.growing = [Already(id: "pothos", count: 2, kind: .room), Already(id: "snake-plant", count: 1, kind: .room), Already(id: "monstera", count: 1, kind: .room)]; d.likes = ["peace-lily", "basil"] }
    /// Things in the ground already, in July.
    static func planted(_ d: inout StartDraft) { d.place = Example.garden().place; d.kinds = [.bed, .pots]; d.growing = [Already(id: "tomato", count: 3, kind: .bed), Already(id: "leaf-lettuce", count: 6, far: .picking, kind: .bed), Already(id: "basil", count: 2, far: .small, kind: .pots)]; d.likes = ["carrot", "kale"] }
    static func town(_ city: String, _ st: String, _ la: Double, _ lo: Double, _ county: String? = nil, _ up: Double? = nil) -> Place { Place(name: "Home", city: city, state: st, county: county, lat: la, lon: lo, climate: Climate.at(lat: la, lon: lo, state: st, county: county, elevation: up)) }
    static let honolulu = town("Honolulu", "HI", 21.31, -157.86), miami = town("Miami", "FL", 25.77, -80.19, "Miami-Dade County"), volcano = town("Volcano", "HI", 19.44, -155.23, nil, 3750)
    static func at(_ p: Place, _ likes: [String]) -> (inout StartDraft) -> Void { { d in d.place = p; d.kinds = [.bed]; d.likes = likes } }
    /// The garden those answers make, as Today first shows it.
    static func made(_ f: @escaping (inout StartDraft) -> Void, on day: Day, plan: Bool = true) -> (inout Garden) -> Void { { g in var d = StartDraft(); f(&d); g = d.planted(on: day); if plan { g.plantings += Plan.make(d.likes, g, spaces: g.spaces, on: day).rows.map(\.planting) }; g.example = true } }
    /// Ordinary weather for a place, so a picture of Honolulu isn't drawn with Missouri's.
    static func usual(_ c: Climate, _ d: Day) -> Weather { Weather(days: (-14...7).map { i in WeatherDay(day: d + i, high: c.usualHigh(d) + Double((i + 14) % 3) - 1, low: c.usualLow(d) - Double((i + 14) % 2), rain: i % 5 == 0 ? 0.15 : 0, chance: i % 5 == 0 ? 0.3 : 0.1, seen: i < 0) }, temperature: c.usualHigh(d) - 3, updated: d.date(hour: 8)) }
    static let winter = Day(2027, 1, 5)
    /// The same first open for people with other gardens.
    static let journey9: [Shot] = [
        Shot("home-1-what", before: start(.space, rooms)), Shot("home-2-have", before: start(.growing, rooms)), Shot("home-3-love", before: start(.love, rooms)), Shot("home-4-plan", before: start(.plan, rooms)),
        Shot("home-today", adjust: made(rooms, on: Example.summer), own: true), Shot("home-explore", .explore, adjust: made(rooms, on: Example.summer), own: true), Shot("home-garden", .garden, adjust: made(rooms, on: Example.summer), own: true), Shot("home-plan", .plan, adjust: made(rooms, on: Example.summer), own: true), Shot("home-help", .help, adjust: made(rooms, on: Example.summer), own: true)
    ]
    static let journey10: [Shot] = [
        Shot("have-1-growing", before: start(.growing, planted)), Shot("have-2-love", before: start(.love, planted)), Shot("have-3-plan", before: start(.plan, planted)), Shot("have-today", adjust: made(planted, on: Example.summer, plan: false), own: true), Shot("have-garden", .garden, adjust: made(planted, on: Example.summer, plan: false), own: true),
        Shot("january-plan", day: winter, before: start(.plan, new)), Shot("january-today", day: winter, adjust: made(new, on: winter), own: true), Shot("january-explore", .explore, day: winter, adjust: made(new, on: winter), own: true), Shot("january-plan-tab", .plan, day: winter, adjust: made(new, on: winter), own: true)
    ]
    static let journey11: [Shot] = [
        Shot("honolulu-where", day: winter, before: { Drafts.begin = StartDraft(); Drafts.begin!.kinds = [.bed]; Drafts.begin!.step = .place; Drafts.place = honolulu }), Shot("honolulu-plan", day: winter, before: start(.plan, at(honolulu, ["tomato", "basil", "leaf-lettuce", "carrot"]))), Shot("honolulu-today", day: winter, adjust: made(at(honolulu, ["tomato", "basil", "leaf-lettuce", "carrot"]), on: winter), own: true), Shot("honolulu-no-dates", day: winter, before: start(.plan, at(honolulu, ["okra", "mint"]))),
        Shot("miami-plan", day: winter, before: start(.plan, at(miami, ["tomato", "basil", "leaf-lettuce", "carrot"]))), Shot("miami-today", day: winter, adjust: made(at(miami, ["tomato", "basil", "leaf-lettuce", "carrot"]), on: winter), own: true),
        Shot("volcano-where", day: winter, before: { Drafts.begin = StartDraft(); Drafts.begin!.kinds = [.bed]; Drafts.begin!.step = .place; Drafts.place = volcano }), Shot("volcano-no-dates", day: winter, before: start(.plan, at(volcano, ["tomato", "leaf-lettuce"]))), Shot("volcano-today", day: winter, adjust: made(at(volcano, ["tomato", "leaf-lettuce"]), on: winter, plan: false), own: true)
    ]
    static let journey1: [Shot] = [
        Shot("start-1-welcome", before: start(.welcome) { _ in }), Shot("start-2-what", before: start(.space, new)), Shot("start-3-where", before: { Drafts.begin = StartDraft(); Drafts.begin!.kinds = [.bed]; Drafts.begin!.step = .place; Drafts.place = Example.garden().place }), Shot("start-4-sun", before: start(.sun, new)), Shot("start-5-growing", before: start(.growing, new)), Shot("start-6-love", before: start(.love, new)), Shot("start-7-plan", before: start(.plan, new)),
        Shot("today-first-day", adjust: { g in let x = g.example; g = Example.firstDay(); g.example = x }), Shot("today-start-empty", adjust: empty)
    ]
    static let journey2: [Shot] = [
        Shot("today"), Shot("job-pick", .today, .job("pick")), Shot("this-week", .today, .week), Shot("log-harvest", panel: .logHarvest(t)), Shot("log-water", panel: .water(Example.bed)), Shot("today-nothing", day: Day(2027, 7, 30), adjust: { g in g.troubles = []; g.trips = []; g.plantings.removeAll { $0.started == nil }; for p in g.growing where p.plant?.fruits == true || p.plant?.keepsGiving == true { g.entries.append(GardenKit.Entry(day: Day(2027, 7, 29), kind: .picked, plantingID: p.id, spaceID: p.spaceID, plantID: p.plantID, amount: 0.5)) }; for d in 0...1 { for j in Jobs.on(Day(2027, 7, 30) - d, g, nil) + Jobs.on(Day(2027, 7, 30), g, Example.weather(Day(2027, 7, 30))) { g.marks.append(GardenKit.Mark(job: j.id, day: Day(2027, 7, 30), what: .done)) } } }), Shot("today-no-internet", noWeather: true)
    ]
    static let journey3: [Shot] = [
        Shot("plant-now", .explore), Shot("plant-page", .explore, .plant("carrot")), Shot("how-to", .explore, .plant("carrot"), .howTo("carrot")), Shot("add-plant", .explore, panel: .add("carrot", nil)), Shot("kinds", .explore, .kinds("tomato")), Shot("compare", .explore, .compare("carrot", "radish")),
        Shot("food-garden", .explore, .food("indian")), Shot("browse", .explore, .browse("vegetable")), Shot("plant-tomato", .explore, .plant("tomato")), Shot("plant-houseplant", .explore, .plant("snake-plant")), Shot("plant-sources", .explore, .sources("carrot"))
    ]
    static let journey4: [Shot] = [
        Shot("garden", .garden), Shot("bed", .garden, .space(Example.bed)), Shot("pots", .garden, .space(Example.pots)), Shot("living-room", .garden, .space(Example.sill)), Shot("one-plant", .garden, .planting(t)), Shot("photos-over-time", .garden, .photos(t)), Shot("journal", .garden, .journal),
        Shot("seed-box", .garden, .seeds), Shot("seed-packet-start", .garden, panel: .packet), Shot("seed-packet-read", .garden, panel: .packet, before: { Drafts.facts = PacketReader.read(Example.packet, today: 2027) }), Shot("one-seed", .garden, panel: .seed(Example.garden().seeds[0].id)), Shot("past-plants", .garden, .past(2027)), Shot("new-spot", .garden, panel: .addSpace), Shot("new-note", .garden, panel: .note(t)), Shot("finished", .garden, panel: .end(t)), Shot("garden-empty", .garden, adjust: { g in empty(&g); g.spaces = [] })
    ]
    static let journey5: [Shot] = [
        Shot("help", .help), Shot("wrong-1-which", .help, panel: .whatsWrong(nil)), Shot("wrong-2-photo", .help, panel: .whatsWrong(nil), before: wrong(1)), Shot("wrong-3-signs", .help, panel: .whatsWrong(nil), before: wrong(2)), Shot("wrong-4-where", .help, panel: .whatsWrong(nil), before: wrong(3)), Shot("wrong-5-result", .help, panel: .whatsWrong(nil), before: wrong(4)),
        Shot("problem", .help, .problem("septoria", nil)), Shot("watching", .garden, .recovery(Example.trouble)), Shot("check-again", .garden, panel: .check(Example.trouble)), Shot("identify", .help, panel: .identify), Shot("all-problems", .explore, .troubles("tomato")), Shot("answers", .help)
    ]
    static let journey6: [Shot] = [
        Shot("plan-tab", .plan), Shot("whole-year", .plan, .timeline), Shot("plan-1-pick", .plan, panel: .plan, before: { Drafts.plan = ["spinach", "leaf-lettuce", "radish", "garlic"] }), Shot("plan-2-result", .plan, panel: .plan, before: { Drafts.plan = ["spinach", "leaf-lettuce", "radish", "garlic"]; Drafts.planStep = 1 }), Shot("shopping", .plan, .shopping), Shot("missed-date", .plan, .missed(Example.broccoli)), Shot("what-if", .garden, .whatIf(t), before: { Drafts.shift = 28 }),
        Shot("harvest", .plan, .harvest), Shot("your-year", .plan, .year(2027)), Shot("money", .plan, .money), Shot("store-prices", .plan, panel: .prices), Shot("bought", .plan, panel: .expense), Shot("soil", .plan, .calculator)
    ]
    static let journey7: [Shot] = [
        Shot("frost-tonight", day: fall, frost: true), Shot("job-cover", .today, .job("cover"), day: fall, frost: true), Shot("frost-dates", .today, .frost), Shot("trip-new", .plan, panel: .trip, adjust: { $0.trips = [] }, before: { Drafts.trip = Example.garden().trips.first }), Shot("trip", .plan, .trip(Example.garden().trips[0].id)), Shot("winter-today", day: cold, frost: true, adjust: { g in for i in g.plantings.indices where g.space(g.plantings[i].spaceID)?.indoors == false && g.plantings[i].plant?.perennial == false { g.plantings[i].ended = Day(2027, 10, 20); g.plantings[i].ending = .harvested }; g.troubles = []; g.trips = [] }), Shot("winter", .plan, .winter, day: cold, frost: true)
    ]
    static let journey8: [Shot] = [
        Shot("widgets"), Shot("settings", .today, .settings), Shot("reminders", .today, .settings, .reminders, adjust: { $0.settings.remind = true }), Shot("places", .today, .settings, .places), Shot("new-place", panel: .place), Shot("your-data", .today, .settings, .data), Shot("credits", .today, .settings, .about)
    ]
    static let all: [Shot] = [journey1, journey2, journey3, journey4, journey5, journey6, journey7, journey8, journey9, journey10, journey11].flatMap { $0 }
}

/// The widgets at the size they have on an iPhone, for one picture.
struct WidgetWall: View {
    var body: some View {
        let g = Glance.sample
        ZStack {
            PhotoView(.asset("welcome")).frame(width: 402, height: 874).clipped().overlay(.black.opacity(0.25))
            VStack(spacing: 22) {
                VStack(spacing: 14) {
                    Text("Wednesday, July 28").font(.system(size: 20, weight: .semibold)); Text("9:41").font(.system(size: 86, weight: .semibold))
                    HStack(spacing: 18) { WaterFace(forced: .accessoryCircular, glance: g).frame(width: 58, height: 58); TodayFace(forced: .accessoryRectangular, glance: g).frame(width: 190, height: 62, alignment: .leading) }.tint(.white)
                }.foregroundStyle(.white).environment(\.colorScheme, .dark).padding(.bottom, 22)
                tile(364) { TodayFace(forced: .systemMedium, glance: g) }
                HStack(spacing: 24) { tile(170) { TodayFace(forced: .systemSmall, glance: g) }; tile(170) { WaterFace(forced: .systemSmall, glance: g) } }
                tile(364) { SeasonFace(glance: g) }
            }
        }.ignoresSafeArea()
    }
    private func tile(_ w: CGFloat, @ViewBuilder _ v: () -> some View) -> some View { v().padding(16).frame(width: w, height: 170).background(Ink.page, in: .rect(cornerRadius: 24, style: .continuous)) }
}

/// Pictures of whole screens, top to bottom, saved as files.
enum Tall {
    static func run() async {
        let out = URL.documentsDirectory.appending(path: "tall"), dark = Launch.has("-dark"), big = Launch.has("-big"), only = Launch.value("-only").map { Set($0.split(separator: ",").map(String.init)) }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        for s in Gallery.all where only?.contains(s.name) ?? true {
            let m = AppModel(store: Store(file: URL.temporaryDirectory.appending(path: "tall.json"))); s.go(m); m.panel = nil
            let v: AnyView = s.name == "widgets" ? AnyView(WidgetWall()) : Drafts.begin != nil ? AnyView(StartFlow().environment(m)) : s.panel.map { AnyView(PanelFor(panel: $0).environment(m)) } ?? AnyView(MainTabs().environment(m))
            await draw(s.name, v, s.panel != nil || Drafts.begin != nil ? 130 : s.routes.isEmpty ? (s.tab == .explore ? 290 : s.tab == .help ? 300 : s.tab == .plan ? 245 : 210) : 190, scene, out, dark, big)
        }
        try? Data().write(to: out.appending(path: "done"))
    }
    static func draw(_ name: String, _ v: AnyView, _ extra: CGFloat, _ scene: UIWindowScene, _ out: URL, _ dark: Bool, _ big: Bool) async {
        let root = AnyView(v.environment(\.wholePage, !Launch.has("-phone")).dynamicTypeSize(big ? .accessibility2 : .large).tint(Ink.greenText).transaction { $0.disablesAnimations = true })
        let w = UIWindow(windowScene: scene), h = UIHostingController(rootView: root)
        // The simulator can't draw a picture taller than 2,730 points, so long pages are drawn in parts and joined.
        let most: CGFloat = 2600, bars: CGFloat = 160, foot: CGFloat = 230, page = WholePage.shared
        page.heights = [:]; page.shift = 0; page.foot = 0
        w.overrideUserInterfaceStyle = dark ? .dark : .light; w.frame = .init(x: 0, y: 0, width: 402, height: most); h.view.frame = w.bounds
        h.additionalSafeAreaInsets = .init(top: max(0, 62 - w.safeAreaInsets.top), left: 0, bottom: 0, right: 0)
        if Launch.has("-phone") {
            // Just what fits on the phone, as someone first sees it.
            w.frame.size.height = 874; h.view.frame = w.bounds; w.rootViewController = h; w.makeKeyAndVisible(); try? await Task.sleep(for: .milliseconds(1100))
            let f = UIGraphicsImageRendererFormat(); f.scale = 3
            let img = UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) }
            try? img.jpegData(compressionQuality: 0.88)?.write(to: out.appending(path: "\(name)-phone\(big ? "-large-text" : "")-\(dark ? "dark" : "light").jpg"), options: .atomic)
            w.isHidden = true; w.rootViewController = nil; return
        }
        w.rootViewController = h; w.makeKeyAndVisible(); try? await Task.sleep(for: .milliseconds(450))
        let tall = max(874, page.height + extra + page.foot + (big ? 60 : 0)), view = min(most, tall)
        w.frame.size.height = view; try? await Task.sleep(for: .milliseconds(850))
        let f = UIGraphicsImageRendererFormat(); f.scale = 2
        func shot() -> UIImage { UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) } }
        var parts: [(UIImage, CGFloat, CGFloat, CGFloat)] = [(shot(), 0, 0, tall > most ? view - foot : view)], done = tall > most ? view - foot : tall
        while done < tall {
            page.shift = min(tall - view, done - bars); let last = page.shift == tall - view, end = last ? view : view - foot
            try? await Task.sleep(for: .milliseconds(500)); parts.append((shot(), done - page.shift, done, end)); done = end + page.shift
        }
        page.shift = 0
        let img = UIGraphicsImageRenderer(size: .init(width: 402, height: tall), format: f).image { c in
            for (p, from, at, end) in parts { c.cgContext.saveGState(); c.cgContext.clip(to: .init(x: 0, y: at, width: 402, height: end - from)); p.draw(at: .init(x: 0, y: at - from)); c.cgContext.restoreGState() }
        }
        try? img.jpegData(compressionQuality: 0.86)?.write(to: out.appending(path: "\(name)\(big ? "-large-text" : "")-\(dark ? "dark" : "light").jpg"), options: .atomic)
        w.isHidden = true; w.rootViewController = nil
    }
}
#endif
