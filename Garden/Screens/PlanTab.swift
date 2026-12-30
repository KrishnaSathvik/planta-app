import SwiftUI
import Charts
import GardenKit

/// What do I grow next, what do I need for it, and what's ahead?
struct PlanTab: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let y = m.today.year, b = YearBook(m.garden, year: y, today: m.today), any = !m.garden.current.isEmpty
        PageScroll {
            VStack(alignment: .leading, spacing: 34) {
                VStack(alignment: .leading, spacing: 18) {
                    if !any { PhotoView(.asset(m.inside ? "monstera" : "space-ground")).frame(height: 220).clipShape(.rect(cornerRadius: 26, style: .continuous)) }
                    Headline(any ? "What would you like to grow next?" : m.inside ? "Choose your first plants" : "Plan your garden", m.inside ? "Pick the plants you’d love. We’ll check your light and make a list to take to the store." : "Pick what you’d love to grow. We’ll work out where it goes, when to start and what to buy.")
                    Button(m.inside ? "Choose plants" : "Plan my garden") { m.panel = .plan }.buttonStyle(MainButton()).accessibilityIdentifier("plan")
                    let list = Shopping.list(m.garden, on: m.today), open = list.filter { !m.garden.shopping.bought.contains($0.id) }
                    NavigationLink(value: Route.shopping) { Row(symbol: "cart", "Shopping list", open.isEmpty ? "Nothing to buy right now" : "\(Say.count(open.count, "thing")) to get: \(Say.list(Array(open.prefix(2).map(\.name)) + (open.count > 2 ? ["more"] : [])).small)") }.buttonStyle(Press()).accessibilityIdentifier("shopping")
                }
                if m.inside { let ps = m.garden.growing.filter { $0.plant?.indoor == true }; if !ps.isEmpty { SpaceView.Checks(plants: ps) } } else { NextMonths() }
                if b.pounds > 0 { Harvested(book: b) }
                Part("Get ready") { VStack(spacing: 14) {
                    if let t = m.garden.trips.first(where: { $0.back >= m.today }) { NavigationLink(value: Route.trip(t.id)) { Row(symbol: "suitcase", "Your trip", Say.range(t.leave, t.back)) }.buttonStyle(Press()).accessibilityIdentifier("trip") } else { Button { m.panel = .trip } label: { Row(symbol: "suitcase", "Going away?", "Keep your plants alive while you’re gone") }.buttonStyle(Press()).accessibilityIdentifier("newTrip") }
                    if !m.inside {
                        NavigationLink(value: Route.calculator) { Row(symbol: "square.stack.3d.down.right", "How much soil do I need?", "Work out the bags") }.buttonStyle(Press()).accessibilityIdentifier("soil")
                        if m.climate?.lastFrost(y) != nil { NavigationLink(value: Route.winter) { Row(symbol: "snowflake", "Through the winter", "What to do when nothing grows") }.buttonStyle(Press()).accessibilityIdentifier("winter") }
                    }
                } }
                if b.grown > 0 { Part("Look back") { VStack(spacing: 14) {
                    NavigationLink(value: Route.year(y)) { Row(symbol: "book.pages", "Your \(String(y)) so far", "\(Say.count(b.kinds, "kind", "kinds")) grown, \(Say.count(b.gardenDays, "day")) in the garden") }.buttonStyle(Press()).accessibilityIdentifier("year")
                    if !m.inside { NavigationLink(value: Route.money) { Row(symbol: "dollarsign.circle", "Money", "What you spent, and what the store would have charged") }.buttonStyle(Press()).accessibilityIdentifier("money") }
                } } }
                if !m.inside, let c = m.climate, let p = m.garden.place { Daylight(lat: p.lat, climate: c) }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 36)
        }
        .background(Ink.page).navigationTitle("Plan").navigationBarTitleDisplayMode(.inline)
    }

    /// Everything planned or growing, on one line each.
    struct NextMonths: View {
        @Environment(AppModel.self) private var m
        var body: some View {
            if let c = m.climate {
                let ps = m.garden.current.filter { !($0.plant?.indoor ?? true) && !($0.plant?.perennial ?? true) && m.garden.space($0.spaceID)?.indoors == false }.sorted { ($0.expected(c)?.from ?? $0.outside) < ($1.expected(c)?.from ?? $1.outside) }
                if !ps.isEmpty {
                    VStack(alignment: .leading, spacing: 18) {
                        Part(title(ps, c)) { Lanes(plantings: ps, from: Day(m.today.year, m.today.month, 1) - (ps.contains { $0.started != nil } ? 31 : 0), months: ps.contains { $0.started != nil } ? 6 : 9) }
                        Key(("Growing", Ink.green), ("Picking time", Ink.orange), ("Frost date", Ink.blue))
                        NavigationLink(value: Route.timeline) { Text("See the whole year") }.buttonStyle(TextButton()).accessibilityIdentifier("timeline")
                    }
                }
            }
        }
        private func title(_ ps: [Planting], _ c: Climate) -> String {
            let next = ps.filter { ($0.expected(c)?.from ?? m.today) > m.today }.first, ready = ps.filter { p in p.active && p.expected(c).map { $0.from <= m.today && $0.to >= m.today } ?? false && p.plant?.kind != .flower }
            if let next, let h = next.expected(c), let n = next.plant?.many { return "\(Say.capital(n)) are next, around \(Say.short(h.from))" }
            return ready.isEmpty ? "What’s ahead" : "Picking \(Say.list(ready.prefix(3).compactMap { $0.plant?.many })) now"
        }
    }
    struct Harvested: View {
        @Environment(AppModel.self) private var m
        let book: YearBook
        var body: some View {
            Part("\(Say.pounds(book.pounds)) picked so far", note: "Bigger circles are bigger weeks.", to: .harvest) { HarvestDots(book: book, today: m.today) }
            Button("Log a harvest") { m.panel = .logHarvest(nil) }.buttonStyle(SoftButton()).padding(.top, -14).accessibilityIdentifier("logHarvest")
        }
    }
    struct Daylight: View {
        @Environment(AppModel.self) private var m
        let lat: Double, climate: Climate
        var body: some View {
            let d = m.today, h = Sun.daylight(d, lat: lat), w = (Sun.daylight(d + 7, lat: lat) - h) * 60, y = d.year
            Part("About \(Int((h).rounded())) hours of daylight, \(abs(w) < 1.5 ? "about steady" : "\(w < 0 ? "losing" : "gaining") \(Int(abs(w).rounded())) minutes a week")", note: "Most plants nearly stop growing under 10 hours.") {
                Chart {
                    ForEach(Array(stride(from: 0, through: 364, by: 7)), id: \.self) { i in
                        let x = Day(y, 1, 1) + i, v = Sun.daylight(x, lat: lat)
                        AreaMark(x: .value("Day", x.date()), yStart: .value("Base", 8), yEnd: .value("Hours", v)).foregroundStyle(Ink.orange.opacity(0.18)).interpolationMethod(.catmullRom)
                        LineMark(x: .value("Day", x.date()), y: .value("Hours", v)).foregroundStyle(Ink.orange).lineStyle(.init(lineWidth: 4, lineCap: .round)).interpolationMethod(.catmullRom)
                    }
                    RuleMark(y: .value("Ten", 10)).foregroundStyle(Ink.sub).lineStyle(.init(lineWidth: 1.5, dash: [4, 4]))
                    PointMark(x: .value("Day", d.date()), y: .value("Hours", h)).symbolSize(170).foregroundStyle(Ink.main).annotation(position: .top) { Text("Today").font(.semi(13, .caption)).foregroundStyle(Ink.main) }
                }
                .chartYScale(domain: 8...17).chartYAxis { AxisMarks(position: .trailing, values: [10, 14]) { v in AxisValueLabel { if let n = v.as(Int.self) { Text("\(n) hours").font(.read(12, .caption)).foregroundStyle(Ink.sub) } } } }
                .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .frame(height: 170).accessibilityLabel("Daylight through the year")
            }
        }
    }
}

