import SwiftUI
import GardenKit

/// What does my garden need now?
struct TodayView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let jobs = m.jobs
        PhotoPage(photo(jobs), height: 400) {
            if m.garden.plantings.filter({ $0.ended == nil }).isEmpty { FirstPlants() } else {
                if let j = jobs.first { TopJob(job: j) } else { AllDone() }
                if jobs.count > 1 { Also(jobs: Array(jobs.dropFirst())) }
                ForEach(checks, id: \.spaceID) { WaterCard(check: $0) }
                YourPlants()
                Nudge()
            }
            if m.inside { GrowOutside() } else { Ahead() }
        }
        .navigationTitle("Today")
        .toolbar {
            ToolbarItem(placement: .principal) { Text("") }
            ToolbarItem(placement: .topBarTrailing) { Button("Settings", systemImage: "gearshape.fill") { m.go(.settings) }.accessibilityIdentifier("settings") }
        }
        .refreshable { await m.loadWeather(force: true) }
    }
    private func photo(_ j: [Job]) -> Picture {
        if let f = j.first { return m.picture(f) }
        if !m.inside, let c = m.climate, c.usualHigh(m.today) < 45 { return .asset("winter") }
        return m.garden.growing.first.map { m.garden.picture($0, on: m.today) } ?? .asset(m.inside ? "monstera" : "welcome")
    }
    private var checks: [WaterCheck] { m.garden.here.filter { !$0.indoors && $0.kind != .pots }.compactMap { Water.check($0, m.garden, m.weather, on: m.today) } }
}

private struct TopJob: View {
    @Environment(AppModel.self) private var m
    let job: Job
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text(Say.full(m.today)).font(.med(15, .subheadline)).foregroundStyle(Ink.sub)
                Headline(job.title, job.why)
            }
            VStack(spacing: 10) {
                Button(job.did) { m.act(job) }.buttonStyle(MainButton()).accessibilityIdentifier("topJob")
                HStack(spacing: 10) {
                    NavigationLink(value: Route.job(job.id)) { Text("Show me how") }.buttonStyle(SoftButton())
                    Menu {
                        Button("Tomorrow") { m.put(off: job, days: 1) }
                        Button("In 3 days") { m.put(off: job, days: 3) }
                        Button("Not this time") { m.skip(job) }
                    } label: { Text("Later").font(.semi(17)).foregroundStyle(Ink.main).frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)) }
                    .accessibilityIdentifier("later")
                }
            }
        }
    }
}

private struct AllDone: View {
    @Environment(AppModel.self) private var m
    /// In winter the next job can be months away, and it's still nice to know what it is.
    private var later: String? {
        guard let p = m.garden.current.filter({ $0.waiting && $0.planned > m.today }).min(by: { $0.planned < $1.planned }), let q = p.plant else { return nil }
        return "Your next job is \(Say.short(p.planned)): \(p.way.verb(q).lowercased()), \(q.many)."
    }
    var body: some View {
        let next = Jobs.ahead(m.today, days: 14, m.garden, m.weather).first
        VStack(alignment: .leading, spacing: 8) {
            Text(Say.full(m.today)).font(.med(15, .subheadline)).foregroundStyle(Ink.sub)
            Headline("Nothing to do today", next.map { "Next up \(Say.near($0.day, from: m.today)): \($0.jobs[0].title.small)." } ?? later ?? "Enjoy your plants. We’ll tell you when something needs you.")
        }
    }
}

private struct FirstPlants: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if m.inside {
                Headline("Ready for your first plant", "Pick one or two. We’ll tell you when to check the soil and how to keep them happy.")
                Button("Choose my plants") { m.panel = .plan }.buttonStyle(MainButton())
                Button("I have one already") { m.panel = .add(nil, nil) }.buttonStyle(SoftButton())
            } else if m.climate?.hasDates == false {
                Headline("Tell us when you plant something", "We have no planting dates for \(m.garden.place?.city ?? "your area"), but we’ll take care of the rest from the day it goes in: watering, care and problems.")
                Button("I planted something") { m.panel = .add(m.garden.settings.saved.sorted().first, nil) }.buttonStyle(MainButton()).accessibilityIdentifier("plantedSomething")
                Button("Look through the plants") { m.tab = .explore }.buttonStyle(SoftButton())
            } else {
                Headline("Your garden is ready for its first plants", "Pick what you’d love to grow and we’ll work out where it goes and when.")
                Button("Plan my garden") { m.panel = .plan }.buttonStyle(MainButton())
                Button("See what I can plant now") { m.tab = .explore }.buttonStyle(SoftButton())
            }
        }
    }
}

