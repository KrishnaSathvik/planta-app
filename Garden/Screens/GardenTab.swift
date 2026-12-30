import SwiftUI
import Charts
import GardenKit

/// What's growing, where, and how is it doing?
struct GardenTab: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let s = m.garden.here
        PageScroll {
            VStack(alignment: .leading, spacing: 34) {
                if s.isEmpty {
                    PhotoView(.asset("space-bed")).frame(height: 280).clipShape(.rect(cornerRadius: 26, style: .continuous))
                    Headline("Where will you grow?", "Add a bed, some pots or a windowsill. We’ll draw it from above so you can see what fits.")
                    Button("Add a growing spot") { m.panel = .addSpace }.buttonStyle(MainButton())
                } else {
                    Headline(title)
                    ForEach(s) { SpaceCard(space: $0) }
                    Button { m.panel = .addSpace } label: { Label("Add a growing spot", systemImage: "plus") }.buttonStyle(SoftButton()).accessibilityIdentifier("addSpace")
                    links
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 36)
        }
        .background(Ink.page).navigationTitle("Garden").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Menu("Add", systemImage: "plus") { Button("Add a plant", systemImage: "leaf") { m.panel = .add(nil, nil) }; Button("Write a note", systemImage: "square.and.pencil") { m.panel = .note(nil) }; Button("Log a harvest", systemImage: "basket") { m.panel = .logHarvest(nil) }; Button("Add seeds I own", systemImage: "envelope") { m.panel = .packet } }.accessibilityIdentifier("addMenu") } }
    }
    private var title: String {
        let g = m.garden.growing, n = Set(g.map(\.plantID)).count, r = g.filter { m.standing($0).text == "Ready to pick" }.count
        return n == 0 ? "Nothing growing yet" : r > 0 ? "\(Say.count(n, "plant kind", "kinds of plants")) growing, \(r) ready to pick" : "\(Say.count(n, "kind of plant", "kinds of plants")) growing"
    }
    private var links: some View {
        VStack(spacing: 14) {
            NavigationLink(value: Route.journal) { Row(symbol: "photo.on.rectangle.angled", "Garden journal", "Photos and notes, newest first") }.buttonStyle(Press()).accessibilityIdentifier("journal")
            NavigationLink(value: Route.seeds) { Row(symbol: "envelope", "Seed box", m.garden.seeds.isEmpty ? "Keep track of the packets you own" : "\(Say.count(m.garden.seeds.count, "packet"))") }.buttonStyle(Press()).accessibilityIdentifier("seeds")
            let past = Set(m.garden.plantings.filter { $0.ended != nil }.compactMap { $0.ended?.year }).max()
            if let past { NavigationLink(value: Route.past(past)) { Row(symbol: "clock.arrow.circlepath", "Past plants", "What grew where, and how it went") }.buttonStyle(Press()).accessibilityIdentifier("past") }
        }
    }
}

struct SpaceCard: View {
    @Environment(AppModel.self) private var m
    let space: Space
    var body: some View {
        let live = m.garden.inSpace(space.id)
        VStack(alignment: .leading, spacing: 14) {
            NavigationLink(value: Route.space(space.id)) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { Text(space.name).font(.mid(21, .title3)).foregroundStyle(Ink.main); Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.sub); Spacer(); Text(room).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
                    switch space.kind {
                    case .bed, .ground: BedPicture(space: space, day: m.today, sideways: space.length > space.width).allowsHitTesting(false)
                    case .pots: PotsPicture(space: space, day: m.today, tags: true).allowsHitTesting(false)
                    default: HousePlants(plants: live)
                    }
                }.contentShape(.rect)
            }.buttonStyle(Press()).accessibilityIdentifier("space-\(space.name)")
        }
    }
    private var room: String {
        switch space.kind {
        case .bed, .ground: let u = GardenKit.Layout.used(m.garden, space, on: m.today, planned: false); return u < 0.02 ? "Empty" : u > 0.9 ? "Full" : "\(Int((u * 100).rounded()))% planted"
        case .pots: let n = m.garden.inSpace(space.id).filter { !$0.waiting }.reduce(0) { $0 + $1.count }; return n >= space.pots ? "All \(space.pots) in use" : "\(space.pots - n) empty"
        default: return Say.count(m.garden.inSpace(space.id).count, "plant")
        }
    }
}
struct HousePlants: View {
    @Environment(AppModel.self) private var m
    let plants: [Planting]
    var body: some View {
        if plants.isEmpty { Text("Nothing here yet.").font(.read(16)).foregroundStyle(Ink.sub) } else {
            ScrollView(.horizontal) { HStack(alignment: .top, spacing: 12) { ForEach(plants) { p in
                VStack(alignment: .leading, spacing: 8) { PhotoView(m.garden.picture(p, on: m.today)).frame(width: 148, height: 180).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(p.title).font(.semi(16)).foregroundStyle(Ink.main); if let w = m.nextWater(p) { Text(w).font(.read(14, .footnote)).foregroundStyle(Ink.sub) } }.frame(width: 148, alignment: .leading)
            } } }.scrollIndicators(.hidden)
        }
    }
}
extension AppModel {
    /// "Check in 3 days" for a houseplant.
    func nextWater(_ p: Planting) -> String? {
        guard let q = p.plant, q.indoor || garden.space(p.spaceID)?.indoors == true else { return nil }; let gap = Water.gapInside(q, on: today)?.first ?? 9, last = garden.lastWatered(p.spaceID, p.id) ?? p.started ?? today, d = last + gap
        return d <= today ? "Check the soil today" : "Check the soil \(Say.near(d, from: today))"
    }
}