/// One lane a planting, months across.
struct Lanes: View {
    @Environment(AppModel.self) private var m
    let plantings: [Planting], from: Day, months: Int
    var body: some View {
        if let c = m.climate {
            let to = from + Int(Double(months) * 30.44), span = CGFloat(to - from), frost = [c.firstFrost(from.year), c.lastFrost(from.year), c.lastFrost(from.year + 1)].compactMap { $0 }.filter { $0 > from && $0 < to }
            VStack(spacing: 8) {
                HStack(spacing: 0) { Color.clear.frame(width: 46, height: 1); GeometryReader { g in ForEach(marks(to), id: \.self) { d in Text(Say.monthShort(d.month)).font(.read(12, .caption)).foregroundStyle(Ink.sub).fixedSize().offset(x: g.size.width * CGFloat(d - from) / span) } } }.frame(height: 16)
                ForEach(plantings) { p in
                    let h = p.plant?.kind == .flower ? nil : p.expected(c), start = max(from, p.started ?? p.planned), end = min(to, p.leaves(c)), dim = p.started == nil
                    NavigationLink(value: p.waiting && p.planned < m.today ? Route.missed(p.id) : Route.planting(p.id)) {
                        HStack(spacing: 10) {
                            PhotoView(.asset(p.plantID)).frame(width: 36, height: 36).clipShape(.rect(cornerRadius: 10, style: .continuous))
                            GeometryReader { g in
                                let w = g.size.width; let x: (Day) -> CGFloat = { (d: Day) -> CGFloat in w * CGFloat(min(to, max(from, d)) - from) / span }
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Ink.soft)
                                    if end > start { Capsule().fill(Ink.green.opacity(dim ? 0.4 : 1)).frame(width: max(10, x(end) - x(start))).offset(x: x(start)) }
                                    if let h, h.from < end { Capsule().fill(Ink.orange.opacity(dim ? 0.5 : 1)).frame(width: max(10, x(end) - x(h.from))).offset(x: x(h.from)) }
                                    ForEach(frost, id: \.self) { f in Rectangle().fill(Ink.blue).frame(width: 2.5).padding(.vertical, -3).offset(x: x(f)) }
                                    Rectangle().fill(Ink.main).frame(width: 2).padding(.vertical, -3).offset(x: x(m.today))
                                }
                            }.frame(height: 16).padding(.top, 22).overlay(alignment: .topLeading) { Text(p.plant?.short ?? p.title).font(.med(13, .caption)).foregroundStyle(Ink.main).lineLimit(1) }
                        }.frame(minHeight: 46).contentShape(.rect)
                    }.buttonStyle(Press()).accessibilityLabel("\(p.title)").accessibilityValue(h.map { "Pick \(Say.range($0.from, $0.to))" } ?? "")
                }
            }.dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
    }
    private func marks(_ to: Day) -> [Day] { (0..<months + 1).filter { months < 9 || $0 % 2 == 0 }.map { i in let q = from.month - 1 + i; return Day(from.year + q / 12, q % 12 + 1, 1) }.filter { $0 >= from && $0 < to - 8 } }
}

