import Foundation

/// An answer made only from the plant facts, the weather and someone's own garden. Nothing is made up.
public struct Answer: Hashable, Sendable {
    public enum Show: Hashable, Sendable { case none, plant(String), window(String), water(UUID), frost, forecast, problem(String), jobs, compare(String, String) }
    public enum Act: Hashable, Sendable { case openPlant(String), add(String), log(plantID: String, pounds: Double?, pieces: Int?), watered(UUID?), whatsWrong(String?), trip, planNow, missed(UUID), soil, place }
    public var text: String, more: String?, show: Show, act: Act?, actName: String?, sources: [Source], known: Bool
    public init(_ text: String, more: String? = nil, show: Show = .none, act: Act? = nil, actName: String? = nil, sources: [Source] = [], known: Bool = true) { self.text = text; self.more = more; self.show = show; self.act = act; self.actName = actName; self.sources = sources; self.known = known }
}

public enum Topic: String, CaseIterable, Sendable, Codable { case canIGrow, when, tooLate, water, howMany, soil, after, ready, pets, wrong, together, sunlight, thisWeek, away, howLong, feed, plantNow, frost, log, wateredLog, pot, unknown }

public enum Ask {
    /// Works out which plants and which topic a question is about.
    public static func read(_ q: String, lib: Library = .shared) -> (topic: Topic, plants: [Plant]) {
        let t = " \(Library.plain(q.replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "’", with: ""))) "; func has(_ w: String...) -> Bool { w.contains { t.contains($0) } }
        let topic: Topic =
            has(" i picked ", " i harvested ", " picked ", " harvested ") && !has("after ", " when ", "?") && t.rangeOfCharacter(from: .decimalDigits) != nil ? .log
            : has(" i watered ", " just watered ", " i just watered ") && !has(" should ", " why ", " how ") ? .wateredLog
            : has(" leaving ", " vacation", " going away", " trip ", " traveling", " travelling", " away for ") ? .away
            : has(" too late", " missed ", " forgot to ", " still time", " still plant") ? .tooLate
            : has(" frost", " freeze", " freezing") && !has(" survive") ? .frost
            : has(" dog", " cat ", " cats ", " pets", " pet ", " poison", " toxic", " safe for") ? .pets
            : has(" cubic", " how much soil", " bags of", " potting mix") ? .soil
            : has(" after ", " replace ", " follow ") && has(" lettuce", " peas", " garlic", " harvest", " plant", " grow", " radish", " potato") && has(" after ") ? .after
            : has(" next to ", " together", " companion", " beside ", " near ", " with my ") ? .together
            : has(" why ", " wrong ", " dying", " yellow", " brown ", " spots", " holes", " wilting", " drooping", " curling", " bugs", " eating my", " arent ", " not growing", " not producing", " no fruit") ? .wrong
            : has(" ready ", " ripe", " when do i pick", " when can i pick", " when to pick", " when should i pick", " harvest ") ? .ready
            : has(" need attention", " this weekend", " this week", " to do ", " today") && !has(" water", " plant ", " grow ") ? .thisWeek
            : has(" water") ? .water
            : has(" how long", " how many days") ? .howLong
            : has(" how many", " how far", " apart", " space ", " spacing", " fit in", " fit ") ? .howMany
            : has(" pot ", " pots", " container", " balcony") ? .pot
            : has(" sun ", " shade", " light ", " sunlight") ? .sunlight
            : has(" feed", " fertiliz", " fertilis", " plant food") ? .feed
            : has(" what can i plant", " what can i grow", " what should i plant", " what to plant", " plant today", " plant now", " plant this month") ? .plantNow
            : has(" when ", " what month", " which month") ? .when
            : has(" can i grow", " can i plant", " will ", " grow ", " survive") ? .canIGrow : .unknown
        // Longest names first so "sweet potato" isn't read as "potato".
        var rest = t, found: [(Int, Plant)] = []
        let names = lib.plants.flatMap { p in Set(([p.name, p.many, p.one] + p.otherNames).map(Library.plain)).map { ($0, p) } } + [("lettuce", lib["leaf-lettuce"]!), ("peppers", lib["bell-pepper"]!), ("pepper", lib["bell-pepper"]!), ("green beans", lib["bush-beans"]!), ("beans", lib["bush-beans"]!), ("squash", lib["zucchini"]!), ("curry leaves", lib["curry-leaf"]!)]
        for (n, p) in names.sorted(by: { ($1.0.count, $0.0) < ($0.0.count, $1.0) }) where n.count > 2 {
            for form in [n, n + "s", n + "es"] { if let r = rest.range(of: " \(form) ") { found.append((t.distance(from: t.startIndex, to: t.range(of: " \(form) ")?.lowerBound ?? t.startIndex), p)); rest.replaceSubrange(r, with: "  "); break } }
        }
        var seen = Set<String>(); return (topic, found.sorted { $0.0 < $1.0 }.map(\.1).filter { seen.insert($0.id).inserted })
    }

