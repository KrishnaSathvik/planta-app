import SwiftUI
import Charts
import GardenKit

// Every chart answers one question, and each question gets the shape that suits it.
// Green is growing, blue is water and cold, orange is heat and ripe food.

/// How much water has fallen this week, like the gauge on a fence post.
struct RainGauge: View {
    let had: Double, coming: Double, need: Double
    var body: some View {
        let top = max(need * 1.35, had + coming, 0.5)
        GeometryReader { g in
            let h = g.size.height, w = g.size.width
            let full = h * had / top, more = h * coming / top, line = h * (1 - need / top)
            ZStack(alignment: .bottom) {
                Ink.soft
                VStack(spacing: 0) { Ink.blueSoft.frame(height: more); Ink.blue.frame(height: full) }
                // Ticks every quarter inch.
                ForEach(1..<max(2, Int(top / 0.25) + 1), id: \.self) { i in
                    let y = h * (1 - Double(i) * 0.25 / top)
                    Rectangle().fill(Ink.main.opacity(0.28)).frame(width: i % 4 == 0 ? w * 0.45 : w * 0.25, height: 1.5)
                        .position(x: i % 4 == 0 ? w * 0.225 : w * 0.125, y: y)
                }
            }
            .clipShape(.rect(topLeadingRadius: 6, bottomLeadingRadius: w * 0.4, bottomTrailingRadius: w * 0.4, topTrailingRadius: 6, style: .continuous))
            .overlay(alignment: .topLeading) {
                Capsule().fill(Ink.main).frame(width: w + 12, height: 3).offset(x: -6, y: line - 1.5)
            }
        }
        .accessibilityElement().accessibilityLabel("Water this week")
        .accessibilityValue("\(Say.number(had)) of \(Say.number(need)) inches, \(Say.number(coming)) more coming")
    }
}

/// Rain and watering, day by day, with what's on the way in a lighter blue.
struct WaterDays: View {
    let check: WaterCheck, today: Day
    var body: some View {
        Chart(check.days.filter { $0.day >= today - 6 && $0.day <= today + 3 }) { d in
            let x = String(d.day.number)
            if d.rain + d.watered < 0.02 {
                BarMark(x: .value("Day", x), y: .value("Inches", 0.02), width: .ratio(0.62)).foregroundStyle(Ink.faint)
            }
            BarMark(x: .value("Day", x), y: .value("Watered", d.watered), width: .ratio(0.62)).foregroundStyle(Ink.main)
            BarMark(x: .value("Day", x), y: .value("Rain", d.rain), width: .ratio(0.62)).foregroundStyle(d.ahead ? Ink.blue.opacity(0.4) : Ink.blue)
        }
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...max(0.8, (check.days.map { $0.rain + $0.watered }.max() ?? 0) * 1.05))
        .chartXAxis {
            AxisMarks { v in
                AxisValueLabel {
                    if let s = v.as(String.self), let n = Int(s) {
                        let d = Day(number: n)
                        Text(d == today ? "Today" : String(Say.weekday(d).prefix(1)))
                            .font(d == today ? .semi(12, .caption) : .read(12, .caption))
                            .foregroundStyle(d == today ? Ink.main : Ink.sub).fixedSize()
                    }
                }
            }
        }
        .accessibilityLabel("Water by day")
    }
}

/// Highs and lows for the days ahead: orange is the warm end, blue the cool end.
struct WeekTemps: View {
    let days: [WeatherDay], today: Day
    var body: some View {
        let lows = days.compactMap(\.low), highs = days.compactMap(\.high), a = (lows.min() ?? 40) - 9, b = (highs.max() ?? 80) + 9
        Chart(days, id: \.day) { d in
            let x = String(d.day.number)
            if let hi = d.high, let lo = d.low {
                BarMark(x: .value("Day", x), yStart: .value("Low", lo), yEnd: .value("High", hi), width: 5).foregroundStyle(Ink.line).cornerRadius(3)
                PointMark(x: .value("Day", x), y: .value("High", hi)).symbolSize(120).foregroundStyle(Ink.orange)
                    .annotation(position: .top, spacing: 4) { Text("\(Int(hi.rounded()))°").font(.semi(14, .caption)).foregroundStyle(Ink.main) }
                PointMark(x: .value("Day", x), y: .value("Low", lo)).symbolSize(120).foregroundStyle(Ink.blue)
                    .annotation(position: .bottom, spacing: 4) { Text("\(Int(lo.rounded()))°").font(.read(13, .caption)).foregroundStyle(lo <= 36 ? Ink.blueText : Ink.sub) }
            }
        }
        .chartYScale(domain: a...b).chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { v in
                AxisValueLabel {
                    if let s = v.as(String.self), let n = Int(s) {
                        let d = days.first { $0.day.number == n }
                        VStack(spacing: 5) {
                            Text(n == today.number ? "Today" : String(Say.weekday(Day(number: n)).prefix(3))).font(n == today.number ? .semi(12, .caption) : .read(12, .caption)).foregroundStyle(n == today.number ? Ink.main : Ink.sub)
                            Image(systemName: (d?.chance ?? 0) >= 0.35 ? "drop.fill" : "sun.max.fill").font(.system(size: 13)).foregroundStyle((d?.chance ?? 0) >= 0.35 ? Ink.blue : Ink.faint)
                        }.fixedSize()
                    }
                }
            }
        }
        .accessibilityLabel("Highs and lows for the week")
    }
}