/// A row of circles for each crop. The bigger the circle, the bigger the week.
struct HarvestDots: View {
    let book: YearBook, today: Day
    var body: some View {
        let crops = book.picked.filter { $0.pounds > 0 }.prefix(7), first = (book.weeks.first?.week ?? today) - 4, last = max(today, book.weeks.last?.week ?? today) + 6, top = book.weeks.map(\.pounds).max() ?? 1
        Chart(book.weeks.filter { w in crops.contains { $0.plantID == w.plantID } }) { w in
            PointMark(x: .value("Week", w.week.date()), y: .value("Plant", Library.shared[w.plantID]?.short ?? w.plantID))
                .symbolSize(70 + 620 * w.pounds / top).foregroundStyle(Ink.orange.opacity(0.85))
        }
        .chartXScale(domain: first.date()...last.date())
        .chartYScale(domain: crops.map { Library.shared[$0.plantID]?.short ?? $0.plantID })
        .chartYAxis { AxisMarks(position: .leading) { v in AxisGridLine().foregroundStyle(Ink.line); AxisValueLabel { if let s = v.as(String.self) { Text(s).font(.med(14, .footnote)).foregroundStyle(Ink.main) } } } }
        .chartXAxis { AxisMarks(values: (0..<14).map { i in let q = first.month - 1 + i; return Day(first.year + q / 12, q % 12 + 1, 1) }.filter { $0 >= first && $0 < last - 9 }.map { $0.date() }) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
        .frame(height: CGFloat(crops.count) * 42 + 26)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel("Harvest by week")
    }
}

struct TimelineView_: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let c = m.climate {
            let a = Day(m.today.year, 1, 1), b = Day(m.today.year, 12, 31), ps = m.garden.plantings.filter { p in let s = p.started ?? p.planned; return s <= b && p.leaves(c) >= a && !(p.plant?.indoor ?? false) && s.year == m.today.year }.sorted { ($0.started ?? $0.planned) < ($1.started ?? $1.planned) }
            Page("The whole year") {
                Headline("\(Say.count(ps.count, "planting")) in \(String(m.today.year))", "Tap one to open it.")
                Lanes(plantings: ps, from: a, months: 12)
                Key(("Growing", Ink.green), ("Picking time", Ink.orange), ("Usual frost dates", Ink.blue), ("Today", Ink.main))
            }
        } else { Gone() }
    }
}

struct ShoppingView: View {
    @Environment(AppModel.self) private var m
    @State private var extra = ""
    var body: some View {
        let list = Shopping.list(m.garden, on: m.today), left = list.filter { !m.garden.shopping.bought.contains($0.id) }.count + m.garden.shopping.extra.filter { !m.garden.shopping.bought.contains($0) }.count
        Page("Shopping list") {
            Headline(list.isEmpty && m.garden.shopping.extra.isEmpty ? "Nothing to buy" : left == 0 ? "You’ve got everything" : "\(Say.count(left, "thing")) to get", list.isEmpty ? "When you plan new plants, what they need shows up here. Seeds you already own are left off." : "Seeds you already own are left off.")
            ForEach(["Plants", "Seeds", "Soil", "Supports"], id: \.self) { g in
                let a = list.filter { $0.group == g }
                if !a.isEmpty { Part(g) { VStack(spacing: 10) { ForEach(a) { i in tick(i.id, "\(i.name), \(i.amount)", i.why) } } } }
            }
            Part("Anything else") {
                VStack(spacing: 10) {
                    ForEach(m.garden.shopping.extra, id: \.self) { tick($0, $0, nil) }
                    HStack(spacing: 10) {
                        TextField("Add something", text: $extra).font(.read(17)).padding(.horizontal, 16).frame(minHeight: 52).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)).onSubmit(add).accessibilityIdentifier("extra")
                        if !extra.isEmpty { Button("Add", action: add).font(.semi(17)).foregroundStyle(Ink.greenText).frame(minHeight: 52).padding(.horizontal, 8) }
                    }
                }
            }
        }
        .toolbar { if left > 0 { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: text(list)) } } }
    }
    private func add() { let t = extra.trimmingCharacters(in: .whitespaces); guard !t.isEmpty else { return }; m.change { if !$0.shopping.extra.contains(t) { $0.shopping.extra.append(t) } }; extra = "" }
    private func tick(_ id: String, _ t: String, _ s: String?) -> some View { Choice(t, s, on: m.garden.shopping.bought.contains(id)) { m.change { if $0.shopping.bought.remove(id) == nil { $0.shopping.bought.insert(id) } } } }
    private func text(_ l: [ShoppingItem]) -> String { "Garden shopping\n" + (l.filter { !m.garden.shopping.bought.contains($0.id) }.map { "- \($0.name), \($0.amount)" } + m.garden.shopping.extra.filter { !m.garden.shopping.bought.contains($0) }.map { "- \($0)" }).joined(separator: "\n") }
}

