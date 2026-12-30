import WidgetKit
import SwiftUI

struct Moment: TimelineEntry { let date: Date, glance: Glance? }
struct Source: TimelineProvider {
    func placeholder(in c: Context) -> Moment { Moment(date: .now, glance: .sample) }
    func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, glance: Glance.load() ?? (c.isPreview ? .sample : nil))) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Moment>) -> Void) { completion(Timeline(entries: [Moment(date: .now, glance: Glance.load())], policy: .after(.now.addingTimeInterval(7200)))) }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Source()) { TodayFace(glance: $0.glance) }
            .configurationDisplayName("Today in the garden").description("The next thing to do, and why.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct WaterWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "water", provider: Source()) { WaterFace(glance: $0.glance) }
            .configurationDisplayName("Should I water?").description("Rain and watering this week against what the garden needs.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct SeasonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "season", provider: Source()) { SeasonFace(glance: $0.glance) }
            .configurationDisplayName("The growing year").description("Where you are between the last frost and the first.")
            .supportedFamilies([.systemMedium])
    }
}
@main struct GardenWidgetBundle: WidgetBundle { var body: some Widget { TodayWidget(); WaterWidget(); SeasonWidget() } }
