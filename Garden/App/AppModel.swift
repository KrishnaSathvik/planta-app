import SwiftUI
import GardenKit
import WidgetKit

@Observable final class AppModel {
    enum Phase { case opening, start, ready, damaged }
    enum Sky: Equatable { case none, loading, fresh, old, failed }
    var phase = Phase.opening
    var garden = Garden()
    var weather: Weather?
    var sky = Sky.none
    var tab = MainTab.today
    var paths: [MainTab: [Route]] = [:]
    var panel: Panel?
    var toast: String?
    var chat: [Said] = []
    var fixedNow: Date?
    @ObservationIgnored let store: Store
    @ObservationIgnored private var own: Garden?   // the gardener's own, kept aside while they look around the example
    @ObservationIgnored private var ownWeather: Weather?
    @ObservationIgnored private var loading = false

    init(store: Store = Store(), now: Date? = nil) { self.store = store; fixedNow = now }

    var now: Date { fixedNow ?? .now }
    var today: Day { garden.example ? exampleDay : Day(now) }
    var exampleDay = Example.summer
    var noBar = false // only for pictures of someone's own first day
    /// The weather someone gardens in. Nothing until they say where, which only matters for growing outside.
    var climate: Climate? { garden.place?.known == true ? garden.climate : nil }
    /// All their plants live indoors, so frost, rain and planting seasons stay out of the way.
    var inside: Bool { garden.allInside }
    /// Room warmth for a plant indoors, the weather outside for the rest.
    func climate(for p: Planting) -> Climate { garden.climate(for: p) ?? .indoors }
    /// "Good time now" for a plant, or what we'd need to know first.
    func timing(_ p: Plant) -> (text: String, color: Color)? { if p.indoor { return ("Any time", Ink.greenText) }; guard let c = climate else { return garden.places.isEmpty ? nil : ("Needs your town first", Ink.sub) }; return p.timing(c, on: today).say(today) }
    var jobs: [Job] { Jobs.on(today, garden, weather) }
    func job(_ id: String) -> Job? { jobs.first { $0.id == id } ?? Jobs.ahead(today, days: 7, garden, weather).flatMap(\.jobs).first { $0.id == id } }

    // MARK: Opening
    func open() async {
        do { if let g = try store.load(), !g.places.isEmpty { garden = g; phase = .ready; await loadWeather() } else { phase = .start } } catch { phase = .damaged }
    }
    func wake() async { if phase == .ready, !garden.example { await loadWeather() } }
    func open(url: URL) { guard phase == .ready else { return }; switch url.host() { case "help": tab = .help; case "garden": tab = .garden; case "season": tab = .season; case "plant": tab = .plant; default: tab = .today } }

    // MARK: Changing things
    func change(_ f: (inout Garden) -> Void) {
        // Worked out on a copy: what's inside often reads the garden too, and changing it while it's being read stops the app.
        var g = garden; f(&g); garden = g; guard !garden.example else { return }
        do { try store.save(garden) } catch { toast = "That couldn’t be saved. Your phone may be full." }
        after()
    }
    /// Keeps the widgets, the watch and the reminders in step.
    func after() { guard !garden.example, fixedNow == nil else { return }; glance().save(); WidgetCenter.shared.reloadAllTimelines(); WatchLink.shared.send(); Task { await Reminders.plan(garden, weather) } }

    func go(_ r: Route, in t: MainTab? = nil) { if let t { tab = t }; paths[tab, default: []].append(r) }
    func pop() { _ = paths[tab]?.popLast() }

    // MARK: Example
    func showExample(_ g: Garden? = nil, weather w: Weather? = nil, day: Day = Example.summer) { if !garden.example { own = garden; ownWeather = weather }; exampleDay = day; garden = g ?? Example.garden(day); weather = w ?? Example.weather(day); sky = .fresh; chat = []; paths = [:]; panel = nil; tab = .today; phase = .ready }
    func leaveExample() { garden = own ?? Garden(); weather = ownWeather; own = nil; chat = []; paths = [:]; panel = nil; tab = .today; sky = weather == nil ? .none : .old; phase = garden.places.isEmpty ? .start : .ready; if phase == .ready { Task { await loadWeather() } } }