// MARK: A missed date

struct MissedView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    var body: some View {
        if let p = m.garden.planting(id), let q = p.plant, let c = m.climate {
            let o = Recovery.options(p, m.garden, on: m.today), best = o.first { $0.works }, frost = q.nextFirstFrost(after: m.today, c)
            Page("A new plan") {
                Headline(best == nil ? "It’s too late for \(q.many) this year" : best!.id == "wait" ? "Leave \(q.many) for \(best!.title.replacingOccurrences(of: "Wait for ", with: ""))" : "There’s still time", "You planned \(q.many) for \(Say.short(p.planned)). \(best == nil ? "These won’t beat the cold." : "Here’s what still works, best first.")")
                VStack(spacing: 14) { ForEach(o) { x in OptionCard(option: x, best: x.id == best?.id, frost: frost, today: m.today) { choose(x, p, q) } } }
                Button("Take \(q.many) off my plan") { m.pop(); m.change { g in g.plantings.removeAll { $0.id == id } }; m.say("Taken off your plan.") }.buttonStyle(TextButton())
            }
        } else { Gone() }
    }
    private func choose(_ o: WayForward, _ p: Planting, _ q: Plant) {
        m.pop()
        m.change { g in
            guard let i = g.plantings.firstIndex(where: { $0.id == id }) else { return }
            switch o.act {
            case .plant(let w, let v, let d): g.plantings[i].way = w; g.plantings[i].planned = o.start; if let v { g.plantings[i].variety = v; g.plantings[i].varietyDays = d }
            case .swap(let s): var n = g.plantings[i]; n.plantID = s; n.variety = nil; n.varietyDays = nil; n.planned = o.start; n.way = o.harvest == nil ? n.way : (Library.shared[s]?.timing(g.climate!, on: m.today).window?.way ?? n.way)
                if let sp = g.space(n.spaceID), let np = Library.shared[s], !n.spots.isEmpty { let around = GardenKit.Layout.spots(g, sp, from: o.start, to: o.start + 60, except: n.id), k = Plan.count(np, in: sp); if let f = GardenKit.Layout.place(np, count: k, in: sp, around: around) { n.spots = f; n.count = k } else if let f = GardenKit.Layout.place(np, count: GardenKit.Layout.perPatch(np), in: sp, around: around) { n.spots = f; n.count = GardenKit.Layout.perPatch(np) } }
                g.plantings[i] = n
            case .wait(let d): g.plantings[i].planned = d
            }
        }
        m.say("Your plan is updated.")
    }
    struct OptionCard: View {
        let option: WayForward, best: Bool, frost: Day?, today: Day, go: () -> Void
        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Stamp(said, option.works ? (best ? Ink.greenText : Ink.sub) : Ink.orangeText)
                    Text(option.title).font(.mid(21, .title3)).foregroundStyle(Ink.main)
                    Text(option.say).font(.read(16)).foregroundStyle(Ink.sub)
                }.fixedSize(horizontal: false, vertical: true)
                if let h = option.harvest, option.id != "wait" { Race(start: option.start, pick: h.from, end: option.works ? h.to : h.from + 21, frost: frost, today: today) }
                if let cold = option.cold { Text(cold).font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
                if option.works { if best { Button("Do this", action: go).buttonStyle(MainButton()).accessibilityIdentifier("choose-\(option.id)") } else { Button("Choose this", action: go).buttonStyle(TextButton()).accessibilityIdentifier("choose-\(option.id)") } }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Ink.soft, in: .rect(cornerRadius: 24, style: .continuous)).opacity(option.works ? 1 : 0.75)
        }
        private var said: String { switch option.verdict { case .works: option.id == "wait" ? "Safe choice" : best ? "Best choice" : "Works"; case .tight: "Close call"; case .tooLate: "Too late this year" } }
    }
    /// The plant racing the frost.
    struct Race: View {
        let start: Day, pick: Day, end: Day, frost: Day?, today: Day
        var body: some View {
            let last = max(end, frost ?? end) + 14, span = CGFloat(last - today)
            VStack(spacing: 6) {
                GeometryReader { g in
                    let w = g.size.width; let x: (Day) -> CGFloat = { (d: Day) -> CGFloat in w * CGFloat(max(0, d - today)) / span }
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.line)
                        Capsule().fill(Ink.green).frame(width: max(10, x(pick) - x(start))).offset(x: x(start))
                        Capsule().fill(Ink.orange).frame(width: max(12, x(end) - x(pick))).offset(x: x(pick))
                        if let frost { Rectangle().fill(Ink.blue).frame(width: 3).padding(.vertical, -6).offset(x: x(frost)) }
                    }
                }.frame(height: 16)
                HStack { Text("Pick from \(Say.short(pick))").foregroundStyle(Ink.orangeText); Spacer(); if let frost { Text("Frost \(Say.short(frost))").foregroundStyle(Ink.blueText) } }.font(.med(14, .footnote))
            }.accessibilityElement(children: .combine)
        }
    }
}