    public static func answer(_ q: String, _ g: Garden, _ w: Weather?, on d: Day, lib: Library = .shared) -> Answer { let (t, p) = read(q, lib: lib); return answer(t, p, q, g, w, on: d, lib: lib) }

    public static func answer(_ topic: Topic, _ plants: [Plant], _ q: String, _ g: Garden, _ w: Weather?, on d: Day, lib: Library = .shared) -> Answer {
        guard let c = g.climate else { return Answer("Tell me where you garden first, and I can answer this for your spot.", known: false) }
        let p = plants.first, mine = p.map { x in g.current.filter { $0.plantID == x.id } } ?? [], town = g.place?.known == true ? g.place!.city : "your area"
        // Someone whose plants all live inside never said where they are. Dates need that first.
        if g.place?.known != true, p?.indoor != true, [.when, .tooLate, .plantNow, .frost, .after, .canIGrow].contains(topic) { return Answer(topic == .plantNow && g.allInside ? "Houseplants can come home any day of the year." : "That depends on where you live.", more: "Tell us your town and we can look up dates for growing outside.", act: .place, actName: "Set my town", known: topic != .canIGrow || p != nil) }
        func dates(_ x: Plant) -> String {
            switch x.timing(c, on: d) {
            case .now(let w, _) where w.allYear: "Any time of year works here. \(way(w.way, x))."
            case .now(let w, let left): "Now is a good time. \(way(w.way, x)) by \(Say.short(w.to))\(left <= 10 ? ", so \(left == 0 ? "today is the last day" : "\(Say.span(left)) left")" : "")."
            case .late(_, let u): "It’s a little late, but it still works until about \(Say.short(u))."
            case .soon(let w, _), .later(let w, _): "The next good time is \(Say.range(w.from, w.to))\(w.from.year > d.year ? ", \(w.from.year)" : ""). \(way(w.way, x)) then."
            case .anytime: "It’s a houseplant, so any time of year works."
            case .unknown: "I don’t have checked planting dates for it in \(town)."
            }
        }
        switch topic {
        case .log: if let p { let n = q.split(whereSeparator: { !$0.isNumber && $0 != "." }).compactMap { Double($0) }.first, lb = q.range(of: #"\b(lb|lbs|pound|pounds)\b"#, options: [.regularExpression, .caseInsensitive]) != nil, oz = q.range(of: #"\b(oz|ounce|ounces)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
            let pounds = n.flatMap { lb ? $0 : oz ? $0 / 16 : nil }, pieces = lb || oz ? nil : n.map { Int($0) }
            return Answer("\(pounds.map(Say.pounds) ?? pieces.map { "\($0)" } ?? "Some") \(p.many). Should I add that to your harvest?", act: .log(plantID: p.id, pounds: pounds, pieces: pieces), actName: "Add to harvest") }
            return Answer("What did you pick? Say it like \"I picked 2 pounds of tomatoes\".", known: false)
        case .wateredLog: let s = g.here.first { q.lowercased().contains($0.name.lowercased()) } ?? (g.here.filter { !$0.indoors }.count == 1 ? g.here.first { !$0.indoors } : nil)
            return Answer(s.map { "Should I note that you watered the \($0.name.lowercased()) today?" } ?? "Which one did you water?", act: .watered(s?.id), actName: s == nil ? "Choose" : "Note it")
        case .away: return Answer("Tell me your dates and I’ll work out what to do before you go and what your helper should do.", act: .trip, actName: "Get ready for a trip")
        case .plantNow: let a = Picks.now(c, on: d, spaces: g.here, likes: g.settings.likes).prefix(5)
            if a.isEmpty { let s = Picks.soon(c, on: d, spaces: g.here, within: 200).first; return Answer(c.hasDates ? "Nothing goes in the ground here right now." : "I don’t have checked planting dates for \(town) yet.", more: s.flatMap { x in x.timing.window.map { "The next one is \(x.plant.many), from \(Say.short($0.from))." } }, act: .planNow, actName: "See what’s coming") }
            return Answer("\(Say.capital(Say.list(a.map { $0.plant.many }))) can go in now.", more: a.first.flatMap { x in if case .now(_, let l) = x.timing, l <= 14 { "Start with \(x.plant.many). There \(l == 1 ? "is" : "are") only \(Say.span(l)) left." } else { nil } }, show: a.first.map { .window($0.plant.id) } ?? .none, act: .planNow, actName: "See them all")
        case .frost: guard let l = c.lastFrost(d.year), let f = c.firstFrost(d.year) else { return Answer("It rarely freezes in \(town), so there’s no usual frost date to plan around.", sources: noaa(c)) }
            if let x = (0...6).compactMap({ w?[d + $0] }).first(where: { ($0.low ?? 99) <= 34 }) { return Answer("Yes, frost could come \(Say.near(x.day, from: d)). The low is about \(Int(x.low!.rounded()))°.", more: "Cover tender plants before dark.", show: .forecast) }
            return Answer(d < l ? "Frost usually ends around \(Say.short(l)) in \(town)." : "The first frost usually comes around \(Say.short(f)) in \(town).", more: "That’s the middle date over 30 years. One year in ten it’s \(d < l ? "after \(c.station.lastFrost?.late.map { Say.short($0.on(d.year)) } ?? "that")" : "before \(c.station.firstFrost?.early.map { Say.short($0.on(d.year)) } ?? "that")").", show: .frost, sources: noaa(c))
        case .thisWeek: let now = Jobs.on(d, g, w), next = Jobs.ahead(d, days: 6, g, w)
            if now.isEmpty && next.isEmpty { return Answer("Nothing needs you this week. Enjoy it.") }
            return Answer(now.isEmpty ? "Nothing today. \(next.first.map { "On \(Say.weekday($0.day)): \($0.jobs[0].title.lowercasedFirst)." } ?? "")" : "Start with this: \(now[0].title.lowercasedFirst).", more: now.dropFirst().isEmpty ? nil : "Then \(Say.list(now.dropFirst().prefix(3).map { $0.title.lowercasedFirst })).", show: .jobs)
        case .water:
            // With only indoor plants, the answer is which ones to check, and when.
            if p == nil, !g.growing.isEmpty, g.growing.allSatisfy({ g.space($0.spaceID)?.indoors == true }) {
                if let j = Jobs.on(d, g, w).first(where: { $0.kind == .water }) { return Answer("\(j.title) today.", more: j.why, show: .jobs) }
                let n = Jobs.ahead(d, days: 21, g, w).first { $0.jobs.contains { $0.kind == .water } }
                return Answer("No, nothing needs a check today.", more: n.map { "Look again \(Say.near($0.day, from: d))." })
            }
            if let p, p.indoor { let gap = Water.gapInside(p, on: d); return Answer("Water it when the top \(Say.inches(p.indoorWater?.whenDryInches ?? 1)) of soil \((p.indoorWater?.whenDryInches ?? 1) > 1 ? "are" : "is") dry\(gap.map { $0[0] == $0[1] ? ", about every \($0[0]) days this time of year" : ", about every \($0[0]) to \($0[1]) days this time of year" } ?? "").", more: p.indoorWater?.note, show: .plant(p.id), sources: p.sources) }
            let s = mine.first.flatMap { g.space($0.spaceID) } ?? g.here.first { !$0.indoors && !g.inSpace($0.id).filter(\.active).isEmpty }
            if let s, let k = Water.check(s, g, w, on: d) { return Answer(sentence(k, d, rainAt: w?.rainStarts), more: "Based on \(w == nil ? "what you’ve logged" : "rain and what you’ve logged") for the \(s.name.lowercased()).", show: .water(s.id), sources: p?.sources.filter { $0.why?.contains("water") ?? false } ?? []) }
            if let p, let lo = p.water?.inchesLow { let hi = p.water?.inchesHigh ?? lo; return Answer("\(Say.capital(p.many)) want about \(lo == hi ? Say.inches(lo) : "\(Say.number(lo)) to \(Say.inches(hi))") of water a week, rain included.", more: p.water?.note, show: .plant(p.id), sources: p.sources) }
            if let p, let n = p.water?.note { return Answer(n, show: .plant(p.id), sources: p.sources) }
        case .soil:
            let n = q.replacingOccurrences(of: "×", with: "x").split(whereSeparator: { !$0.isNumber && $0 != "." }).compactMap { Double($0) }.filter { $0 > 0 }
            if n.count >= 2 { let deep = n.count > 2 ? (n[2] < 4 ? n[2] * 12 : n[2]) : 12, v = n[0] * n[1] * deep / 12; return Answer("About \(Say.number(v.rounded(.up))) cubic feet for a \(Say.number(n[0])) by \(Say.number(n[1])) foot bed, \(Say.number(deep)) inches deep.", more: "That’s \(Int((v / 1.5).rounded(.up))) bags of 1.5 cubic feet, or \(Say.number(v / 27)) cubic yard\(abs(v / 27 - 1) < 0.05 ? "" : "s").") }
            if let s = g.here.first(where: { $0.soil > 0 }) { return Answer("Your \(s.name.lowercased()) holds about \(Say.number(s.soil.rounded(.up))) cubic feet.", more: "That’s \(Int((s.soil / 1.5).rounded(.up))) bags of 1.5 cubic feet.") }
            return Answer("Tell me the size, like \"soil for a 4 by 8 bed 12 inches deep\".", known: false)
        case .wrong:
            // Some troubles have a name everyone uses.
            let t = Library.plain(q), known = [("split", "fruit-splitting"), ("crack", "fruit-splitting"), ("black bottom", "blossom-end-rot"), ("rotten bottom", "blossom-end-rot"), ("white powder", "powdery-mildew")]
            if let k = known.first(where: { t.contains($0.0) }), let x = lib.problem(k.1), p.map({ x.affects($0) }) ?? true { return Answer(x.looks.split(separator: ".").first.map { "\($0)." } ?? x.name, more: x.doNow.prefix(2).joined(separator: " "), show: .problem(x.id), sources: Array(x.sources.prefix(2))) }
            return Answer(p == nil ? "Let’s find out together. Show me what you see." : "Let’s look at your \(p!.many) together. Tell me what you see and I’ll compare it with known problems.", act: .whatsWrong(p?.id), actName: "Find what’s wrong")
        case .after:
            guard let p, let s = mine.first.flatMap({ g.space($0.spaceID) }) ?? g.here.first(where: { !$0.indoors }) else { break }
            let when = max(d, mine.first?.expected(c)?.to ?? d), a = Picks.now(c, on: when, spaces: [s]).filter { $0.plant.id != p.id && $0.plant.kind == .vegetable && $0.timing.window?.way != .seedIndoors }.prefix(3)
            if a.isEmpty { return Answer("Nothing new would have time after your \(p.many) this year.", more: "Cover the soil with leaves or straw until spring.") }
            return Answer("After \(p.many), try \(Say.list(a.map { $0.plant.many }, and: "or")).", more: a.first.flatMap { x in x.harvest.map { "\(Say.capital(x.plant.many)) would be ready from \(Say.about($0.from))." } }, show: .window(a.first!.plant.id), act: .add(a.first!.plant.id), actName: "Add \(a.first!.plant.many)")
        default: break
        }
        guard let p else { return Answer("I don’t have a checked answer for that.", more: "I can help with planting dates, watering, spacing, pets, picking and problems. Try naming a plant.", known: false) }
        switch topic {
        case .when: return Answer(dates(p), show: p.indoor ? .plant(p.id) : .window(p.id), act: .add(p.id), actName: "Add to my garden", sources: p.sources)
        case .tooLate:
            if let m = mine.first(where: \.waiting) { let o = Recovery.options(m, g, on: d).first; return Answer(o.map { $0.id == "wait" ? "It’s too late for this round. \($0.title)." : "Not yet. \($0.title)\($0.harvest.map { " and pick from \(Say.about($0.from))" } ?? "")." } ?? dates(p), act: .missed(m.id), actName: "See your choices") }
            return Answer({ switch p.timing(c, on: d) { case .now: "No, there’s still time. "; case .late: "Almost. "; case .soon: "You’re early. "; default: "Yes, for now. " } }() + dates(p), show: .window(p.id), act: .add(p.id), actName: "Add to my garden", sources: p.sources)
        case .howMany: let sp = p.spacing.map { "Give each one \(Say.inches($0))." } ?? ""
            if let s = g.here.first(where: { $0.kind == .bed || $0.kind == .ground }), p.fit(s).works, p.spacing != nil { let n = Layout.room(for: p, in: s, g, from: d, to: d + 60); return Answer(n > 0 ? "About \(n) more \(n == 1 ? p.one + " plant" : p.many) would fit in your \(s.name.lowercased())." : "Your \(s.name.lowercased()) is full right now.", more: sp, show: .plant(p.id), act: n > 0 ? .add(p.id) : nil, actName: "Add \(p.many)", sources: p.sources) }
            return Answer(sp.isEmpty ? "I don’t have a checked spacing for \(p.many)." : sp, show: .plant(p.id), sources: p.sources, known: !sp.isEmpty)
        case .ready: guard let r = p.ready else { break }
            let h = mine.first(where: \.active)?.expected(c); return Answer(h.map { $0.from <= d ? "Yours should be ready now. Look for these signs." : "Yours should be ready around \(Say.short($0.from))." } ?? "Look for these signs.", more: (r.signs + [r.how].compactMap { $0 }).map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " "), show: .plant(p.id), sources: p.sources)
        case .pets: guard let k = p.pets, k.dogs != "unknown" || k.cats != "unknown" else { return Answer("I don’t have a checked answer on \(p.many) and pets.", more: "Keep pets away to be safe, and ask your vet.", show: .plant(p.id), known: false) }
            return Answer(k.harmful ? "Keep pets away from it. It can make dogs or cats sick." : "It’s listed as safe for dogs and cats.", more: [k.note, k.harmful ? "If a pet has eaten some, call your vet." : nil].compactMap { $0 }.joined(separator: " "), show: .plant(p.id), sources: p.sources.filter { $0.url.contains("aspca") })
        case .together:
            if plants.count > 1 { let b = plants[1]; if let k = p.keepApart.first(where: { $0.id == b.id }) ?? b.keepApart.first(where: { $0.id == p.id }) { return Answer("Better apart. \(k.why)", show: .compare(p.id, b.id), sources: p.sources) }; if let k = p.goodWith.first(where: { $0.id == b.id }) ?? b.goodWith.first(where: { $0.id == p.id }) { return Answer("Yes, they do well together. \(k.why)", show: .compare(p.id, b.id), sources: p.sources) }
                return Answer("I haven’t found good evidence for or against it.", more: "Give both the room and sun they need and they’ll be fine.", show: .compare(p.id, b.id)) }
            return Answer(p.goodWith.isEmpty && p.keepApart.isEmpty ? "I haven’t found good evidence about neighbors for \(p.many). Just give them room." : [p.goodWith.isEmpty ? nil : "Good next to \(Say.list(p.goodWith.compactMap { lib[$0.id]?.many })).", p.keepApart.isEmpty ? nil : "Keep away from \(Say.list(p.keepApart.compactMap { lib[$0.id]?.many }))."].compactMap { $0 }.joined(separator: " "), more: (p.goodWith + p.keepApart).first?.why, show: .plant(p.id), sources: p.sources)
        case .sunlight: if let s = p.sun { return Answer("\(Say.number(s.best)) hours of sun is best. It copes with \(Say.number(s.least)).", more: s.note, show: .plant(p.id), sources: p.sources) }; if let l = p.light { return Answer("It likes \(l.level) light.", more: l.note, show: .plant(p.id), sources: p.sources) }
        case .howLong: if let k = p.days { return Answer("\(k[0]) to \(k[1]) days \(p.daysFrom == "plant" ? "after small plants go outside" : "from seed").", more: p.varieties.filter { $0.days != nil }.min { $0.days! < $1.days! }.map { "\($0.name) is one of the faster ones, at about \($0.days!)." }, show: .plant(p.id), sources: p.sources) }
        case .feed: if let f = p.care.first(where: { $0.id.contains("feed") }) { return Answer("\(f.title).", more: "\(f.why) Follow the label, more isn’t better.", show: .plant(p.id), sources: p.sources) }; return Answer("I don’t have a checked feeding note for \(p.many).", more: "Compost mixed into the soil before planting is a safe start.", known: false)
        case .pot: if let k = p.pot { return Answer(k.ok ? "Yes\(k.gallons.map { ", in a pot of \(Say.number($0)) gallon\($0 > 1 ? "s" : "") or more" } ?? "")." : "It isn’t a good fit for a pot. Give \(p.many) a bed or open ground.", more: k.ok ? "Make sure it has holes in the bottom." : nil, show: .plant(p.id), act: k.ok ? .add(p.id) : nil, actName: k.ok ? "Add to my garden" : nil, sources: p.sources) }
        case .canIGrow, .unknown, .plantNow:
            if let z = p.zones, z[0] >= 9, !p.indoor, c.lastFrost(d.year) == nil { let t = p.timing(c, on: d); return Answer("Yes. It can stay outside all year where it hardly ever freezes.", more: t == .unknown ? "I don’t have checked planting dates for it in \(town). \(p.blurb)" : dates(p), show: .plant(p.id), act: .add(p.id), actName: "Add to my garden", sources: p.sources) }
            if let z = p.zones, z[0] >= 9, !p.indoor { return Answer("Yes, in a pot you bring inside for winter.", more: "It can’t take \(town)'s cold outdoors. \(p.blurb)", show: .plant(p.id), act: .add(p.id), actName: "Add to my garden", sources: p.sources) }
            let t = p.timing(c, on: d); if case .unknown = t, !p.indoor { return Answer(p.pot?.ok == true ? "You can grow it in a pot, but I don’t have checked dates for it in \(town)." : "I don’t have checked dates for it in \(town).", more: p.blurb, show: .plant(p.id), sources: p.sources, known: false) }
            return Answer("Yes, you can. " + dates(p), more: p.difficultyWhy, show: p.indoor ? .plant(p.id) : .window(p.id), act: .add(p.id), actName: "Add to my garden", sources: p.sources)
        default: break
        }
        return Answer("I don’t have a checked answer for that.", more: "Here’s what I know about \(p.many).", show: .plant(p.id), act: .openPlant(p.id), actName: "Open \(p.name)", known: false)
    }
    static func noaa(_ c: Climate) -> [Source] { [Source(title: "NOAA 30 year averages, \(c.station.name)", url: "https://www.ncei.noaa.gov/products/land-based-station/us-climate-normals", why: "frost dates")] }
    public static func way(_ w: Way, _ p: Plant) -> String { switch w { case .plant: "Plant \(p.plantWord.map { $0.hasSuffix("s") ? $0 : $0 + "s" } ?? "them")"; case .seedOutdoors: "Sow seeds outside"; case .seedIndoors: "Start seeds inside" } }
    public static func sentence(_ k: WaterCheck, _ d: Day, rainAt: Int? = nil) -> String {
        switch k.call { case .water(_, let g): "Yes, give it about \(Say.gallons(g))."; case .skip(let u): "No, it has enough. Look again \(Say.near(u, from: d))."; case .rainComing(let r, _): "No, rain is coming \(r == d ? (rainAt ?? 0) >= 17 ? "tonight" : "today" : Say.near(r, from: d))."; case .feel: "Push a finger in. Water if the top inch is dry."; case .unknown: "I can’t see the weather right now. Feel the soil two inches down and water if it’s dry." }
    }
    public static let ideas = ["What can I plant today?", "Should I water today?", "Can I grow curry leaves here?", "When is the first frost?", "Is basil safe for dogs?", "How much soil for a 4 by 8 bed?"]
    /// For someone whose plants all live inside.
    public static let ideasInside = ["Should I water today?", "Is pothos safe for cats?", "How often should I water a snake plant?", "How much light does a peace lily need?", "Why are my monstera leaves turning yellow?"]
    public static func ideas(_ g: Garden) -> [String] { g.allInside ? ideasInside : ideas }
}
extension String { var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() } }