// MARK: One space

/// A bed from above, on any day of the year.
struct SpaceView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var day: Day?
    @State private var pick: UUID?
    var body: some View {
        if let s = m.garden.space(id) {
            let d = day ?? m.today
            Page(s.name, spacing: 24) {
                switch s.kind {
                case .bed, .ground: Bed(space: s, day: Binding { d } set: { day = $0 }, pick: $pick)
                case .pots: Pots(space: s)
                default: Inside(space: s)
                }
            } foot: { Button("Add a plant here") { m.panel = .add(nil, id) }.buttonStyle(MainButton()).accessibilityIdentifier("addHere") }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Change", systemImage: "slider.horizontal.3") { m.panel = .editSpace(id) }.accessibilityIdentifier("editSpace") } }
        } else { Gone() }
    }

    struct Bed: View {
        @Environment(AppModel.self) private var m
        let space: Space
        @Binding var day: Day
        @Binding var pick: UUID?
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Headline(title, sub)
            }
            VStack(spacing: 10) {
                HStack(spacing: 5) { Image(systemName: "arrow.up").font(.system(size: 11, weight: .bold)); Text("North").font(.med(13, .caption)) }.foregroundStyle(Ink.sub)
                BedPicture(space: space, day: day, tags: true, selected: pick) { id in withAnimation(.snappy) { pick = pick == id ? nil : id } }
                    .frame(maxWidth: space.length > space.width * 1.4 ? 320 : .infinity)
            }.frame(maxWidth: .infinity)
            if let p = m.garden.planting(pick) {
                NavigationLink(value: Route.planting(p.id)) { Row(photo: m.garden.picture(p, on: m.today), p.title, "\(m.standing(p).text), \(Say.count(p.count, "plant"))") }.buttonStyle(Press()).padding(12).background(Ink.soft, in: .rect(cornerRadius: 22, style: .continuous)).accessibilityIdentifier("picked")
            }
            if let c = m.climate, let l = m.garden.place?.lat {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) { Text(day == m.today ? "Today" : Say.short(day)).font(.mid(21, .title3)).foregroundStyle(Ink.main); Spacer(); if day != m.today { Button("Back to today") { withAnimation { day = m.today } }.font(.semi(15, .subheadline)).foregroundStyle(Ink.greenText) } }
                    Text("Slide through the year to see the bed fill and empty.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub)
                    SeasonScrub(climate: c, lat: l, today: m.today, day: $day)
                }
                Turns(space: space, day: day)
            }
        }
        private var here: [Planting] { guard let c = m.climate else { return [] }; return m.garden.plantings.filter { $0.spaceID == space.id && !$0.spots.isEmpty && $0.size(on: day, c) > 0 } }
        private var title: String {
            let u = GardenKit.Layout.used(m.garden, space, on: day), n = Set(here.map(\.plantID)).count
            return n == 0 ? "Empty on \(Say.short(day))" : u > 0.92 ? "It’s full" : "Room for more"
        }
        private var sub: String {
            // Room that's only planned looks like bare soil, so say who it's kept for.
            let wait = here.filter { $0.started == nil }, u = GardenKit.Layout.used(m.garden, space, on: day, planned: false)
            let kept = wait.isEmpty ? "" : " The dashed circles are saved for \(Say.list(Array(Set(wait.compactMap { $0.plant?.many })).sorted()))."
            return "\(space.size), \(Say.number(space.sunHours)) hours of sun. About \(Int((u * 100).rounded()))% is planted\(day == m.today ? "" : " on \(Say.short(day))").\(kept)"
        }
    }

    /// Who has the bed when.
    struct Turns: View {
        @Environment(AppModel.self) private var m
        let space: Space, day: Day
        var body: some View {
            if let c = m.climate {
                let y = m.today.year, a = Day(y, 1, 1), b = Day(y, 12, 31)
                let ps = m.garden.plantings.filter { $0.spaceID == space.id && $0.outside <= b && $0.leaves(c) >= a && $0.outside.year == y }.sorted { $0.outside < $1.outside }
                if !ps.isEmpty {
                    Part("Who has the bed when", note: "Green is growing. Orange is picking time.") {
                        VStack(spacing: 9) {
                            ForEach(ps) { p in
                                let h = p.plant?.kind == .flower ? nil : p.expected(c), end = min(b, p.leaves(c)), from = p.outside
                                NavigationLink(value: Route.planting(p.id)) {
                                    HStack(spacing: 10) {
                                        Text(p.plant?.short ?? p.title).font(.med(14, .footnote)).foregroundStyle(Ink.main).frame(width: 96, alignment: .leading).lineLimit(1).minimumScaleFactor(0.8)
                                        GeometryReader { g in
                                            let w = g.size.width; let x: (Day) -> CGFloat = { (d: Day) -> CGFloat in w * CGFloat(min(365, max(0, d - a))) / 365 }
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(Ink.soft)
                                                Capsule().fill(Ink.green.opacity(p.started == nil ? 0.35 : 1)).frame(width: max(8, x(end) - x(from))).offset(x: x(from))
                                                if let h, h.from < end { Capsule().fill(Ink.orange.opacity(p.started == nil ? 0.45 : 1)).frame(width: max(8, x(end) - x(h.from))).offset(x: x(h.from)) }
                                                Rectangle().fill(Ink.main).frame(width: 2).padding(.vertical, -5).offset(x: x(day))
                                            }
                                        }.frame(height: 14)
                                    }.frame(minHeight: 26).contentShape(.rect)
                                }.buttonStyle(Press())
                            }
                        }.dynamicTypeSize(...DynamicTypeSize.xLarge)
                    }
                }
            }
        }
    }
    struct Pots: View {
        @Environment(AppModel.self) private var m
        let space: Space
        var body: some View {
            let live = m.garden.inSpace(space.id), used = live.filter { !$0.waiting }.reduce(0) { $0 + $1.count }
            Headline(used >= space.pots ? "Every pot is planted" : "\(Say.count(space.pots - used, "pot")) waiting for something", "\(space.size), \(Say.number(space.sunHours)) hours of sun.")
            PotsPicture(space: space, day: m.today, tags: true) { p in if let p { m.go(.planting(p)) } else { m.panel = .add(nil, space.id) } }
            if let k = Water.check(space, m.garden, m.weather, on: m.today) {
                let l = m.waterLine(k)
                Part(l.title, note: l.note) { Button("I watered") { m.panel = .water(space.id) }.buttonStyle(SoftButton()) }
            }
            List_(plants: live)
        }
    }
    struct Inside: View {
        @Environment(AppModel.self) private var m
        let space: Space
        var body: some View {
            let live = m.garden.inSpace(space.id)
            Headline(live.isEmpty ? "Nothing here yet" : Say.capital("\(Say.words(live.count)) plant\(live.count == 1 ? "" : "s") in here"), "Water by touch, not by date. These are the days to check.")
            if !live.isEmpty { Checks(plants: live) }
            List_(plants: live)
            Button("I watered these") { m.panel = .water(space.id) }.buttonStyle(SoftButton())
        }
    }
    /// The next four weeks of checks, one line of dots a plant.
    struct Checks: View {
        @Environment(AppModel.self) private var m
        let plants: [Planting]
        var body: some View {
            Part("When to check the soil, over the next four weeks") {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(plants) { p in
                        if let q = p.plant {
                            let gap = max(1, Water.gapInside(q, on: m.today)?.first ?? 9), last = m.garden.lastWatered(p.spaceID, p.id) ?? p.started ?? m.today, first = max(m.today, last + gap)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(p.title).font(.med(15, .subheadline)).foregroundStyle(Ink.main)
                                HStack(spacing: 3) { ForEach(0..<28, id: \.self) { i in let d = m.today + i, on = d >= first && (d - first) % gap == 0; Circle().fill(on ? Ink.blue : Ink.line).frame(maxWidth: .infinity).frame(height: on ? 12 : 6) } }.frame(height: 14)
                            }.accessibilityElement(children: .ignore).accessibilityLabel("\(p.title), check from \(Say.near(first, from: m.today)), then every \(gap) days")
                        }
                    }
                    HStack { Text("Today"); Spacer(); Text(Say.short(m.today + 27)) }.font(.read(13, .caption)).foregroundStyle(Ink.sub)
                }
            }
        }
    }
    struct List_: View {
        @Environment(AppModel.self) private var m
        let plants: [Planting]
        var body: some View { VStack(spacing: 10) { ForEach(plants) { p in NavigationLink(value: Route.planting(p.id)) { Row(photo: m.garden.picture(p, on: m.today), p.title, p.plant?.indoor == true ? m.nextWater(p) : m.standing(p).text) }.buttonStyle(Press()) } } }
    }
}
struct Gone: View { var body: some View { Page("Gone") { Headline("This isn’t here any more", "It may have been removed.") } } }