/// Move the date, see what happens to the harvest.
struct WhatIfView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var shift = Drafts.shift
    @State private var early = false
    @State private var count: Double?
    var body: some View {
        if let p = m.garden.planting(id), let q = p.plant, let c = m.climate {
            let base = p.started ?? p.planned, n = Int(count ?? Double(p.count)), now = WhatIf(plant: q, way: p.way, count: p.count).run(from: base, c), new = WhatIf(plant: q, shift: Int(shift), way: p.way, frostEarly: early, count: n).run(from: base, c)
            Page("What if") {
                Headline(title(now, new, q), new.fails ? "The cold would come before there’s anything to pick." : new.from.map { "You’d pick from about \(Say.short($0)) for \(Say.number(new.weeks)) weeks." })
                Compare2(now: now, new: new, base: base)
                Part("Start \(shift == 0 ? "on \(Say.short(base))" : "\(Say.span(Int(abs(shift)))) \(shift < 0 ? "earlier" : "later"), \(Say.short(base + Int(shift)))")") { Slider(value: $shift, in: -42...42, step: 7).tint(Ink.green).accessibilityLabel("Start date").accessibilityValue(Say.short(base + Int(shift))).accessibilityIdentifier("shift") }
                Count("How many plants", Binding { count ?? Double(p.count) } set: { count = $0 }, 1...60, n == 1 ? "plant" : "plants")
                Toggle(isOn: $early) { VStack(alignment: .leading, spacing: 2) { Text("The first frost comes early").font(.semi(17)).foregroundStyle(Ink.main); Text("Like it does one year in ten.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.tint(Ink.blue)
                Text("These are estimates from how long \(q.many) usually take and your 30 year frost dates. Weather and care change them.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
            } foot: { if p.waiting, shift != 0 { Button("Move it to \(Say.short(base + Int(shift)))") { m.change { g in if let i = g.plantings.firstIndex(where: { $0.id == id }) { g.plantings[i].planned = base + Int(shift) } }; m.pop(); m.say("Moved.") }.buttonStyle(MainButton()) } }
        } else { Gone() }
    }
    private func title(_ a: WhatIf.Outcome, _ b: WhatIf.Outcome, _ q: Plant) -> String {
        if b.fails { return "You’d get nothing from it" }
        guard let x = a.pounds, let y = b.pounds, x > 0 else { return abs(b.weeks - a.weeks) < 0.6 ? "About the same harvest" : b.weeks > a.weeks ? "\(Say.number(b.weeks - a.weeks)) more weeks of picking" : "\(Say.number(a.weeks - b.weeks)) fewer weeks of picking" }
        let d = (y - x) / x; return abs(d) < 0.06 ? "About \(Say.pounds(y)) of \(q.many)" : "About \(Say.pounds(y)) of \(q.many), \(Int((abs(d) * 100).rounded()))% \(d > 0 ? "more" : "less")"
    }
    struct Compare2: View {
        let now: WhatIf.Outcome, new: WhatIf.Outcome, base: Day
        var body: some View {
            let a = min(now.start, new.start), z = max(now.to ?? base, new.to ?? base, new.frost ?? base) + 10, span = CGFloat(z - a)
            VStack(alignment: .leading, spacing: 14) { lane("As it is", now, a, span); lane("With your change", new, a, span); if let f = new.frost { Text("Blue line: first frost, about \(Say.short(f)).").font(.read(14, .footnote)).foregroundStyle(Ink.sub) } }.animation(.snappy, value: new)
        }
        private func lane(_ t: String, _ o: WhatIf.Outcome, _ a: Day, _ span: CGFloat) -> some View {
            VStack(alignment: .leading, spacing: 6) {
                Text(t).font(.med(15, .subheadline)).foregroundStyle(Ink.main)
                GeometryReader { g in
                    let w = g.size.width; let x: (Day) -> CGFloat = { (d: Day) -> CGFloat in w * CGFloat(max(0, d - a)) / span }
                    ZStack(alignment: .leading) {
                        Capsule().fill(Ink.soft)
                        if let f = o.from { Capsule().fill(Ink.green).frame(width: max(8, x(min(f, o.frost ?? f)) - x(o.start))).offset(x: x(o.start)); if !o.fails, let t = o.to { Capsule().fill(Ink.orange).frame(width: max(8, x(t) - x(f))).offset(x: x(f)) } }
                        if let f = o.frost { Rectangle().fill(Ink.blue).frame(width: 3).padding(.vertical, -5).offset(x: x(f)) }
                    }
                }.frame(height: 22)
            }.accessibilityElement(children: .ignore).accessibilityLabel(t).accessibilityValue(o.from.map { "Pick from \(Say.short($0))" } ?? "No harvest")
        }
    }
}

// MARK: Looking back

struct HarvestView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let b = YearBook(m.garden, year: m.today.year, today: m.today), old = YearBook(m.garden, year: m.today.year - 1, today: m.today)
        Page("Harvest") {
            Headline(b.pounds > 0 ? "\(Say.pounds(b.pounds)) picked in \(String(m.today.year))" : "Nothing picked yet", b.best.flatMap { x in Library.shared[x.plantID].map { "Most of it was \($0.many), \(Say.pounds(x.pounds))." } } ?? "Log your first bowl and it’ll show up here.")
            if b.pounds > 0 {
                HarvestDots(book: b, today: m.today)
                Part("By plant") {
                    let top = b.picked.first?.pounds ?? 1
                    VStack(spacing: 16) { ForEach(b.picked.filter { $0.pounds > 0 || $0.pieces > 0 }) { t in
                        HStack(spacing: 14) { PhotoView(.asset(t.plantID)).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 14, style: .continuous))
                            VStack(alignment: .leading, spacing: 7) { HStack { Text(Library.shared[t.plantID]?.short ?? "").font(.semi(16)); Spacer(); Text(t.pounds > 0 ? Say.pounds(t.pounds) : "\(t.pieces)").font(.semi(16)) }.foregroundStyle(Ink.main); GeometryReader { g in Capsule().fill(Ink.orange).frame(width: max(6, g.size.width * t.pounds / max(0.01, top))) }.frame(height: 8) } }.accessibilityElement(children: .combine)
                    } }
                }
                if old.pounds > 0 { Text("Last year you picked \(Say.pounds(old.pounds)) in all.").font(.med(17)).foregroundStyle(Ink.main) }
            } else { PhotoView(.asset("harvest-basket")).frame(height: 240).clipShape(.rect(cornerRadius: 24, style: .continuous)) }
        } foot: { Button("Log a harvest") { m.panel = .logHarvest(nil) }.buttonStyle(MainButton()).accessibilityIdentifier("log") }
    }
}