/// The growing year at a glance. One bar a week, as tall as the day is long. Green weeks are frost free, blue ones can freeze.
struct SeasonBand: View {
    let climate: Climate, lat: Double, today: Day
    var body: some View {
        let y = today.year, a = climate.lastFrost(y), b = climate.firstFrost(y), now = min(51, (today.dayOfYear - 1) / 7)
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<52, id: \.self) { i in
                    let d = Day(y, 1, 1) + i * 7 + 3, free = (a.map { d >= $0 } ?? true) && (b.map { d < $0 } ?? true)
                    let h = (Sun.daylight(d, lat: lat) - 6) / 10
                    Capsule().fill(i == now ? Ink.main : (free ? Ink.green : Ink.blue).opacity(i < now ? 0.32 : 1))
                        .frame(height: max(8, 74 * h) + (i == now ? 12 : 0))
                }
            }.frame(height: 88, alignment: .bottom)
            HStack {
                ForEach(["Jan", "Apr", "Jul", "Oct"], id: \.self) { m in Text(m).frame(maxWidth: .infinity, alignment: .leading) }
            }.font(.read(12, .caption)).foregroundStyle(Ink.sub)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement().accessibilityLabel("The growing year")
        .accessibilityValue([a.map { "Frost ends around \(Say.short($0))" }, b.map { "comes back around \(Say.short($0))" }].compactMap { $0 }.joined(separator: ", "))
    }
}

/// When to start, plant and pick one plant over a year.
struct PlantYear: View {
    struct Bar: Identifiable {
        let id = UUID()
        var row: String
        var from: Day
        var to: Day
        var color: Color
        var faint = false
    }
    let plant: Plant, climate: Climate, year: Int, today: Day
    private var bars: [Bar] {
        var out: [Bar] = []
        for w in plant.windows(climate, year: year) {
            let row = w.way == .seedIndoors ? "Seeds inside" : w.way == .seedOutdoors ? "Seeds outside" : "Plants outside"
            out.append(Bar(row: row, from: w.from, to: w.to, color: Ink.green))
            if let s = w.stretch { out.append(Bar(row: row, from: w.to, to: s, color: Ink.green, faint: true)) }
        }
        var picks: [Bar] = []
        for w in plant.windows(climate, year: year) where w.way != .seedIndoors {
            guard plant.kind != .flower, let h = plant.harvest(start: w.from, way: w.way, climate: climate) else { continue }
            let last = plant.harvest(start: w.stretch ?? w.to, way: w.way, climate: climate)
            picks.append(Bar(row: "Pick", from: h.from, to: max(last?.to ?? h.to, h.to), color: Ink.orange))
        }
        return out + picks
    }
    private func x(_ d: Day) -> Double { Double(d - Day(year, 1, 1)) }
    var body: some View {
        let all = bars, order = ["Seeds inside", "Seeds outside", "Plants outside", "Pick"].filter { n in all.contains { $0.row == n } }, end = 365.0
        VStack(alignment: .leading, spacing: 6) {
            ForEach(order, id: \.self) { row in
                HStack(spacing: 10) {
                    Text(row).font(.med(14, .footnote)).foregroundStyle(Ink.main).frame(width: 104, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Ink.soft)
                            ForEach(all.filter { $0.row == row }) { b in
                                let a = max(0, x(b.from)) / end, z = min(end, x(b.to)) / end
                                if z > a { Capsule().fill(b.color.opacity(b.faint ? 0.35 : 1)).frame(width: max(8, g.size.width * (z - a))).offset(x: g.size.width * a) }
                            }
                            if today.year == year { Rectangle().fill(Ink.main).frame(width: 2).padding(.vertical, -4).offset(x: g.size.width * x(today) / end) }
                        }
                    }.frame(height: 18)
                }.frame(minHeight: 28)
                .accessibilityElement(children: .ignore).accessibilityLabel(row)
                .accessibilityValue(all.filter { $0.row == row && !$0.faint }.map { Say.range($0.from, $0.to) }.joined(separator: ", "))
            }
            HStack(spacing: 10) {
                Color.clear.frame(width: 104, height: 1)
                GeometryReader { g in
                    ForEach([1, 4, 7, 10], id: \.self) { m in
                        Text(Say.monthShort(m)).font(.read(12, .caption)).foregroundStyle(Ink.sub).fixedSize().offset(x: g.size.width * x(Day(year, m, 1)) / end)
                    }
                    if today.year == year { Text("Today").font(.semi(12, .caption)).foregroundStyle(Ink.main).fixedSize().offset(x: max(0, min(g.size.width - 36, g.size.width * x(today) / end - 16)), y: 15) }
                }.frame(height: 32)
            }
        }.dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// Hours of sun as a slice of the day.
