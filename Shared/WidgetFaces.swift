#if os(iOS)
import WidgetKit
import SwiftUI

/// What each widget draws. Kept apart from the widgets themselves so the app can picture them too.
extension Glance.Item {
    var symbol: String { switch kind { case "water": "drop.fill"; case "pick": "basket.fill"; case "cover": "thermometer.snowflake"; case "heat": "sun.max.fill"; case "care": "scissors"; case "look", "sprouts": "eye"; case "trip": "suitcase.fill"; default: "leaf.fill" } }
    var color: Color { switch kind { case "water", "cover": Ink.blue; case "pick", "heat", "look", "missed": Ink.orange; default: Ink.green } }
}

struct TodayFace: View {
    @Environment(\.widgetFamily) private var own
    var forced: WidgetFamily?
    private var family: WidgetFamily { forced ?? own }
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

struct WaterFace: View {
    @Environment(\.widgetFamily) private var own
    var forced: WidgetFamily?
    private var family: WidgetFamily { forced ?? own }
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

struct SeasonFace: View {
    let glance: Glance?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(glance?.inside == true ? "Your plants grow inside all year" : glance?.weeks ?? "Your growing year").font(.system(size: 19, weight: .bold)).foregroundStyle(Ink.main).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            YearLine(a: glance?.frostStart, b: glance?.frostEnd, today: glance?.today ?? 0).frame(height: 40)
            HStack { ForEach(["Jan", "Apr", "Jul", "Oct"], id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) } }.font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.sub)
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).containerBackground(Ink.page, for: .widget)
    }
}
#endif