struct YearView: View {
    @Environment(AppModel.self) private var m
    let year: Int
    var body: some View {
        let b = YearBook(m.garden, year: year, today: m.today), photo = b.photos.last { !($0.photo ?? "").contains("problem") }
        PhotoPage(photo.map { Picture($0.photo) } ?? .asset("harvest-basket"), height: 360) {
            Headline(year == m.today.year ? "Your \(String(year)) so far" : "Your \(String(year))", summary(b))
            Part("\(Say.count(b.gardenDays, "day")) in the garden", note: "Each square is a day. Darker means you did more.") { Squares(activity: b.activity, year: year, today: m.today) }
            if let best = b.best, let p = Library.shared[best.plantID] { Part("\(Say.capital(p.many)) fed you best") { HStack(spacing: 16) { PhotoView(.asset(p.id)).frame(width: 110, height: 110).clipShape(.rect(cornerRadius: 22, style: .continuous)); VStack(alignment: .leading, spacing: 4) { Text(Say.pounds(best.pounds)).font(.head(34, .largeTitle)).foregroundStyle(Ink.orangeText); Text("over \(Say.count(best.times, "picking"))").font(.read(16)).foregroundStyle(Ink.sub) } } } }
            if b.sown > 0, b.came > 0 { Part("\(Int((Double(b.came) / Double(b.sown) * 100).rounded()))% of your seeds came up", note: "\(b.came) of the \(b.sown) you counted.") { Sprouted(sown: b.sown, came: b.came) } }
            Part("Good to know") {
                VStack(alignment: .leading, spacing: 14) {
                    if let f = b.first { fact("First harvest", "\(Say.short(f.day)), \(Library.shared[f.plantID ?? ""]?.many ?? "")") }
                    if let l = b.longest, let p = l.plant { fact("Longest in the ground", "\(Say.capital(p.many)), \(Say.span((l.ended ?? m.today) - l.started!))") }
                    if b.recovered > 0 { fact("Plants you brought back", "\(b.recovered)") }
                    if b.lost > 0 { fact("Plants lost", "\(b.lost). It happens to every gardener.") }
                }
            }
            if b.photos.count > 2 { Part("The year in photos") { ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(b.photos) { e in PhotoView(Picture(e.photo)).frame(width: 130, height: 170).clipShape(.rect(cornerRadius: 18, style: .continuous)) } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20) } }
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: "My garden in \(String(year)): \(summary(b))") } }
    }
    private func summary(_ b: YearBook) -> String { "\(Say.count(b.kinds, "kind of plant", "kinds of plants")) grown\(b.pounds > 0 ? " and \(Say.pounds(b.pounds)) of food picked" : "")." }
    private func fact(_ a: String, _ b: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(a).font(.read(15, .subheadline)).foregroundStyle(Ink.sub); Text(b).font(.semi(18)).foregroundStyle(Ink.main) }.accessibilityElement(children: .combine) }
    /// A year of days.
    struct Squares: View {
        let activity: [Day: Int], year: Int, today: Day
        var body: some View {
            let a = Day(year, 1, 1), start = a - a.weekday
            VStack(spacing: 8) {
                HStack(spacing: 2) { ForEach(0..<53, id: \.self) { w in VStack(spacing: 2) { ForEach(0..<7, id: \.self) { k in
                    let d = start + w * 7 + k, n = activity[d] ?? 0
                    Rectangle().fill(d.year != year || d > today ? .clear : n == 0 ? Ink.line : Ink.green.opacity(n == 1 ? 0.45 : n == 2 ? 0.72 : 1)).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 1.5))
                } } } }
                HStack { ForEach(["Jan", "Apr", "Jul", "Oct"], id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) } }.font(.read(12, .caption)).foregroundStyle(Ink.sub)
            }.dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityElement().accessibilityLabel("Days in the garden").accessibilityValue("\(activity.count)")
        }
    }
    /// One seed, one dot.
    /// A dot for each seed. Green ones came up.
    struct Sprouted: View {
        let sown: Int, came: Int
        var body: some View {
            let n = min(100, sown), k = Int((Double(came) / Double(sown) * Double(n)).rounded())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 20), spacing: 5) { ForEach(0..<n, id: \.self) { i in Circle().fill(i < k ? Ink.green : Ink.faint).aspectRatio(1, contentMode: .fit) } }.accessibilityHidden(true)
        }
    }
}

