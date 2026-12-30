import SwiftUI
import Charts
import GardenKit

/// One job: why, and how.
struct JobView: View {
    @Environment(AppModel.self) private var m
    let id: String
    @State private var kept: Job?
    var body: some View {
        if let j = m.job(id) ?? kept {
            let off = m.job(id) == nil, steps = lines(j)
            PhotoPage(m.picture(j), height: 340) {
                Headline(j.title, j.why)
                if j.kind == .water, let s = m.garden.space(j.spaceID), let k = Water.check(s, m.garden, m.weather, on: m.today), s.kind != .pots {
                    HStack(alignment: .bottom, spacing: 26) { RainGauge(had: k.had, coming: k.coming, need: k.need).frame(width: 54, height: 150).padding(.leading, 6); WaterDays(check: k, today: m.today).frame(height: 150) }
                    Key(("Fell or poured", Ink.blue), ("On the way", Ink.blue.opacity(0.4)), ("What it needs", Ink.main))
                }
                if j.kind == .cover, let w = m.weather { Part("How cold it could get") { NightLow(low: w.days.filter { $0.day >= m.today }.prefix(3).compactMap(\.low).min() ?? 32, plants: Jobs.atRisk(m.garden, low: 36, on: m.today)) } }
                if j.kind == .pick, let q = j.plantID.flatMap({ Library.shared[$0] }), let r = q.ready {
                    Part("Ready when you see") { VStack(alignment: .leading, spacing: 14) { ForEach(r.signs, id: \.self) { s in Label { Text(s).font(.med(18)).foregroundStyle(Ink.main) } icon: { Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Ink.orange) } } } }
                    if let h = r.how { Part("How to pick them") { Text(h).font(.read(18)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
                    if let k = r.keep { Part("How to keep them") { Text(k).font(.read(18)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
                } else if !steps.isEmpty { Part("How to do it") { Numbered(lines: steps) } }
                if let p = m.garden.planting(j.plantings.first), j.plantings.count == 1 { NavigationLink(value: Route.planting(p.id)) { Row(photo: m.garden.picture(p, on: m.today), "Your \(p.plant?.many ?? p.title)", m.standing(p).text) }.buttonStyle(Press()) }
            } foot: {
                if off { Text("Done").font(.semi(17)).foregroundStyle(Ink.greenText).frame(maxWidth: .infinity, minHeight: 48) } else {
                    Button(j.did) { kept = j; m.act(j); if !j.asks { m.pop() } }.buttonStyle(MainButton()).accessibilityIdentifier("doJob")
                }
            }
            .onAppear { kept = j }
        } else { Page("Done") { Headline("This one’s done", "Nothing more to do here.") } }
    }
    private func lines(_ j: Job) -> [String] {
        if !j.steps.isEmpty { return j.steps }
        switch j.kind {
        case .water: return m.garden.space(j.spaceID)?.indoors == true ? ["Push a finger into the soil.", "If it’s dry, water slowly until it runs out the bottom.", "Tip out what’s left in the saucer."] : m.garden.space(j.spaceID)?.kind == .pots ? ["Push a finger an inch into each pot.", "If it’s dry, water until it runs out the bottom."] : ["Go early, before the heat.", "Water the soil, not the leaves.", "Go slowly so it soaks in and doesn’t run off."]
        case .sowInside: return j.plantID.flatMap { Library.shared[$0] }?.how.map { "\($0.title). \($0.text)" } ?? []
        default: return []
        }
    }
    /// A thermometer with a line for each plant that can't take it.
    struct NightLow: View {
        let low: Double, plants: [Planting]
        var body: some View {
            VStack(spacing: 14) {
                GeometryReader { g in
                    let a = 20.0, b = 50.0; let x: (Double) -> CGFloat = { (t: Double) -> CGFloat in g.size.width * CGFloat((min(b, max(a, t)) - a) / (b - a)) }
                    ZStack(alignment: .leading) {
                        HStack(spacing: 0) { Ink.blue.frame(width: x(32)); Ink.line }.clipShape(.capsule).frame(height: 16)
                        Rectangle().fill(Ink.main).frame(width: 3, height: 34).offset(x: x(low) - 1.5)
                        Text("\(Int(low.rounded()))° tonight").font(.semi(15, .subheadline)).foregroundStyle(Ink.main).fixedSize().offset(x: min(g.size.width - 90, max(0, x(low) - 40)), y: -32)
                        Text("Freezing, 32°").font(.read(13, .caption)).foregroundStyle(Ink.blueText).fixedSize().offset(x: max(0, x(32) - 40), y: 28)
                    }.frame(height: g.size.height)
                }.frame(height: 92)
                if !plants.isEmpty { VStack(spacing: 8) { ForEach(plants) { p in Row(photo: .asset(p.plantID), p.title, "Can’t take frost", arrow: false) } } }
            }.dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }
}

struct WeekView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let ahead = Jobs.ahead(m.today, days: 7, m.garden, m.weather), now = m.jobs
        Page("This week") {
            if let w = m.weather { WeekTemps(days: w.days.filter { $0.day >= m.today && $0.day <= m.today + 6 }, today: m.today).frame(height: 210) } else { Headline("We can’t reach the weather", "These jobs don’t depend on it.") }
            if now.isEmpty && ahead.isEmpty { Headline("A quiet week", "Nothing needs you. Go sit in the garden.") }
            if !now.isEmpty { Part("Today") { VStack(spacing: 6) { ForEach(now) { JobRow(job: $0) } } } }
            ForEach(ahead, id: \.day) { d, j in Part(d == m.today + 1 ? "Tomorrow" : Say.weekday(d)) { VStack(spacing: 6) { ForEach(j) { JobRow(job: $0, canTick: false) } } } }
            if let a = m.weather?.alerts, !a.isEmpty { Part("Warnings from the Weather Service") { ForEach(a, id: \.self) { x in Text(x.headline).font(.read(16)).foregroundStyle(Ink.main) } } }
        }
    }
}

struct FrostView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let c = m.climate, let p = m.garden.place {
            let y = m.today.year, d = m.today
            Page("Frost") {
                if let a = c.lastFrost(y), let b = c.firstFrost(y) {
                    let next = d < a ? a : b
                    Headline(d < a ? "Frost usually ends around \(Say.short(a))" : d < b ? "First frost is usually around \(Say.short(b))" : "Frost season in \(p.city)", d < b ? "That’s \(Say.span(next - d)) from today." : nil)
                    SeasonBand(climate: c, lat: p.lat, today: d)
                    Key(("No frost", Ink.green), ("Can freeze", Ink.blue), ("This week", Ink.main))
                    if let o = odds(c, spring: d < a, y) {
                        Part(o.title, note: "The chance of a night at 32° or colder still to come." .replacingOccurrences(of: "still to come", with: d < a ? "after each date" : "by each date")) {
                            Chart {
                                ForEach(o.points, id: \.0) { x, v in
                                    AreaMark(x: .value("Day", x.date()), y: .value("Chance", v)).foregroundStyle(Ink.blue.opacity(0.18)).interpolationMethod(.monotone)
                                    LineMark(x: .value("Day", x.date()), y: .value("Chance", v)).foregroundStyle(Ink.blue).lineStyle(.init(lineWidth: 4, lineCap: .round)).interpolationMethod(.monotone)
                                }
                                ForEach(o.marks, id: \.0) { x, v in PointMark(x: .value("Day", x.date()), y: .value("Chance", v)).symbolSize(110).foregroundStyle(Ink.blue).annotation(position: v > 0.4 ? .topTrailing : .topTrailing, spacing: 2) { Text(Say.short(x)).font(.semi(13, .caption)).foregroundStyle(Ink.main) } }
                            }
                            .chartYScale(domain: 0...1.12).chartYAxis { AxisMarks(position: .leading, values: [0.1, 0.5, 0.9]) { v in AxisGridLine().foregroundStyle(Ink.line); AxisValueLabel { if let n = v.as(Double.self) { Text("\(Int((n * 10).rounded())) in 10").font(.read(12, .caption)).foregroundStyle(Ink.sub) } } } }
                            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.abbreviated).day()) } }.frame(height: 210).accessibilityLabel("Chance of frost by date")
                        }
                    }
                } else { Headline("It rarely freezes in \(p.city)", "There’s no usual frost date to plan around. We use your area’s own planting calendar instead.") }
                if let w = m.weather, let x = w.days.first(where: { $0.day >= d && ($0.low ?? 99) <= 36 }) { Part("Watch \(Say.near(x.day, from: d))", note: "The low is about \(Int(x.low!.rounded()))°.") { EmptyView() } }
                Text("From NOAA’s 30 year averages at \(c.station.name.capitalized), about \(Int(c.miles.rounded())) miles away. Low spots and open country can freeze earlier than town.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
            }
        } else { Gone() }
    }
    private func odds(_ c: Climate, spring: Bool, _ y: Int) -> (title: String, points: [(Day, Double)], marks: [(Day, Double)])? {
        let f = spring ? c.station.lastFrost : c.station.firstFrost
        guard let e = f?.early?.on(y), let u = f?.usual?.on(y), let l = f?.late?.on(y) else { return nil }
        let pts = stride(from: e - 21, through: l + 21, by: 3).compactMap { d in c.frostOdds(d).map { (d, $0) } }
        return (spring ? "Nine years in ten it’s over by \(Say.short(l))" : "One year in ten it comes before \(Say.short(e))", pts, spring ? [(e, 0.9), (u, 0.5), (l, 0.1)] : [(e, 0.1), (u, 0.5), (l, 0.9)])
    }
}