    /// The first real town, for someone who started with plants indoors. Their plants stay where they are.
    func settle(_ p: Place) { change { g in var p = p; if let i = g.places.firstIndex(where: { !$0.known }) { p.id = g.places[i].id; g.places[i] = p } else { g.places.append(p) }; g.placeID = p.id } }

    // MARK: Weather
    func loadWeather(force: Bool = false) async {
        guard !garden.example, let p = garden.place, p.known, !loading else { return }
        if weather == nil, let w = WeatherStore.saved(for: p) { weather = w; sky = .old }
        if !force, let w = weather, now.timeIntervalSince(w.updated) < 3 * 3600, sky != .failed { sky = .fresh; after(); return }
        loading = true; if weather == nil { sky = .loading }; defer { loading = false }
        do { let w = try await WeatherStore.load(p, now: now); guard p.id == garden.place?.id, !garden.example else { return }; weather = w; sky = .fresh } catch { sky = weather == nil ? .failed : .old }
        after()
        // A closer station gives better frost dates. Looked up once.
        if p.climate.miles > 15, !UserDefaults.standard.bool(forKey: "station-\(p.id)"), let c = await WeatherStore.closer(p) { UserDefaults.standard.set(true, forKey: "station-\(p.id)"); change { g in if let i = g.places.firstIndex(where: { $0.id == p.id }) { g.places[i].climate = c } } }
    }

    // MARK: What people do
    func finish(_ j: Job) {
        change { g in
            g.marks.append(Mark(job: j.id, day: today, what: .done))
            let p = j.plantings.first
            switch j.kind {
            case .water: if let s = j.spaceID { let k = g.space(s).flatMap { Water.check($0, g, weather, on: today) }; var inches: Double?; if case .water(let i, _)? = k?.call { inches = i }; g.entries.append(Entry(day: today, kind: .watered, spaceID: s, amount: inches)) }
            case .care: g.entries.append(Entry(day: today, kind: j.careID?.contains("feed") == true ? .fed : .cared, plantingID: p, spaceID: j.spaceID, plantID: j.plantID, text: j.title, task: j.careID))
            case .plant, .sow, .sowInside: if let i = g.plantings.firstIndex(where: { $0.id == p }) { g.plantings[i].started = today; g.entries.append(Entry(day: today, kind: .planted, plantingID: p, spaceID: j.spaceID, plantID: j.plantID)) }
            case .moveOut: if let i = g.plantings.firstIndex(where: { $0.id == p }) { g.plantings[i].movedOut = today; g.entries.append(Entry(day: today, kind: .movedOut, plantingID: p, spaceID: j.spaceID, plantID: j.plantID)) }
            case .cover: for x in j.plantings { g.entries.append(Entry(day: today, kind: .covered, plantingID: x, spaceID: g.planting(x)?.spaceID, plantID: g.planting(x)?.plantID)) }
            default: break
            }
        }
    }
    /// What the check button does. Some jobs need one more answer first.
    func act(_ j: Job) {
        switch j.kind {
        case .pick: panel = .logHarvest(j.plantings.first)
        case .sprouts: if let p = j.plantings.first { panel = .sprouts(p) }
        case .look: if let t = j.troubleID { panel = .check(t) }
        case .missed: if let p = j.plantings.first { go(.missed(p)) }
        case .over: if let p = j.plantings.first { panel = .end(p) }
        case .trip: if let t = garden.trips.first(where: { $0.leave > today }) { go(.trip(t.id)) }
        default: finish(j); say(j.kind == .water ? "Noted. We’ll count that water." : j.kind == .plant || j.kind == .sow || j.kind == .sowInside ? "Planted. Good luck to them." : "Done.")
        }
    }
    func put(off j: Job, days: Int) { change { $0.marks.append(Mark(job: j.id, day: today, what: .later(today + days))) }; say("We’ll bring it up again \(Say.near(today + days, from: today)).") }
    func skip(_ j: Job) { change { $0.marks.append(Mark(job: j.id, day: today, what: .skipped)) }; say("Skipped.") }
    func say(_ s: String) { toast = s }
    func seen(_ id: String) { guard garden.settings.recent.first != id else { return }; change { g in g.settings.recent.removeAll { $0 == id }; g.settings.recent.insert(id, at: 0); g.settings.recent = Array(g.settings.recent.prefix(8)) } }
    func toggleSaved(_ id: String) { change { if $0.settings.saved.remove(id) == nil { $0.settings.saved.insert(id) } } }
    func addPhoto(_ i: UIImage, to p: UUID?, text: String? = nil) { guard let n = Store.keep(i) else { say("That photo couldn’t be saved."); return }; change { g in g.entries.append(Entry(day: today, kind: .photo, plantingID: p, spaceID: g.planting(p)?.spaceID, plantID: g.planting(p)?.plantID, text: text, photo: n)) } }