struct MoneyView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let y = m.today.year, b = YearBook(m.garden, year: y, today: m.today), line = Money.line(m.garden, year: y, today: m.today), left = (b.worth ?? 0) - b.spent
        Page("Money") {
            if b.spent == 0 && b.worth == nil { Headline("Is the garden paying for itself?", "Add what you spend and what vegetables cost at your store. We’ll do the sums as you pick."); PhotoView(.asset("harvest-basket")).frame(height: 220).clipShape(.rect(cornerRadius: 24, style: .continuous)) }
            else {
                Headline(b.worth == nil ? "You’ve spent \(usd(b.spent)) this year" : left >= 0 ? "You’re \(usd(left)) ahead" : "\(usd(-left)) to go until it pays off", b.worth.map { "\(usd(b.spent)) spent. What you picked would have cost \(usd($0)) at your prices." } ?? "Add your store’s prices to see what your harvest is worth.")
                if line.count > 1 {
                    Chart {
                        ForEach(line) { p in
                            AreaMark(x: .value("Day", p.day.date()), yStart: .value("Zero", 0), yEnd: .value("Dollars", p.balance)).foregroundStyle((p.balance < 0 ? Ink.orange : Ink.green).opacity(0.2)).interpolationMethod(.stepEnd)
                            LineMark(x: .value("Day", p.day.date()), y: .value("Dollars", p.balance)).foregroundStyle(Ink.main).lineStyle(.init(lineWidth: 3)).interpolationMethod(.stepEnd)
                        }
                        RuleMark(y: .value("Even", 0)).foregroundStyle(Ink.green).lineStyle(.init(lineWidth: 2)).annotation(position: .top, alignment: .leading) { Text("Paid off").font(.semi(13, .caption)).foregroundStyle(Ink.greenText) }
                    }
                    .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { v in AxisValueLabel { if let d = v.as(Double.self) { Text(usd(d)).font(.read(12, .caption)).foregroundStyle(Ink.sub) } } } }
                    .chartXAxis { AxisMarks(values: .stride(by: .month)) { AxisValueLabel(format: .dateTime.month(.abbreviated)) } }.chartYScale(domain: (min(0, line.map(\.balance).min() ?? 0) * 1.1)...(max(12, (line.map(\.balance).max() ?? 0) * 1.2))).frame(height: 210).accessibilityLabel("Money through the year")
                }
            }
            let e = m.garden.expenses.filter { $0.day.year == y }.sorted { $0.day > $1.day }
            if !e.isEmpty { Part("What you spent") { VStack(spacing: 14) { ForEach(e) { x in HStack(alignment: .firstTextBaseline) { VStack(alignment: .leading, spacing: 2) { Text(x.what).font(.med(17)).foregroundStyle(Ink.main); Text("\(x.group), \(Say.short(x.day))").font(.read(14, .footnote)).foregroundStyle(Ink.sub) }; Spacer(); Text(usd(x.dollars)).font(.semi(17)).foregroundStyle(Ink.main); Button { m.change { $0.expenses.removeAll { $0.id == x.id } } } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.sub).frame(width: 40, height: 44) }.accessibilityLabel("Remove \(x.what)") } } } } }
            Button("Set my store prices") { m.panel = .prices }.buttonStyle(SoftButton()).accessibilityIdentifier("prices")
        } foot: { Button("Add something I bought") { m.panel = .expense }.buttonStyle(MainButton()).accessibilityIdentifier("addExpense") }
    }
}
func usd(_ d: Double) -> String { let r = d.rounded(); return (r < 0 ? "-$" : "$") + (abs(d - r) < 0.005 || abs(d) >= 100 ? "\(Int(abs(r)))" : String(format: "%.2f", abs(d))) }