struct SunArc: View {
    let least: Double, best: Double
    var have: Double?
    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width / 2, g.size.height) - 8, c = CGPoint(x: g.size.width / 2, y: g.size.height - 6)
            let arc: (Double) -> Path = { (h: Double) -> Path in Path { p in let s = 90 * h / 14; p.addArc(center: c, radius: r, startAngle: .degrees(270 - s), endAngle: .degrees(270 + s), clockwise: false) } }
            arc(14).stroke(Ink.line, style: .init(lineWidth: 9, lineCap: .round))
            arc(best).stroke(Ink.orange.opacity(0.4), style: .init(lineWidth: 9, lineCap: .round))
            arc(least).stroke(Ink.orange, style: .init(lineWidth: 9, lineCap: .round))
            if let have { let a = (270 + 90 * min(14, have) / 14) * Double.pi / 180; Circle().fill(Ink.main).frame(width: 11, height: 11).position(x: c.x + r * cos(a), y: c.y + r * sin(a)) }
        }
        .accessibilityElement().accessibilityLabel("Sun").accessibilityValue("\(Say.number(best)) hours is best, \(Say.number(least)) at least")
    }
}

/// Where a plant is on its way from seed to food.
struct StageLine: View {
    let plant: Plant, growth: Growth
    private var steps: [Stage] { plant.fruits ? [.seed, .sprout, .growing, .flowering, .fruiting, .ready] : [.seed, .sprout, .growing, .ready] }
    private func symbol(_ s: Stage) -> String { switch s { case .seed: "circle.fill"; case .sprout: "leaf"; case .growing: "leaf.fill"; case .flowering: "camera.macro"; case .fruiting: "circle.circle"; default: "basket.fill" } }
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element) { i, s in
                let done = s < growth.stage, here = s == growth.stage
                VStack(spacing: 8) {
                    ZStack {
                        HStack(spacing: 0) {
                            Rectangle().fill(i == 0 ? .clear : done || here ? Ink.green : Ink.line).frame(height: 3)
                            Rectangle().fill(i == steps.count - 1 ? .clear : done ? Ink.green : Ink.line).frame(height: 3)
                        }
                        Image(systemName: symbol(s)).font(.system(size: here ? 17 : 12, weight: .semibold))
                            .foregroundStyle(here || done ? Ink.onGreen : Ink.sub)
                            .frame(width: here ? 40 : 28, height: here ? 40 : 28)
                            .background(here ? (s == .ready ? Ink.orange : Ink.greenFill) : done ? Ink.greenFill : Ink.raised, in: .circle)
                            .overlay { if !here && !done { Circle().stroke(Ink.line, lineWidth: 2) } }
                    }.frame(height: 42)
                    Text(s.name(plant)).font(here ? .semi(12, .caption) : .read(12, .caption)).foregroundStyle(here ? Ink.main : Ink.sub).multilineTextAlignment(.center).lineLimit(2)
                }.frame(maxWidth: .infinity)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.large)
        .accessibilityElement().accessibilityLabel("Stage").accessibilityValue(growth.stage.name(plant))
    }
}

struct Key: View {
    let items: [(String, Color)]
    init(_ i: (String, Color)...) { items = i }
    var body: some View {
        Flow(gap: 14) { ForEach(items, id: \.0) { t, c in HStack(spacing: 6) { Circle().fill(c).frame(width: 9, height: 9); Text(t).font(.read(13, .footnote)).foregroundStyle(Ink.sub) } } }
    }
}