// MARK: One plant in my garden

struct PlantingView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var ask = false
    var body: some View {
        if let p = m.garden.planting(id), let q = p.plant {
            let c = m.climate(for: p), g = p.growth(on: m.today, c), open = m.garden.troubles.first { $0.plantingID == id && $0.closed == nil }
            PhotoPage(m.garden.picture(p, on: m.today), height: 380) {
                Headline(p.title, about(p))
                if let t = open { NavigationLink(value: Route.recovery(t.id)) { Row(photo: t.checks.last?.photo.map { Picture($0) }, "You’re watching a problem", t.problemID.flatMap { Library.shared.problem($0)?.name } ?? "Not sure what it is yet") }.buttonStyle(Press()).padding(12).background(Ink.orangeSoft, in: .rect(cornerRadius: 22, style: .continuous)).accessibilityIdentifier("watching") }
                if p.waiting { Waiting(p: p) } else if p.ended == nil, !q.indoor { Part(stageTitle(g, q), note: stageNote(p, g, q, c)) { StageLine(plant: q, growth: g) } }
                if p.active { Actions(p: p) }
                let mine = m.jobs.filter { $0.plantings.contains(id) && $0.kind != .water }
                if !mine.isEmpty { Part("What it needs now") { VStack(spacing: 14) { ForEach(mine) { JobRow(job: $0) } } } }
                if m.garden.entries.contains(where: { $0.plantingID == id && $0.kind == .height }) { HeightPart(p: p) }
                PhotosPart(p: p)
                Happened(p: p)
                VStack(spacing: 14) {
                    NavigationLink(value: Route.plant(q.id)) { Row(symbol: "leaf", "All about \(q.many)", "Care, neighbors and picking") }.buttonStyle(Press())
                    if !q.indoor, q.days != nil, p.ended == nil, m.garden.space(p.spaceID)?.indoors != true { NavigationLink(value: Route.whatIf(id)) { Row(symbol: "slider.horizontal.3", "What if I change the date?", "See how picking time moves") }.buttonStyle(Press()).accessibilityIdentifier("whatIf") }
                }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Menu("More", systemImage: "ellipsis") {
                if p.active { Button("Something’s wrong", systemImage: "exclamationmark.triangle") { m.panel = .whatsWrong(id) }; Button("Measure it", systemImage: "ruler") { m.panel = .height(id) } }
                if p.ended == nil { Button("It’s finished", systemImage: "checkmark") { m.panel = .end(id) } }
                Button("Remove it", systemImage: "trash", role: .destructive) { ask = true }
            }.accessibilityIdentifier("more") } }
            .confirmationDialog("Remove \(p.title) and its notes?", isPresented: $ask, titleVisibility: .visible) { Button("Remove", role: .destructive) { m.pop(); m.change { g in g.plantings.removeAll { $0.id == id }; g.entries.removeAll { $0.plantingID == id }; g.troubles.removeAll { $0.plantingID == id } } } } message: { Text("If it simply finished, choose “It’s finished” so it stays in your past plants.") }
        } else { Gone() }
    }
    private func about(_ p: Planting) -> String {
        let s = m.space(p).lowercased(), k = p.variety.map { "\($0), " } ?? ""
        if let e = p.ended { return "\(k)grew in the \(s) and finished \(Say.short(e))." }
        if p.waiting { return "\(Say.capital(k + "planned for the \(s)"))." }
        if p.added != nil { return Say.capital("\(k)\(Say.count(p.count, "plant")) in the \(s), growing since before you added it.") }
        return Say.capital("\(k)\(Say.count(p.count, "plant")) in the \(s) since \(Say.short(p.started!))\(p.started!.year != m.today.year ? ", \(p.started!.year)" : "").")
    }
    private func stageTitle(_ g: Growth, _ q: Plant) -> String {
        switch g.stage {
        case .ready: "Ready to pick"
        case .finished: "Its season is over"
        case .resting: "Resting until spring"
        default: g.harvest.map { q.kind == .flower ? "Flowers in about \(Say.span(max(1, $0.from - m.today)))" : "First \(q.many) in about \(Say.span(max(1, $0.from - m.today)))" } ?? g.stage.name(q)
        }
    }
    private func stageNote(_ p: Planting, _ g: Growth, _ q: Plant, _ c: Climate) -> String? {
        if g.stage == .ready, let h = g.harvest { return "Expect more until \(h.endsAtFrost ? "the first frost, " : "")around \(Say.short(h.to))." }
        guard let n = g.next, let d = g.nextDay, d > m.today else { return nil }
        return "\(n == .ready ? "Picking" : n.name(q)) from around \(Say.short(d)), if the weather’s normal."
    }
    struct Waiting: View {
        @Environment(AppModel.self) private var m
        let p: Planting
        var body: some View {
            Part(p.planned > m.today ? "Goes in \(Say.near(p.planned, from: m.today))" : "Planned for \(Say.short(p.planned))", note: p.expected(m.climate(for: p)).map { "You’d pick from \(Say.about($0.from))." }) {
                VStack(spacing: 10) {
                    Button("It’s planted") { m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == p.id }) { g.plantings[i].started = m.today; g.entries.append(GardenKit.Entry(day: m.today, kind: .planted, plantingID: p.id, spaceID: p.spaceID, plantID: p.plantID)) } }; m.say("Planted. Good luck to them.") }.buttonStyle(MainButton()).accessibilityIdentifier("planted")
                    NavigationLink(value: Route.howTo(p.plantID)) { Text("Show me how") }.buttonStyle(SoftButton())
                }
            }
        }
    }
    struct Actions: View {
        @Environment(AppModel.self) private var m
        let p: Planting
        var body: some View {
            HStack(spacing: 10) {
                act("Water", "drop.fill", Ink.blue) { m.panel = .water(p.spaceID) }
                if p.plant?.indoor != true, p.plant?.kind != .flower { act("Pick", "basket.fill", Ink.orange) { m.panel = .logHarvest(p.id) } }
                act("Note", "camera.fill", Ink.green) { m.panel = .note(p.id) }
                act("Problem", "exclamationmark.triangle.fill", Ink.orange) { m.panel = .whatsWrong(p.id) }
            }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
        private func act(_ t: String, _ s: String, _ c: Color, _ f: @escaping () -> Void) -> some View {
            Button(action: f) { VStack(spacing: 7) { Image(systemName: s).font(.system(size: 21)).foregroundStyle(c).frame(height: 24); Text(t).font(.semi(14, .footnote)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.8) }.frame(maxWidth: .infinity, minHeight: 72).background(Ink.soft, in: .rect(cornerRadius: 18, style: .continuous)) }.buttonStyle(Press()).accessibilityIdentifier("do-\(t)")
        }
    }
    struct HeightPart: View {
        @Environment(AppModel.self) private var m
        let p: Planting
        var body: some View {
            let e = m.garden.entries.filter { $0.plantingID == p.id && $0.kind == .height && $0.amount != nil }.sorted { $0.day < $1.day }, last = e.last!, full = p.plant?.height ?? 60
            Part("\(Say.inches(last.amount!)) tall on \(Say.short(last.day))", note: e.count > 1 ? "Up \(Say.inches(last.amount! - e[e.count - 2].amount!)) since \(Say.short(e[e.count - 2].day))." : nil) {
                Chart {
                    ForEach(e) { x in
                        AreaMark(x: .value("Day", x.day.date()), y: .value("Inches", x.amount!)).foregroundStyle(Ink.green.opacity(0.14)).interpolationMethod(.monotone)
                        LineMark(x: .value("Day", x.day.date()), y: .value("Inches", x.amount!)).foregroundStyle(Ink.green).lineStyle(.init(lineWidth: 4, lineCap: .round)).interpolationMethod(.monotone)
                    }
                    PointMark(x: .value("Day", last.day.date()), y: .value("Inches", last.amount!)).symbolSize(130).foregroundStyle(Ink.green)
                    RuleMark(y: .value("Usual", full)).foregroundStyle(Ink.faint).lineStyle(.init(lineWidth: 1.5, dash: [4, 4])).annotation(position: .top, alignment: .leading) { Text("Usual full height").font(.read(12, .caption)).foregroundStyle(Ink.sub) }
                }
                .chartYScale(domain: 0...max(full, last.amount!) * 1.12)
                .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in AxisValueLabel { if let d = v.as(Double.self) { Text("\(Int(d)) in").font(.read(12, .caption)).foregroundStyle(Ink.sub) } } } }
                .chartXAxis { AxisMarks(values: .stride(by: .month)) { v in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .frame(height: 170)
                Button("Measure it again") { m.panel = .height(p.id) }.buttonStyle(TextButton())
            }
        }
    }
    struct PhotosPart: View {
        @Environment(AppModel.self) private var m
        let p: Planting
        var body: some View {
            let e = m.garden.entries.filter { $0.plantingID == p.id && $0.photo != nil }.sorted { $0.day < $1.day }
            if !e.isEmpty {
                Part(e.count > 1 ? "From \(Say.short(e.first!.day)) to \(Say.short(e.last!.day))" : "Its first photo", to: .photos(p.id)) {
                    ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(e) { x in VStack(alignment: .leading, spacing: 6) { PhotoView(Picture(x.photo)).frame(width: 112, height: 148).clipShape(.rect(cornerRadius: 16, style: .continuous)); Text(Say.short(x.day)).font(.med(13, .caption)).foregroundStyle(Ink.sub) } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
                }
            }
        }
    }
    struct Happened: View {
        @Environment(AppModel.self) private var m
        let p: Planting
        @State private var all = false
        var body: some View {
            let e = m.garden.history(p.id).filter { $0.kind != .photo && $0.kind != .height }
            if !e.isEmpty {
                Part("What’s happened") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(all ? e : Array(e.prefix(5))) { EntryLine(entry: $0) }
                        if e.count > 5, !all { Button("Show all \(e.count)") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()) }
                    }
                }
            }
        }
    }
}
extension GardenKit.Entry {
    var symbol: (String, Color) {
        switch kind {
        case .watered: ("drop.fill", Ink.blue)
        case .fed: ("leaf.fill", Ink.green)
        case .cared: ("scissors", Ink.green)
        case .sprouted, .planted, .movedOut: ("arrow.up.circle.fill", Ink.green)
        case .flowered: ("camera.macro", Ink.orange)
        case .picked: ("basket.fill", Ink.orange)
        case .problem: ("exclamationmark.triangle.fill", Ink.orange)
        case .better: ("checkmark.circle.fill", Ink.green)
        case .covered: ("thermometer.snowflake", Ink.blue)
        case .height: ("ruler", Ink.green)
        case .finished: ("checkmark", Ink.sub)
        case .photo, .note: ("text.alignleft", Ink.sub)
        }
    }
    func words(_ g: Garden) -> String {
        let n = (plantID ?? g.planting(plantingID)?.plantID).flatMap { Library.shared[$0]?.many } ?? "plants"
        switch kind {
        case .watered: return amount.map { "Watered, about \(Say.number($0)) inches" } ?? "Watered"
        case .picked: return "Picked \(amount.map { "\(Say.pounds($0)) of " } ?? pieces.map { "\($0) " } ?? "some ")\(n)"
        case .planted: return text ?? "Planted"
        case .movedOut: return "Moved outside"
        case .sprouted: return text ?? "Came up"
        case .flowered: return text ?? "First flowers"
        case .height: return "\(Say.inches(amount ?? 0)) tall"
        case .covered: return "Covered for the cold"
        case .better: return "Looking better"
        case .fed: return text ?? "Fed"
        case .finished: return text ?? "Finished"
        default: return text ?? "Looked after"
        }
    }
}
struct EntryLine: View {
    @Environment(AppModel.self) private var m
    let entry: GardenKit.Entry
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: entry.symbol.0).font(.system(size: 15)).foregroundStyle(entry.symbol.1).frame(width: 22).accessibilityHidden(true)
            Text(entry.words(m.garden)).font(.med(16)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(Say.ago(entry.day, from: m.today)).font(.read(14, .footnote)).foregroundStyle(Ink.sub)
        }
    }
}