struct TripView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    var body: some View {
        if let t = m.garden.trips.first(where: { $0.id == id }) {
            let p = TripPlan.make(t, m.garden, m.weather, today: m.today)
            Page("Your trip") {
                Headline(p.alone ? "Your garden can manage \(Say.count(t.nights, "night")) alone" : "Someone should stop by \(p.visits.count == 1 ? "once" : "\(Say.words(p.visits.count)) times")", "\(Say.range(t.leave, t.back)), \(Say.count(t.nights, "night")).")
                Days(trip: t, visits: Set(p.visits.map(\.day)))
                Part("Before you go") { VStack(spacing: 10) { ForEach(p.before) { i in let k = "trip-\(t.id)-\(i.id)", on = m.garden.marks.contains { $0.job == k }; Choice(i.title, i.why, on: on) { m.change { g in if on { g.marks.removeAll { $0.job == k } } else { g.marks.append(GardenKit.Mark(job: k, day: m.today, what: .done)) } } } } } }
                if !p.visits.isEmpty { Part("For \(t.helper ?? "whoever helps")") { VStack(alignment: .leading, spacing: 20) { ForEach(p.visits) { v in VStack(alignment: .leading, spacing: 8) { Text(Say.full(v.day)).font(.semi(17)).foregroundStyle(Ink.main); ForEach(v.tasks, id: \.self) { s in Label { Text(s).font(.read(16)).foregroundStyle(Ink.main) } icon: { Image(systemName: s.hasPrefix("Pick") ? "basket.fill" : "drop.fill").font(.system(size: 14)).foregroundStyle(s.hasPrefix("Pick") ? Ink.orange : Ink.blue) } } } } } } }
                Button("Delete this trip") { m.pop(); m.change { $0.trips.removeAll { $0.id == id } } }.buttonStyle(TextButton())
            } foot: { if !p.visits.isEmpty { ShareLink(item: p.sheet(t, m.garden)) { Text("Send this to \(t.helper ?? "my helper")") }.buttonStyle(MainButton()).accessibilityIdentifier("share") } }
        } else { Gone() }
    }
    /// The days away, with the ones when someone's needed.
    struct Days: View {
        let trip: Trip, visits: Set<Day>
        var body: some View {
            let start = trip.leave - trip.leave.weekday, weeks = ((trip.back - start) / 7) + 1
            VStack(spacing: 6) {
                HStack { ForEach(["S", "M", "T", "W", "T", "F", "S"].indices, id: \.self) { i in Text(["S", "M", "T", "W", "T", "F", "S"][i]).font(.read(13, .caption)).foregroundStyle(Ink.sub).frame(maxWidth: .infinity) } }
                ForEach(0..<min(8, weeks), id: \.self) { w in HStack(spacing: 6) { ForEach(0..<7, id: \.self) { k in
                    let d = start + w * 7 + k, away = d >= trip.leave && d <= trip.back, v = visits.contains(d)
                    VStack(spacing: 3) { Text("\(d.parts.day)").font(away ? .semi(16) : .read(16)).foregroundStyle(v ? .white : away ? Ink.main : Ink.faint) }.frame(maxWidth: .infinity, minHeight: 44).background(v ? Color(hex: 0x0A6BDE) : away ? Ink.soft : .clear, in: .rect(cornerRadius: 12, style: .continuous))
                } } }
                Key(("Someone stops by", Ink.blue), ("You’re away", Ink.faint)).padding(.top, 6)
            }.dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityElement(children: .ignore).accessibilityLabel("Visits needed on \(Say.list(visits.sorted().map { Say.short($0) }))")
        }
    }
}

struct SoilView: View {
    @State private var w = 4.0
    @State private var l = 8.0
    @State private var d = 12.0
    var body: some View {
        let v = w * l * d / 12, bags = Int((v / 1.5).rounded(.up))
        Page("Soil") {
            Headline("\(Say.number(v.rounded(.up))) cubic feet", "That’s \(Say.count(bags, "bag")) of 1.5 cubic feet, or \(Say.number(v / 27)) cubic yards from a truck.")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 10), spacing: 6) { ForEach(0..<min(80, bags), id: \.self) { _ in RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0x6B4A30)).frame(height: 24) } }.accessibilityHidden(true).animation(.snappy, value: bags)
            VStack(spacing: 16) { Count("Wide", $w, 1...12, "feet"); Count("Long", $l, 1...40, "feet"); Count("Deep", $d, 4...36, "inches", step: 2) }
        }
    }
}