/// What to do when nothing grows outside.
struct WinterView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let c = m.climate {
            // From the day it is, or from the coming winter if it's still summer.
            let d = m.today, winter = d.month >= 11 || d.month <= 3, y = d.month > 6 ? d.year + 1 : d.year
            let seeds = Library.shared.plants.filter { !$0.indoor }.compactMap { p -> (Plant, PlantingWindow)? in p.windows(c, year: y).first { $0.way != .plant && $0.season != .fall && $0.from > d }.map { (p, $0) } }.sorted { $0.1.from < $1.1.from }
            PhotoPage(.asset("winter"), height: 320) {
                if let f = seeds.first { Headline(winter ? "\(Say.span(f.1.from - d)) until the first seeds" : "Winter jobs, for later", winter ? "\(Say.capital(f.0.many)) can start around \(Say.short(f.1.from))." : "Here’s what the quiet months are good for.") } else { Headline("Your garden never really stops", "Mild winters are for greens and roots. See what you can plant now.") }
                if !seeds.isEmpty {
                    Part("The first seeds of \(String(y))") {
                        VStack(alignment: .leading, spacing: 0) { ForEach(Array(seeds.prefix(6)), id: \.0.id) { p, w in NavigationLink(value: Route.plant(p.id)) { HStack(spacing: 14) { VStack(spacing: 0) { Text(Say.monthShort(w.from.month)).font(.med(13, .caption)).foregroundStyle(Ink.sub); Text("\(w.from.parts.day)").font(.head(24, .title2)).foregroundStyle(Ink.main) }.frame(width: 46); PhotoView(.asset(p.id)).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 14, style: .continuous)); VStack(alignment: .leading, spacing: 2) { Text(p.name).font(.semi(17)).foregroundStyle(Ink.main); Text(w.way.verb(p)).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }; Spacer() }.padding(.vertical, 8).contentShape(.rect) }.buttonStyle(Press()) } }
                    }
                }
                let old = m.garden.seeds.filter { if case .old = $0.age(in: y) { true } else { false } }
                Part("Look through your seeds", to: .seeds) { Text(m.garden.seeds.isEmpty ? "Add the packets you own, and we’ll tell you which are still good." : old.isEmpty ? "All \(m.garden.seeds.count) of your packets should still be good for \(String(y))." : "\(Say.count(old.count, "packet is", "packets are")) getting old: \(Say.list(old.map { $0.name.lowercased() })).").font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) }
                Part("Grow something on the windowsill") { ScrollView(.horizontal) { HStack(spacing: 12) { ForEach(["mint", "chives", "parsley", "basil", "thyme"], id: \.self) { i in if let p = Library.shared[i] { NavigationLink(value: Route.plant(i)) { VStack(alignment: .leading, spacing: 8) { PhotoView(.asset(i)).frame(width: 124, height: 140).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(p.name).font(.semi(16)).foregroundStyle(Ink.main) } }.buttonStyle(Press()) } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20) }
                if m.garden.plantings.contains(where: { $0.started != nil }) { NavigationLink(value: Route.year(d.month < 4 ? d.year - 1 : d.year)) { Row(symbol: "book.pages", "Look back at your year", "What did well, and what you’d change") }.buttonStyle(Press()) }
            } foot: { Button("Plan next year") { m.panel = .plan }.buttonStyle(MainButton()) }
        } else { Gone() }
    }
}