private struct Also: View {
    @Environment(AppModel.self) private var m
    let jobs: [Job]
    @State private var all = false
    var body: some View {
        Part("Then \(jobs.count == 1 ? "one more thing" : "\(Say.words(jobs.count)) small things")") {
            VStack(spacing: 14) {
                ForEach(all ? jobs : Array(jobs.prefix(3))) { JobRow(job: $0) }
                if jobs.count > 3, !all { Button("Show \(jobs.count - 3) more") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()).frame(maxWidth: .infinity, alignment: .leading) }
            }
        }
    }
}

struct JobRow: View {
    @Environment(AppModel.self) private var m
    let job: Job
    var canTick = true
    var body: some View {
        HStack(spacing: 6) {
            NavigationLink(value: Route.job(job.id)) { Row(photo: m.picture(job), job.title, job.why, arrow: false) }.buttonStyle(Press())
            if canTick {
                Button { withAnimation(.snappy) { m.act(job) } } label: {
                    Group {
                        if job.asks, job.kind != .pick { Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.faint) }
                        else { Image(systemName: "circle").font(.system(size: 28, weight: .light)).foregroundStyle(Ink.sub) }
                    }.frame(width: 44, height: 56)
                }.buttonStyle(Press()).accessibilityLabel("\(job.did), \(job.title)").accessibilityIdentifier("tick-\(job.kind.rawValue)")
            }
        }
    }
}

struct WaterCard: View {
    @Environment(AppModel.self) private var m
    let check: WaterCheck
    var body: some View {
        let l = m.waterLine(check)
        Part(l.title, note: l.note) {
            if check.call == .unknown { EmptyView() } else {
                VStack(alignment: .leading, spacing: 10) {
                    WaterGauge(had: check.had, coming: check.coming, need: check.need)
                    Button("I watered") { m.panel = .water(check.spaceID) }.buttonStyle(TextButton()).accessibilityIdentifier("logWater")
                }
            }
        }
    }
}

private struct YourPlants: View {
    @Environment(AppModel.self) private var m
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 156
    var body: some View {
        let ps = m.garden.growing.sorted { rank($0) < rank($1) }
        if !ps.isEmpty {
            Part("How your plants are doing") {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(ps) { p in
                            NavigationLink(value: Route.planting(p.id)) {
                                VStack(alignment: .leading, spacing: 10) {
                                    PhotoView(m.garden.picture(p, on: m.today)).frame(width: width, height: width * 1.28).clipShape(.rect(cornerRadius: 22, style: .continuous))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(p.title).font(.semi(17)).foregroundStyle(Ink.main)
                                        Text(m.standing(p).text).font(.med(15, .subheadline)).foregroundStyle(m.standing(p).color)
                                    }.multilineTextAlignment(.leading).frame(width: width, alignment: .leading)
                                }
                            }.buttonStyle(Press())
                        }
                    }.padding(.horizontal, 20)
                }.scrollIndicators(.hidden).padding(.horizontal, -20)
            }
        }
    }
    private func rank(_ p: Planting) -> Int { let s = m.standing(p); return s.text.hasPrefix("Keep") ? 0 : s.text.hasPrefix("Ready") ? 1 : s.text.hasSuffix("soil today") ? 2 : p.growth(on: m.today, m.climate(for: p)).harvest.map { 3 + abs($0.from - m.today) } ?? 999 }
}

/// For someone with only indoor plants: a way outside when they want one, and nothing about frost until then.
private struct GrowOutside: View {
    @Environment(AppModel.self) private var m
    var body: some View { Button { m.panel = .addSpace } label: { Row(symbol: "sun.max.fill", tint: Ink.orange, "Want to grow outside too?", "Add pots or a bed, and we’ll look up your planting dates") }.buttonStyle(Press()).accessibilityIdentifier("growOutside") }
}

