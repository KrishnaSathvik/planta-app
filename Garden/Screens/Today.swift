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
            WeekPart()
            YearPart()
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
        if let c = m.climate, c.usualHigh(m.today) < 45 { return .asset("winter") }
        return m.garden.growing.first.map { m.garden.picture($0, on: m.today) } ?? .asset("welcome")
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
    var body: some View {
        let next = Jobs.ahead(m.today, days: 14, m.garden, m.weather).first
        VStack(alignment: .leading, spacing: 8) {
            Text(Say.full(m.today)).font(.med(15, .subheadline)).foregroundStyle(Ink.sub)
            Headline("Nothing to do today", next.map { "Next up \(Say.near($0.day, from: m.today)): \($0.jobs[0].title.small)." } ?? "Enjoy the garden. We’ll tell you when something needs you.")
        }
    }
}

private struct FirstPlants: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Headline("Your garden is ready for its first plants", "Pick what you’d like to eat and we’ll work out where it goes and when.")
            Button("Plan my garden") { m.panel = .plan }.buttonStyle(MainButton())
            Button("See what I can plant now") { m.tab = .plant }.buttonStyle(SoftButton())
        }
    }
}

private struct Also: View {
    @Environment(AppModel.self) private var m
    let jobs: [Job]
    @State private var all = false
    var body: some View {
        Part("Then \(jobs.count == 1 ? "one more thing" : "\(Say.words(jobs.count)) small things")") {
            VStack(spacing: 6) {
                ForEach(all ? jobs : Array(jobs.prefix(4))) { JobRow(job: $0) }
                if jobs.count > 4, !all { Button("Show \(jobs.count - 4) more") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()).frame(maxWidth: .infinity, alignment: .leading) }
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
                    Image(systemName: job.asks ? "chevron.right.circle.fill" : "circle").font(.system(size: 28, weight: .light)).foregroundStyle(job.asks ? Ink.main : Ink.sub).frame(width: 44, height: 56)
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
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .bottom, spacing: 26) {
                        RainGauge(had: check.had, coming: check.coming, need: check.need).frame(width: 54, height: 150).padding(.leading, 6)
                        WaterDays(check: check, today: m.today).frame(height: 150)
                    }
                    Key(("Fell or poured", Ink.blue), ("On the way", Ink.blue.opacity(0.4)), ("What it needs", Ink.main))
                    HStack(spacing: 20) {
                        Button("I watered") { m.panel = .water(check.spaceID) }.buttonStyle(TextButton()).accessibilityIdentifier("logWater")
                        Spacer()
                    }.padding(.vertical, -8)
                }
            }
        }
    }
}

private struct YourPlants: View {
    @Environment(AppModel.self) private var m
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 156
    var body: some View {
        let ps = m.garden.growing.filter { !(m.garden.space($0.spaceID)?.indoors ?? false) }.sorted { rank($0) < rank($1) }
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
    private func rank(_ p: Planting) -> Int { let s = m.standing(p); return s.text.hasPrefix("Keep") ? 0 : s.text.hasPrefix("Ready") ? 1 : m.climate.flatMap { p.growth(on: m.today, $0).harvest }.map { 2 + abs($0.from - m.today) } ?? 999 }
}

private struct WeekPart: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let w = m.weather {
            let d = w.days.filter { $0.day >= m.today && $0.day <= m.today + 6 }
            if d.count > 2 {
                Part(headline(d), note: m.sky == .old ? "From \(w.updated.formatted(.relative(presentation: .named))). We’ll update it when you’re online." : nil, to: .week) { WeekTemps(days: d, today: m.today).frame(height: 200) }
            }
        } else if m.sky == .loading { Part("Getting your weather") { ProgressView().frame(maxWidth: .infinity, minHeight: 80) } }
        else if !m.garden.places.isEmpty {
            Part("We can’t reach the weather", note: "Everything else works. Watering advice comes back when you’re online.") { Button("Try again") { Task { await m.loadWeather(force: true) } }.buttonStyle(TextButton()) }
        }
    }
    private func headline(_ d: [WeatherDay]) -> String {
        if let f = d.first(where: { ($0.low ?? 99) <= 36 }) { return "Frost is possible \(f.day == m.today ? "tonight" : "\(Say.near(f.day, from: m.today)) night")" }
        let hot = d.compactMap { x in x.high.map { ($0, x.day) } }.max { $0.0 < $1.0 }
        let wet = d.first { $0.chance >= 0.5 && $0.rain >= 0.1 }
        if let wet, let hot { return "Rain \(Say.near(wet.day, from: m.today)), then up to \(Int(hot.0.rounded()))° \(hot.1 == m.today ? "today" : Say.near(hot.1, from: m.today) == "tomorrow" ? "tomorrow" : "on \(Say.near(hot.1, from: m.today))")" }
        return "Dry all week, up to \(Int((hot?.0 ?? 0).rounded()))°"
    }
}

private struct YearPart: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let c = m.climate, let p = m.garden.place, c.lastFrost(m.today.year) != nil {
            let y = m.today.year, a = c.lastFrost(y)!, b = c.firstFrost(y) ?? Day(y, 12, 31), d = m.today
            let title = d < a ? "\(Say.span(a - d)) until frost usually ends" : d < b ? "\(Say.span(b - d)) until the first frost" : "The garden is resting until spring"
            Part(title, note: d < a ? "Around \(Say.short(a)) in \(p.city)." : d < b ? "Around \(Say.short(b)) in \(p.city)." : nil, to: .frost) {
                SeasonBand(climate: c, lat: p.lat, today: d)
                Key(("No frost", Ink.green), ("Can freeze", Ink.blue), ("This week", Ink.main))
            }
        }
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
