import Testing
import Foundation
@testable import GardenKit

let lib = Library.shared
func place(_ name: String, _ st: String) -> Climate { let s = lib.stations.first { $0.name == name && $0.state == st }!; return Climate.at(lat: s.lat, lon: s.lon, state: st) }
let jc = place("Jefferson City", "MO")

@Suite struct Data_ {
    @Test func everythingLoads() {
        #expect(lib.plants.count == 50 && lib.problems.count >= 40 && lib.stations.count > 120 && lib.calendars.count == 20)
        for c in lib.calendars { #expect(c.source.url.hasPrefix("https://") && (c.otherSources ?? []).allSatisfy { $0.url.hasPrefix("https://") }, "\(c.id)"); for (id, slots) in c.crops { #expect(lib[id] != nil && lib[id]?.indoor == false, "\(c.id) \(id)"); #expect(slots.isEmpty || !c.sources(for: id).isEmpty, "\(c.id) \(id)") } }
        for p in lib.plants { #expect(!p.sources.isEmpty, "\(p.id)"); #expect(p.sources.allSatisfy { $0.url.hasPrefix("https://") }, "\(p.id)"); #expect(p.indoor || p.sun != nil, "\(p.id)"); #expect(!p.ways.isEmpty) }
        for q in lib.problems { #expect(q.signs.allSatisfy { Sign.named($0) != nil }, "\(q.id)"); #expect(!q.sources.isEmpty) }
        for f in Food.all { for p in f.plants { #expect(lib[p] != nil, "\(f.id) \(p)") } }
    }
    @Test func days() {
        #expect(Day(2027, 7, 28).description == "2027-07-28"); #expect(Day(2027, 7, 28).weekday == 3); #expect(Day("2024-02-29")! + 1 == Day(2024, 3, 1)); #expect(Day(1999, 12, 31).parts.year == 1999); #expect(Day(2027, 3, 1).dayOfYear == 60)
        for n in stride(from: -2000, to: 40000, by: 37) { let d = Day(number: n), p = d.parts; #expect(Day(p.year, p.month, p.day) == d) }
    }
    @Test func words() {
        #expect(Say.inches(0.25) == "1/4 inch"); #expect(Say.inches(1.5) == "1 1/2 inches"); #expect(Say.inches(24) == "2 feet"); #expect(Say.inches(12) == "1 foot"); #expect(Say.inches(18) == "18 inches")
        #expect(Say.pounds(0.5) == "8 oz"); #expect(Say.pounds(2.25) == "2.3 lb" || Say.pounds(2.25) == "2.2 lb"); #expect(Say.gallons(20) == "20 gallons"); #expect(Say.list(["a", "b", "c"]) == "a, b and c"); #expect(Say.number(0.4) == "0.4")
    }
}

@Suite struct Dates_ {
    struct Check: Decodable { struct Slot: Decodable { var way: Way, from: MonthDay, to: MonthDay, season: String }; var place: String, station: String, crops: [String: [Slot]] }
    /// Our counting from frost against calendars that universities publish for the same places.
    @Test func matchesPublishedCalendars() throws {
        let checks = try JSONDecoder().decode([Check].self, from: Data(contentsOf: Bundle.module.url(forResource: "planting-checks", withExtension: "json")!))
        var far = 0, all = 0
        for k in checks { guard let st = lib.stations.first(where: { $0.id == k.station }) else { print("no station \(k.station) for \(k.place)"); continue }
            let c = Climate(station: st, miles: 0, calendarID: nil)
            for (id, slots) in k.crops.sorted(by: { $0.key < $1.key }) { guard let p = lib[id] else { continue }
                for s in slots { all += 1; let a = s.from.on(2027), b = s.to.on(2027)
                    let ours = p.windows(c, year: 2027).filter { ($0.season == .fall) == (s.season == "fall") && ($0.way == .seedIndoors) == (s.way == .seedIndoors) }
                    guard let w = ours.min(by: { abs($0.from - a) + abs($0.to - b) < abs($1.from - a) + abs($1.to - b) }) else { far += 1; print("NONE  \(k.place) \(id) \(s.season) \(s.way) published \(Say.range(a, b))"); continue }
                    let gap = w.to < a ? a - w.to : w.from > b ? w.from - b : 0
                    if gap > 0 { far += 1; print("APART \(gap)d \(k.place) \(id) \(s.season) published \(Say.range(a, b)) ours \(w.way) \(Say.range(w.from, w.to))") } else if abs(w.from - a) > 21 || abs(w.to - b) > 28 { print("wide  \(k.place) \(id) \(s.season) published \(Say.range(a, b)) ours \(Say.range(w.from, w.to))") }
                } } }
        print("published windows: \(all), not overlapping ours: \(far)"); #expect(Double(far) / Double(max(1, all)) < 0.12)
    }
    @Test func neverTenderBeforeFrost() {
        for s in lib.stations { guard let l = s.lastFrost?.usual?.on(2027), let f = s.firstFrost?.usual else { continue }; let c = Climate.at(lat: s.lat, lon: s.lon, state: s.state); guard c.calendarID == nil, f.month > 6 else { continue }
            for p in lib.plants where p.frost?.type == .tender || p.frost?.type == .veryTender { for w in p.windows(c, year: 2027) where w.way != .seedIndoors { #expect(w.from >= l, "\(p.id) in \(s.name)"); #expect(w.from <= w.to) } } }
    }
    @Test func warmPlacesUsePublishedCalendars() {
        let miami = place("Miami", "FL"), phoenix = place("Phoenix", "AZ"), la = place("Los Angeles", "CA"), fresno = place("Fresno", "CA")
        #expect(miami.calendarID == "fl-south" && phoenix.calendarID == "az-low-desert" && la.calendarID == "ca-south-coast" && fresno.calendarID == "ca-valleys")
        #expect(place("Tampa", "FL").calendarID == "fl-central" && place("Jacksonville", "FL").calendarID == "fl-north" && place("San Francisco", "CA").calendarID == "ca-north-coast" && place("Sacramento", "CA").calendarID == "ca-valleys" && place("Brownsville", "TX").calendarID == "tx-south")
        #expect(place("Tucson", "AZ").calendarID == nil && place("Flagstaff", "AZ").calendarID == nil)
        // Nobody should be told to plant tomatoes in Phoenix or Miami in June.
        for c in [phoenix, miami] { let t = lib["tomato"]!.timing(c, on: Day(2027, 6, 20)); #expect(!t.isNow || t.window?.way == .seedIndoors) }; #expect(lib["leaf-lettuce"]!.timing(miami, on: Day(2027, 12, 20)).isNow)
    }
    @Test func coldAndDryPlaces() {
        let mpls = place("Minneapolis", "MN"), duluth = place("Duluth", "MN"), denver = place("Denver", "CO")
        for c in [mpls, duluth, denver] { let t = lib["tomato"]!; let w = t.windows(c, year: 2027).first { $0.way == .plant }; #expect(w != nil); print(c.station.name, "tomato", w.map { Say.range($0.from, $0.to) } ?? "-", "until", w?.stretch.map(Say.short) ?? "-") }
        #expect(!lib["tomato"]!.timing(duluth, on: Day(2027, 7, 15)).isNow, "too late in Duluth by mid July")
        #expect(!lib["okra"]!.timing(jc, on: Day(2027, 1, 12)).isNow)
    }
    @Test func hawaiiAndTheGulfCoast() {
        func at(_ la: Double, _ lo: Double, _ st: String, _ county: String?, _ up: Double? = nil) -> Climate { Climate.at(lat: la, lon: lo, state: st, county: county, elevation: up) }
        let honolulu = place("Honolulu", "HI"), kula = at(20.79, -156.33, "HI", "Maui County", 3000), volcano = at(19.44, -155.23, "HI", "Hawaii County", 3750)
        #expect(honolulu.calendarID == "hi-low" && kula.calendarID == "hi-upland" && volcano.calendarID == nil)
        #expect(honolulu.hasDates && !volcano.hasDates)
        if case .unknown = lib["tomato"]!.timing(honolulu, on: Day(2027, 4, 1)) { Issue.record("Hawaii has tomato dates now") }
        if case .unknown = lib["okra"]!.timing(honolulu, on: Day(2027, 4, 1)) {} else { Issue.record("no source gives okra dates for Hawaii") }
        #expect(at(30.4, -89.09, "MS", "Harrison County").calendarID == "ms-coast" && at(30.69, -88.04, "AL", "Mobile County").calendarID == "al-coast" && at(29.95, -90.07, "LA", "Orleans Parish").calendarID == "la-south")
        #expect(at(29.3, -94.8, "TX", "Galveston County").calendarID == "tx-galveston" && at(29.76, -95.37, "TX", "Harris County").calendarID == "tx-harris" && at(28.02, -97.05, "TX", "Aransas County").calendarID == "tx-aransas")
        // Without a county we can't tell, so a county guide never speaks for the whole state.
        for (la, lo, st) in [(33.5, -86.8, "AL"), (32.3, -90.2, "MS"), (32.8, -96.8, "TX"), (30.69, -88.04, "AL")] { #expect(at(la, lo, st, nil).calendarID == nil, "\(st)") }
        #expect(lib["basil"]!.windows(place("Miami", "FL"), year: 2027).contains { if case .published(let t) = $0.basis { t.contains("UF/IFAS") } else { false } })
        // Houston's own guide has nine crops. The rest still count from frost.
        let houston = at(29.76, -95.37, "TX", "Harris County"); #expect(lib["tomato"]!.windows(houston, year: 2027).contains { if case .frost = $0.basis { true } else { false } })
        // Carrots in Honolulu go in any day, so the end of December isn't a deadline.
        for d in [Day(2027, 12, 28), Day(2027, 1, 2)] { if case .now(let w, let left) = lib["carrot"]!.timing(honolulu, on: d) { #expect(w.allYear && left > 60) } else { Issue.record("carrots in Honolulu") } }
        for c in lib.calendars { for (id, s) in c.crops { #expect(!s.contains { a in s.contains { b in a.way == b.way && a.to.month == 12 && a.to.day == 31 && b.from.month == 1 && b.from.day == 1 && a != b } }, "\(c.id) \(id)") } }
        // Five people's first picks: everyone gets something to plant within half a year.
        for c in [honolulu, kula, place("Miami", "FL"), at(29.95, -90.07, "LA", "Orleans Parish")] { #expect(!Picks.soon(c, on: Day(2027, 1, 5), spaces: [], within: 180).isEmpty || !Picks.now(c, on: Day(2027, 1, 5), spaces: []).isEmpty, "\(c.station.name)") }
    }
    @Test func jeffersonCityToday() {
        let d = Example.summer; for id in ["carrot", "broccoli", "tomato", "leaf-lettuce", "garlic", "bush-beans", "spinach", "radish", "beet", "kale"] { print(id, lib[id]!.timing(jc, on: d)) }
        #expect(lib["carrot"]!.timing(jc, on: d).isNow || { if case .late = lib["carrot"]!.timing(jc, on: d) { true } else { false } }()); #expect(!Picks.now(jc, on: d, spaces: []).isEmpty)
        #expect(Picks.now(jc, on: Day(2027, 1, 12), spaces: []).allSatisfy { $0.timing.window?.way == .seedIndoors || $0.plant.frost?.type == .hardy })
    }
    @Test func harvests() {
        let t = lib["tomato"]!; let h = t.harvest(start: Day(2027, 5, 12), way: .plant, climate: jc)!; #expect(h.from == Day(2027, 5, 12) + 72); #expect(h.to <= jc.firstFrost(2027)!)
        #expect(t.daysToPick(.seedIndoors)!.low == 65 + 49)
    }
}

@Suite struct Water_ {
    func garden(_ rain: [Double], ahead: [Double] = [0, 0, 0], chance: Double = 0.9, covered: Bool = false, poured: Double? = nil, high: Double = 86) -> (WaterCheck, Garden) {
        var g = Example.garden(); let d = Example.summer; g.entries.removeAll { $0.kind == .watered }; g.spaces[0].covered = covered; if let poured { g.entries.append(Entry(day: d - 2, kind: .watered, spaceID: Example.bed, amount: poured)) }
        let days = rain.enumerated().map { WeatherDay(day: d - rain.count + $0, high: high, low: 66, rain: $1, chance: 1, seen: true) } + ahead.enumerated().map { WeatherDay(day: d + $0, high: high, low: 66, rain: $1, chance: chance, seen: false) }
        return (Water.check(g.spaces[0], g, Weather(days: days, updated: .now), on: d)!, g)
    }
    @Test func dryWeekMeansWater() { let (k, _) = garden([0, 0, 0, 0, 0, 0, 0]); if case .water(let i, let gal) = k.call { #expect(i <= 1 && gal > 5 && gal < 30) } else { Issue.record("\(k.call)") } }
    @Test func wetWeekMeansSkip() { let (k, _) = garden([0.5, 0.5, 0.4, 0, 0, 0.6, 0]); if case .skip(let u) = k.call { #expect(u > Example.summer) } else { Issue.record("\(k.call)") } }
    @Test func rainTonightMeansWait() { let (k, _) = garden([0, 0, 0.3, 0, 0, 0.2, 0], ahead: [0.9, 0, 0]); if case .rainComing(let r, _) = k.call { #expect(r == Example.summer) } else { Issue.record("\(k.call)") } }
    @Test func unlikelyRainDoesntCount() { let (k, _) = garden([0, 0, 0, 0, 0, 0, 0], ahead: [0.9, 0, 0], chance: 0.2); if case .water = k.call {} else { Issue.record("\(k.call)") } }
    @Test func roofKeepsRainOff() { let (k, _) = garden([0.5, 0.5, 0.5, 0.5, 0, 0, 0], covered: true); if case .water = k.call {} else { Issue.record("\(k.call)") } }
    @Test func whatYouPourCounts() { let (k, _) = garden([0, 0, 0, 0, 0, 0, 0], poured: 1.6); if case .skip = k.call {} else { Issue.record("\(k.call)") } }
    @Test func noWeatherNoGuess() { var g = Example.garden(); g.entries.removeAll { $0.kind == .watered }; #expect(Water.check(g.spaces[0], g, nil, on: Example.summer)?.call == .unknown) }
    @Test func potsNeedChecking() { let g = Example.garden(), k = Water.check(g.spaces[1], g, Example.weather(), on: Example.summer)!; #expect(k.call == .feel(inches: 1)) }
    @Test func heatNeedsMore() { let p = [lib["tomato"]!]; #expect(Water.need(p, high: 95)! > Water.need(p, high: 75)!) }
}

@Suite struct Jobs_ {
    let g = Example.garden(), d = Example.summer, w = Example.weather()
    @Test func aSummerDay() { let j = Jobs.on(d, g, w); for x in j { print(x.weight, x.kind, "|", x.title, "|", x.why) }; #expect(j.first?.title.hasSuffix("before the rain") ?? false); #expect(!j.contains { $0.kind == .water && $0.spaceID == Example.bed }); #expect(j.contains { $0.kind == .look }); #expect(j.count < 12); #expect(Set(j.map(\.id)).count == j.count) }
    @Test func theWeek() { for x in Jobs.ahead(d, days: 7, g, w) { print(Say.weekday(x.day), x.jobs.map(\.title)) } }
    @Test func doneGoesAway() { var g = g; let j = Jobs.on(d, g, w)[0]; g.marks.append(Mark(job: j.id, day: d, what: .done)); #expect(!Jobs.on(d, g, w).contains { $0.id == j.id }); g.marks = [Mark(job: j.id, day: d, what: .later(d + 2))]; #expect(!Jobs.on(d, g, w).contains { $0.id == j.id }); let part = j.id.hasPrefix("pick-rain-") ? String(j.id.dropFirst(10).split(separator: "+")[0]) : j.id; #expect(Jobs.on(d + 2, g, w).contains { $0.id.contains(part) }) }
    @Test func frostNight() { let d = Day(2027, 10, 19), g = Example.garden(d), w = Example.weather(d, frost: true), j = Jobs.on(d, g, w); for x in j { print(x.title, "|", x.why) }; #expect(j.first?.kind == .cover); #expect(!(j.first?.plantings.contains(Example.snake) ?? true)) }
    @Test func winterIsQuiet() { let d = Day(2027, 1, 12); let j = Jobs.on(d, Example.garden(d), nil); for x in j { print(x.title, x.why) }; #expect(j.count <= 2) }
    @Test func emptyGarden() { var e = Garden(); #expect(Jobs.on(d, e, w).isEmpty); e.places = g.places; #expect(Jobs.on(d, e, w).isEmpty) }
    @Test func missedBroccoli() {
        let p = g.planting(Example.broccoli)!, o = Recovery.options(p, g, on: d); for x in o { print(x.id, x.title, x.say, x.harvest.map { Say.range($0.from, $0.to) } ?? "-", x.verdict) }
        for x in o { print("   ", x.cold ?? "-") }
        #expect(o.filter { $0.id != "wait" }.allSatisfy { $0.cold?.contains("light frost") == true }, "broccoli lives through a light frost, so say so")
        #expect(o.contains { $0.id == "buy" && $0.works }); #expect(o.first { $0.id == "now" }?.works == false); #expect(o.first!.works)
    }
    @Test func missedTomatoes() {
        var g = g; let i = g.plantings.firstIndex { $0.id == Example.broccoli }!
        for id in ["tomato", "bush-beans", "cucumber", "zucchini", "leaf-lettuce", "carrot"] where lib[id] != nil {
            g.plantings[i].plantID = id; g.plantings[i].variety = nil; g.plantings[i].varietyDays = nil; g.plantings[i].way = lib[id]!.ways[0]
            let o = Recovery.options(g.plantings[i], g, on: d); for x in o { print(id, "|", x.title, "|", x.harvest.map { Say.range($0.from, $0.to) } ?? "-", "|", x.verdict, "|", x.cold ?? "-") }
            if id == "tomato" { #expect(o.filter { $0.id != "wait" && $0.id != "swap" }.allSatisfy { $0.cold?.hasPrefix("Frost kills tomatoes") == true && $0.cold?.contains("light frost") == false }) }
        }
    }
    @Test func firstDayFollowsThePlan() {
        let g = Example.firstDay(d), j = Jobs.on(d, g, w); for x in j { print("first day:", x.title, "|", x.why) }
        #expect(j.contains { $0.title.lowercased().contains("basil") }); #expect(j.contains { $0.title.lowercased().contains("carrot") }); #expect(!j.contains { $0.kind == .water })
    }
    @Test func whatIfFrostComesEarly() { let t = lib["tomato"]!; let a = WhatIf(plant: t, way: .plant, count: 2).run(from: Day(2027, 5, 12), jc), b = WhatIf(plant: t, shift: 60, way: .plant, frostEarly: true, count: 2).run(from: Day(2027, 5, 12), jc); #expect(a.pounds! > b.pounds!); #expect(b.weeks < a.weeks) }
}

@Suite struct Space_ {
    @Test func bedNeverOverlaps() {
        var g = Garden(); g.places = Example.garden().places; let s = Space(placeID: g.places[0].id, name: "Bed", kind: .bed); g.spaces = [s]
        for f in Food.all { for d in [Day(2027, 2, 10), Day(2027, 4, 20), Day(2027, 7, 28)] {
            let p = Plan.make(f.plants, g, spaces: [s], on: d); let c = g.climate!
            for (i, a) in p.rows.enumerated() { #expect(a.planting.count > 0); for q in a.planting.spots { #expect(q.x - q.r > -1 && q.x + q.r < s.width + 1 && q.y - q.r > -1 && q.y + q.r < s.length + 1) }
                for b in p.rows.dropFirst(i + 1) where a.planting.outside <= b.planting.leaves(c) && b.planting.outside <= a.planting.leaves(c) { for x in a.planting.spots { for y in b.planting.spots { #expect(hypot(x.x - y.x, x.y - y.y) >= (x.r + y.r) * 0.95, "\(f.id) \(a.plant.id) on \(b.plant.id)") } } } }
            print(f.name, d, p.rows.map { "\($0.planting.count) \($0.plant.id) \(Say.short($0.planting.planned))" }, "left:", p.left.map { "\($0.plant.id): \($0.why)" })
        } }
    }
    @Test func smallCropsSitInPatches() { #expect(Layout.perPatch(lib["carrot"]!) >= 12); #expect(Layout.perPatch(lib["tomato"]!) == 1) }
    @Test func exampleBedIsReal() { let g = Example.garden(), live = g.plantings.filter { $0.spaceID == Example.bed && $0.ended == nil }.flatMap(\.spots); for (i, a) in live.enumerated() { for b in live.dropFirst(i + 1) { #expect(hypot(a.x - b.x, a.y - b.y) >= (a.r + b.r) * 0.8, "\(a) \(b)") } } }
    @Test func shopping() { let g = Example.garden(); for x in Shopping.list(g, on: Example.summer) { print(x.group, x.name, x.amount, x.why) }; #expect(!Shopping.list(g, on: Example.summer).contains { $0.name.contains("Carrot") }, "there are carrot seeds in the box") }
}

@Suite struct Help_ {
    @Test func spotsOnTomato() { let g = Example.garden(), p = g.planting(Example.tomato)!, c = Diagnosis.conditions(p, g, Example.weather(), on: Example.summer); let r = Diagnosis.rank(lib["tomato"]!, signs: ["spots"], places: ["lowLeaves"], conditions: c); print(c, r.map { "\($0.id) \($0.score) \($0.sure)" }); #expect(["septoria", "early-blight"].contains(r[0].id)); #expect(r[0].sure != .veryLikely, "two leaf spots look alike") }
    @Test func onlyWhatFitsThePlant() { for p in lib.plants { for s in Sign.all { for x in Diagnosis.rank(p, signs: [s.id]) { #expect(x.problem.affects(p)) } } }; #expect(Diagnosis.rank(lib["pothos"]!, signs: ["yellow"], conditions: ["overwatered", "pot"]).first?.id == "too-much-water" || Diagnosis.rank(lib["pothos"]!, signs: ["yellow"], conditions: ["overwatered", "pot"]).first?.id == "root-rot"); #expect(Diagnosis.rank(lib["tomato"]!, signs: []).isEmpty) }
    @Test func packets() {
        let a = PacketReader.read(Example.packet, today: 2027); print(a); #expect(a.plantID == "carrot" && a.variety == "Danvers" && a.days == 75 && a.depth == 0.25 && a.spacing == 3 && a.sprout == [12, 21] && a.year == 2027 && a.company == "Seed Savers Exchange")
        let b = PacketReader.read(["Burpee", "Tomato, Cherry", "Sun Gold Hybrid", "Days to maturity: 57", "Plant ½ inch deep", "Space 24 in. apart", "Sell by 11/2026"], today: 2027); print(b); #expect(b.plantID == "cherry-tomato"); #expect(b.days == 57 && b.depth == 0.5 && b.spacing == 24 && b.year == 2026)
        let e = PacketReader.read(["Hello", "world"], today: 2027); #expect(e.found == 0)
    }
    @Test func questions() {
        let g = Example.garden(), w = Example.weather(), d = Example.summer
        let qs = ["Can I grow curry leaves in Missouri?", "Why aren’t my strawberries producing fruit?", "Should I water my tomatoes today?", "What can I grow after harvesting lettuce?", "Which plants need attention this weekend?", "How much soil do I need for my raised bed?", "How much soil for a 4 by 8 bed 10 inches deep?", "I forgot to plant my peppers. Is it too late?", "I’m leaving for a week. How should I prepare my garden?", "Is basil safe for dogs?", "are onions bad for cats", "When is the first frost?", "What can I plant today?", "How far apart do carrots go?", "Can basil grow next to tomatoes?", "I picked 2 pounds of tomatoes", "I watered the raised bed", "how often should I water my snake plant", "when are cucumbers ready", "who won the game last night", "is it too late for broccoli", "can I grow avocado", "How many days until radishes are ready?", "Do sweet potatoes grow in pots?"]
        for q in qs { let r = Ask.read(q), a = Ask.answer(q, g, w, on: d); print("Q: \(q)\n   [\(r.topic) \(r.plants.map(\.id))] \(a.text) \(a.more ?? "") \(a.actName ?? "")") }
        #expect(!Ask.answer("who won the game last night", g, w, on: d).known); #expect(!Ask.answer("can I grow avocado", g, w, on: d).known)
        #expect(Ask.read("Do sweet potatoes grow in pots?").plants.map(\.id) == ["sweet-potato"]); #expect(Ask.answer("Is basil safe for dogs?", g, w, on: d).text.contains("safe")); #expect(Ask.answer("are onions bad for cats", g, w, on: d).text.contains("Keep pets away"))
        if case .log(let p, let n, _)? = Ask.answer("I picked 2 pounds of tomatoes", g, w, on: d).act { #expect(p == "tomato" && n == 2) } else { Issue.record("no log") }
        // No question at all in an empty garden should crash.
        for q in qs { _ = Ask.answer(q, Garden(), nil, on: d) }
    }
    @Test func search() { #expect(lib.search("tomatoe").first?.id == "tomato"); #expect(lib.search("bhindi").first?.id == "okra" || lib.search("okra").first?.id == "okra"); #expect(lib.search("strawb").first?.id == "strawberry"); #expect(lib.search("zzzz").isEmpty) }
}

@Suite struct Look_ {
    @Test func year() { let y = YearBook(Example.garden(), year: 2027, today: Example.summer); print(y.grown, y.kinds, y.gardenDays, y.pounds, y.picked.map { "\($0.plantID) \($0.pounds)" }, y.spent, y.worth ?? -1, y.sown, y.came); #expect(y.pounds > 10 && y.kinds > 8 && y.best != nil) ; #expect(Money.line(Example.garden(), year: 2027, today: Example.summer).count > 5) }
    @Test func trip() { let g = Example.garden(), t = TripPlan.make(g.trips[0], g, Example.weather(), today: Example.summer); print(t.sheet(g.trips[0], g)); for b in t.before { print(b.title, "|", b.why) }; #expect(!t.before.isEmpty && !t.visits.isEmpty) }
    @Test func savesAndOpens() throws { let g = Example.garden(), e = JSONEncoder(), x = try JSONDecoder().decode(Garden.self, from: e.encode(g)); #expect(x == g); _ = try JSONDecoder().decode(Garden.self, from: Data("{}".utf8)) }
    @Test func stagesMoveOn() { let g = Example.garden(), p = g.planting(Example.tomato)!; var last = Stage.planned; for i in 0..<150 { let s = p.growth(on: p.started! + i, jc).stage; #expect(s >= last, "\(i) \(s) after \(last)"); last = s }; #expect(p.growth(on: Example.summer, jc).stage == .ready); #expect(p.size(on: Example.summer, jc) > 0.95 && p.size(on: p.started!, jc) < 0.4 && p.size(on: p.started! - 1, jc) == 0) }
    @Test func frostOdds() { #expect(jc.frostOdds(Day(2027, 4, 10))! > 0.4 && jc.frostOdds(Day(2027, 4, 10))! < 0.6); #expect(jc.frostOdds(Day(2027, 7, 1))! < 0.02); #expect(jc.frostOdds(Day(2027, 11, 25))! > 0.95) }
    @Test func sunlight() { #expect(abs(Sun.daylight(Day(2027, 6, 21), lat: 38.6) - 14.9) < 0.3); #expect(abs(Sun.daylight(Day(2027, 12, 21), lat: 38.6) - 9.4) < 0.3) }
    @Test func weatherReading() {
        let j = #"{"properties":{"maxTemperature":{"uom":"wmoUnit:degC","values":[{"validTime":"2027-07-28T13:00:00+00:00/PT13H","value":30},{"validTime":"2027-07-29T13:00:00+00:00/PT13H","value":28}]},"minTemperature":{"values":[{"validTime":"2027-07-29T01:00:00+00:00/PT13H","value":1}]},"quantitativePrecipitation":{"values":[{"validTime":"2027-07-29T00:00:00+00:00/PT6H","value":12.7}]},"probabilityOfPrecipitation":{"values":[{"validTime":"2027-07-29T02:00:00+00:00/PT6H","value":80}]},"temperature":{"values":[{"validTime":"2027-07-28T20:00:00+00:00/PT3H","value":29}]}}}"#
        let now = ISO8601DateFormatter().date(from: "2027-07-28T21:12:00Z")!, z = TimeZone(identifier: "America/Chicago")!; let f = WeatherSources.forecast(Data(j.utf8), zone: z, now: now)!; print(f)
        #expect(f.days[0].day == Day(2027, 7, 28) && abs(f.days[0].high! - 86) < 0.1 && abs(f.days[0].low! - 33.8) < 0.1); #expect(abs(f.days[0].rain + f.days[1].rain - 0.5) < 0.01); #expect(f.days[0].chance == 0.8 && f.rainStarts == 21 && f.temperature != nil)
        let p = WeatherSources.past(Data(#"{"data":[["2027-07-26",0.42,88,70],["2027-07-27","T","M",68],["2027-07-28",-999,-999,-999]]}"#.utf8)); #expect(p.count == 2 && p[0].rain == 0.42 && p[1].rain == 0 && p[1].high == nil)
        let s = WeatherSources.stations(Data(#"[{"STATION":"USW00003963","LONGITUDE":" -92.1558","ELEVATION":" 174.7","LATITUDE":" 38.5911","ANN-TMIN-PRBLST-T32FP10":" 04/24","ANN-TMIN-PRBLST-T32FP50":"   04/10","ANN-TMIN-PRBLST-T32FP90":" 03/27","NAME":"JEFFERSON CITY MEM AP, MO US","ANN-TMIN-PRBFST-T32FP10":"10/12","ANN-TMIN-PRBFST-T32FP50":"   10/26","ANN-TMIN-PRBFST-T32FP90":"11/08"}]"#.utf8), state: "MO", lat: 38.58, lon: -92.17); #expect(s.count == 1 && s[0].name == "Jefferson City" && s[0].lastFrost?.usual == MonthDay(4, 10) && s[0].lastFrost?.early == MonthDay(3, 27) && s[0].firstFrost?.late == MonthDay(11, 8))
    }
}

/// The people who open the app for the first time.
@Suite struct FirstDay {
    func garden(_ kinds: [SpaceKind], _ p: Place) -> Garden { var g = Garden(); g.places = [p]; g.placeID = p.id; g.spaces = kinds.map { Space(placeID: p.id, name: "\($0)", kind: $0) }; return g }
    func town(_ n: String, _ st: String) -> Place { let c = place(n, st); return Place(name: "Home", city: n, state: st, lat: c.station.lat, lon: c.station.lon, climate: c) }
    @Test func houseplantsNeedNoTown() {
        var g = garden([.room, .sill], .unset()); let d = Day(2027, 1, 5)
        #expect(g.allInside && g.place?.known == false && g.climate?.lastFrost(2027) == nil)
        let plan = Plan.make(["snake-plant", "basil", "tomato", "dill"], g, spaces: g.spaces, on: d)
        #expect(Set(plan.rows.map(\.plant.id)) == ["snake-plant", "basil", "dill"] && plan.rows.allSatisfy { $0.planting.planned == d }, "a windowsill pot can start in January"); #expect(plan.left.map(\.reason) == [.spot])
        // Plants they already have get a first check today, and nothing about frost or planting.
        for id in ["monstera", "pothos"] { g.plantings.append(lib[id]!.already(.growing, in: g.spaces[0], count: 1, on: d)) }
        let j = Jobs.on(d, g, nil); print(j.map { "\($0.title): \($0.why)" }); #expect(j.count == 1 && j[0].kind == .water)
        g.entries.append(Entry(day: d, kind: .watered, spaceID: g.spaces[0].id)); #expect(Jobs.on(d, g, nil).isEmpty)
        for q in Ask.ideasInside { let a = Ask.answer(q, g, nil, on: d); print(q, "->", a.text, a.more ?? ""); #expect(a.known, "\(q)") }
        #expect(Ask.answer("When do I plant tomatoes?", g, nil, on: d).act == .place); #expect(Ask.answer("What can I plant today?", g, nil, on: d).act == .place)
        // An outdoor plant never gets a made-up date.
        if case .unknown = lib["tomato"]!.timing(g.climate!, on: d) {} else { Issue.record("no town, no dates") }
        #expect(Picks.now(g.climate!, on: d, spaces: []).isEmpty)
    }
    @Test func alreadyGrowingIsNotAJobToPlant() {
        var g = garden([.bed], town("Jefferson City", "MO")); let d = Day(2027, 7, 1)
        for (id, far) in [("tomato", FarAlong.growing), ("leaf-lettuce", .picking), ("carrot", .small), ("strawberry", .growing)] { g.plantings.append(lib[id]!.already(far, in: g.spaces[0], count: 2, on: d)) }
        #expect(g.growing.count == 4 && g.current.allSatisfy { !$0.waiting })
        let j = Jobs.on(d, g, Example.weather(d)); for x in j { print(x.title, "|", x.why) }
        #expect(!j.contains { [.plant, .sow, .sowInside, .missed, .over, .sprouts, .care].contains($0.kind) }); #expect(j.contains { $0.kind == .pick && $0.title == "Pick your lettuce" }, "\(j.map(\.title))")
        let c = g.climate!; #expect(g.plantings[0].growth(on: d, c).stage < .ready && g.plantings[1].growth(on: d, c).stage == .ready)
        #expect(g.plantings[0].expected(c)!.from > d + 20)
        // A save made before this existed still opens.
        let old = try! JSONEncoder().encode(Example.garden()); #expect((try? JSONDecoder().decode(Garden.self, from: old)) != nil)
    }
    @Test func honoluluAndMiamiInJanuary() {
        for (n, st) in [("Honolulu", "HI"), ("Miami", "FL")] {
            let g = garden([.bed], town(n, st)), d = Day(2027, 1, 5), p = Plan.make(["tomato", "basil", "leaf-lettuce", "carrot"], g, spaces: g.spaces, on: d)
            for r in p.rows { print(n, r.plant.id, r.planting.way, r.planting.planned, r.window.map { Say.range($0.from, $0.to) } ?? "") }; for l in p.left { print(n, "left", l.plant.id, l.why) }
            #expect(p.rows.count == 4, "\(n)")
        }
        let g = garden([.bed], town("Honolulu", "HI")), p = Plan.make(["okra", "mint"], g, spaces: g.spaces, on: Day(2027, 1, 5)); #expect(p.rows.isEmpty && p.left.allSatisfy { $0.reason == .dates })
        #expect(Ask.answer("Can I grow curry leaves here?", g, nil, on: Day(2027, 1, 5)).more?.contains("cold") != true)
    }
}
