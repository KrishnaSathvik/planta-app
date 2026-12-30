import WidgetKit
import SwiftUI

struct Moment: TimelineEntry { let date: Date, glance: Glance? }
struct Source: TimelineProvider {
    func placeholder(in c: Context) -> Moment { Moment(date: .now, glance: .sample) }
    func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, glance: Glance.load() ?? (c.isPreview ? .sample : nil))) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Moment>) -> Void) { completion(Timeline(entries: [Moment(date: .now, glance: Glance.load())], policy: .after(.now.addingTimeInterval(7200)))) }
}
extension Glance.Item {
    var symbol: String { switch kind { case "water": "drop.fill"; case "pick": "basket.fill"; case "cover": "thermometer.snowflake"; case "heat": "sun.max.fill"; case "care": "scissors"; case "look", "sprouts": "eye"; case "trip": "suitcase.fill"; default: "leaf.fill" } }
    var color: Color { switch kind { case "water", "cover": Ink.blue; case "pick", "heat", "look", "missed": Ink.orange; default: Ink.green } }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Source()) { TodayFace(glance: $0.glance) }
            .configurationDisplayName("Today in the garden").description("The next thing to do, and why.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
struct TodayFace: View {
    @Environment(\.widgetFamily) private var family
    let glance: Glance?
    var body: some View {
        Group {
            switch family {
            case .accessoryInline: Text(glance?.items.first?.title ?? glance?.quiet ?? "Open your garden")
            case .accessoryRectangular: VStack(alignment: .leading, spacing: 1) { if let f = glance?.items.first { Label(f.title, systemImage: f.symbol).font(.headline).lineLimit(2); Text(f.why).font(.caption).lineLimit(1) } else { Text(glance == nil ? "Open the app to start" : "Nothing to do today").font(.headline); Text(glance?.quiet ?? "").font(.caption).lineLimit(2) } }.frame(maxWidth: .infinity, alignment: .leading)
            case .systemMedium: medium
            default: small
            }
        }.containerBackground(Ink.page, for: .widget)
    }
    private var small: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let f = glance?.items.first {
                Image(systemName: f.symbol).font(.system(size: 26, weight: .semibold)).foregroundStyle(f.color)
                Spacer(minLength: 0)
                Text(f.title).font(.system(size: 17, weight: .bold)).foregroundStyle(Ink.main).lineLimit(4).minimumScaleFactor(0.8)
                if glance!.items.count > 1 { Text("and \(glance!.items.count - 1) more").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.sub) }
            } else {
                Image(systemName: "leaf.fill").font(.system(size: 26)).foregroundStyle(Ink.green); Spacer(minLength: 0)
                Text(glance == nil ? "Open the app to set up your garden" : "Nothing to do today").font(.system(size: 17, weight: .bold)).foregroundStyle(Ink.main)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    private var medium: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let g = glance, !g.items.isEmpty {
                ForEach(g.items.prefix(3)) { i in HStack(spacing: 12) { Image(systemName: i.symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(i.color).frame(width: 24); Text(i.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.8) } }
                Spacer(minLength: 0)
                if let w = g.weeks { Text(w).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.sub) }
            } else { small }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "water", provider: Source()) { WaterFace(glance: $0.glance) }
            .configurationDisplayName("Should I water?").description("Rain and watering this week against what the garden needs.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}
struct WaterFace: View {
    @Environment(\.widgetFamily) private var family
    let glance: Glance?
    var body: some View {
        // The first seven numbers are the week behind us, today included.
        let had = glance.map { $0.rain.prefix(7).reduce(0, +) } ?? 0, need = max(0.1, glance?.need ?? 1), part = min(1, had / need)
        Group {
            if family == .accessoryCircular { Gauge(value: part) { Image(systemName: "drop.fill") } currentValueLabel: { Image(systemName: "drop.fill") }.gaugeStyle(.accessoryCircularCapacity) }
            else {
                HStack(alignment: .bottom, spacing: 12) {
                    GeometryReader { g in ZStack(alignment: .bottom) { Ink.soft; Ink.blue.frame(height: g.size.height * min(1, had / (need * 1.35))) }.clipShape(.rect(topLeadingRadius: 4, bottomLeadingRadius: 13, bottomTrailingRadius: 13, topTrailingRadius: 4)).overlay(alignment: .top) { Capsule().fill(Ink.main).frame(width: 34, height: 3).offset(y: g.size.height * (1 - 1 / 1.35)) } }.frame(width: 28)
                    Text(glance?.water ?? "Open the app to set up your garden").font(.system(size: 16, weight: .bold)).foregroundStyle(Ink.main).minimumScaleFactor(0.75).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
        }.containerBackground(Ink.page, for: .widget)
    }
}

struct SeasonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "season", provider: Source()) { SeasonFace(glance: $0.glance) }
            .configurationDisplayName("The growing year").description("Where you are between the last frost and the first.")
            .supportedFamilies([.systemMedium])
    }
}
struct SeasonFace: View {
    let glance: Glance?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(glance?.weeks ?? "Your growing year").font(.system(size: 19, weight: .bold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 2) { ForEach(0..<52, id: \.self) { i in
                let x = (Double(i) + 0.5) / 52, free = x > (glance?.frostStart ?? 0) && x < (glance?.frostEnd ?? 1), here = Int((glance?.today ?? 0) * 52) == i, h = 0.55 + 0.45 * sin((x - 0.22) * 2 * .pi) // taller in summer
                Capsule().fill(here ? Ink.main : (free ? Ink.green : Ink.blue).opacity(x < (glance?.today ?? 0) ? 0.35 : 1)).frame(height: max(8, 52 * h) + (here ? 8 : 0))
            } }.frame(height: 62, alignment: .bottom)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).containerBackground(Ink.page, for: .widget)
    }
}
@main struct GardenWidgetBundle: WidgetBundle { var body: some Widget { TodayWidget(); WaterWidget(); SeasonWidget() } }