    /// The one line about water for a space, with its reason.
    func waterLine(_ k: WaterCheck) -> (title: String, note: String) {
        let s = garden.space(k.spaceID)?.name.lowercased() ?? "garden"
        switch k.call {
        case .water(_, let g): return ("The \(s) needs water today", "About \(Say.gallons(g)), poured at the soil.")
        case .skip(let u): return ("No need to water until \(Say.near(u, from: today))", "The \(s) has had enough for now.")
        case .rainComing(let d, let i): return ("Skip watering, rain is coming \(d == today ? weather?.rainStarts.map { $0 >= 17 ? "tonight" : "today" } ?? "today" : Say.near(d, from: today))", k.had + i >= k.need * 0.95 ? "It should be enough for the \(s)." : "It covers most of what the \(s) needs.")
        case .feel: return ("Feel the soil in the \(s)", "If the top inch is dry, water until it runs out the bottom.")
        case .unknown: return ("We can’t see your weather right now", "Push a finger two inches down. If it’s dry, water the \(s).")
        }
    }
    func glance() -> Glance {
        let d = today, j = jobs, c = climate, y = d.year
        let k = garden.here.filter { !$0.indoors }.compactMap { Water.check($0, garden, weather, on: d) }.first, line = k.map { waterLine($0).title } ?? "Nothing to water outside"
        let low: Bool = { if case .water? = k?.call { true } else { false } }(), a = c?.lastFrost(y), b = c?.firstFrost(y)
        let next = Jobs.ahead(d, days: 7, garden, weather).first
        if inside {
            // Indoors there's no rain to count, so the jar is full until something is due a check.
            let due = j.first { $0.kind == .water }, soon = Jobs.ahead(d, days: 21, garden, nil).first { $0.jobs.contains { $0.kind == .water } }
            return Glance(day: d.description, items: j.prefix(6).map { .init(id: $0.id, title: $0.title, why: $0.why, photo: $0.plantID, kind: $0.kind.rawValue) }, water: due?.title ?? soon.map { "No watering until \(Say.near($0.day, from: d))" } ?? "Nothing to water today", waterLow: due != nil, weeks: nil, example: garden.example,
                          quiet: next.map { "Next up \(Say.near($0.day, from: d)): \($0.jobs[0].title.small)" } ?? "Nothing needs you this week", rain: due == nil ? [1] : [0.2], need: 1, frostStart: nil, frostEnd: nil, today: Double(d.dayOfYear) / 365, inside: true)
        }
        return Glance(day: d.description, items: j.prefix(6).map { .init(id: $0.id, title: $0.title, why: $0.why, photo: $0.plantID, kind: $0.kind.rawValue) }, water: line, waterLow: low,
                      weeks: countdown(a, b, d), example: garden.example,
                      quiet: next.map { "Next up \(Say.near($0.day, from: d)): \($0.jobs[0].title.prefix(1).lowercased() + $0.jobs[0].title.dropFirst())" } ?? "Nothing needs you this week", rain: k?.days.map { $0.rain + $0.watered } ?? [], need: k?.need ?? 1,
                      frostStart: a.map { Double($0.dayOfYear) / 365 }, frostEnd: b.map { Double($0.dayOfYear) / 365 }, today: Double(d.dayOfYear) / 365)
    }
    /// The same words Today uses for how far off frost is.
    private func countdown(_ a: Day?, _ b: Day?, _ d: Day) -> String? {
        if let a, d < a { return "\(Say.span(a - d)) until frost usually ends" }
        if let b, d < b { return "\(Say.span(b - d)) until the first frost" }
        return a == nil ? nil : "The garden is resting"
    }
    func erase() { store.erase(); own = nil; garden = Garden(); weather = nil; sky = .none; chat = []; paths = [:]; Reminders.clear(); WidgetCenter.shared.reloadAllTimelines(); phase = .start; tab = .today }
}
struct Said: Identifiable, Hashable { let id = UUID(); var question: String, photo: Picture?, answer: Answer? }