/// What's coming, a line each. The charts are one tap away.
private struct Ahead: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        VStack(spacing: 14) {
            if let w = m.weather {
                let d = w.days.filter { $0.day >= m.today && $0.day <= m.today + 6 }
                if d.count > 2 {
                    let wet = (d.first?.chance ?? 0) >= 0.5
                    NavigationLink(value: Route.week) { Row(symbol: cold(d) ? "thermometer.snowflake" : wet ? "cloud.rain.fill" : "sun.max.fill", tint: wet || cold(d) ? Ink.blue : Ink.orange, headline(d), m.sky == .old ? "From \(w.updated.formatted(.relative(presentation: .named))). We’ll update it when you’re online." : "See your week") }.buttonStyle(Press()).accessibilityIdentifier("week")
                }
            }
            if let c = m.climate, let p = m.garden.place, let a = c.lastFrost(m.today.year) {
                let y = m.today.year, b = c.firstFrost(y) ?? Day(y, 12, 31), d = m.today
                NavigationLink(value: Route.frost) {
                    Row(symbol: "snowflake", tint: Ink.blue, d < a ? "\(Say.span(a - d)) until frost usually ends" : d < b ? "\(Say.span(b - d)) until the first frost" : "The garden is resting until spring", d < a ? "Around \(Say.short(a)) in \(p.city)" : d < b ? "Around \(Say.short(b)) in \(p.city)" : "Frost usually ends around \(Say.short(c.lastFrost(y + 1) ?? a))")
                }.buttonStyle(Press()).accessibilityIdentifier("frost")
            }
        }
        if m.weather == nil {
            if m.sky == .loading { Part("Getting your weather") { ProgressView().frame(maxWidth: .infinity, minHeight: 80) } }
            else if m.climate != nil {
                Part("We can’t reach the weather", note: "Everything else works. Watering advice comes back when you’re online.") { Button("Try again") { Task { await m.loadWeather(force: true) } }.buttonStyle(TextButton()) }
            }
        }
    }
    private func cold(_ d: [WeatherDay]) -> Bool { d.contains { ($0.low ?? 99) <= 36 } }
    private func headline(_ d: [WeatherDay]) -> String {
        // In the middle of winter a frost isn’t news.
        if let c = m.climate, c.usualHigh(m.today) < 48, let l = d.compactMap(\.low).min(), let h = d.compactMap(\.high).max() { return "Between \(Int(l.rounded()))° and \(Int(h.rounded()))° this week" }
        if let f = d.first(where: { ($0.low ?? 99) <= 36 }) { return "Frost is possible \(f.day == m.today ? "tonight" : "\(Say.near(f.day, from: m.today)) night")" }
        let hot = d.compactMap { x in x.high.map { ($0, x.day) } }.max { $0.0 < $1.0 }
        let wet = d.first { $0.chance >= 0.5 && $0.rain >= 0.1 }
        if let wet, let hot { return "Rain \(Say.near(wet.day, from: m.today)), then up to \(Int(hot.0.rounded()))° \(hot.1 == m.today ? "today" : Say.near(hot.1, from: m.today) == "tomorrow" ? "tomorrow" : "on \(Say.near(hot.1, from: m.today))")" }
        return "Dry all week, up to \(Int((hot?.0 ?? 0).rounded()))°"
    }
}

/// Asked once, after there's something worth being reminded about.
private struct Nudge: View {
    @Environment(AppModel.self) private var m
    @AppStorage("askedReminders") private var asked = false
    var body: some View {
        if !asked, !m.garden.settings.remind, !m.garden.example, !m.garden.plantings.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("Want a nudge when something’s due?").font(.mid(21, .title3)).foregroundStyle(Ink.main)
                Text("One reminder a day at most, plus a warning before frost.").font(.read(16)).foregroundStyle(Ink.sub)
                Button("Turn on reminders") { asked = true; m.change { $0.settings.remind = true }; Task { _ = await Reminders.ask(); m.after() } }.buttonStyle(MainButton()).accessibilityIdentifier("remindOn")
                Button("No thanks") { withAnimation { asked = true } }.buttonStyle(TextButton()).frame(maxWidth: .infinity).accessibilityIdentifier("remindNo")
            }.fixedSize(horizontal: false, vertical: true).padding(18).background(Ink.soft, in: .rect(cornerRadius: 24, style: .continuous))
        }
    }
}
