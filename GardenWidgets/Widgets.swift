import WidgetKit
import SwiftUI

struct Moment: TimelineEntry { let date: Date, glance: Glance? }
struct Source: TimelineProvider {
    func placeholder(in c: Context) -> Moment { Moment(date: .now, glance: nil) }
    func getSnapshot(in c: Context, completion: @escaping (Moment) -> Void) { completion(Moment(date: .now, glance: Glance.load())) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<Moment>) -> Void) { completion(Timeline(entries: [Moment(date: .now, glance: Glance.load())], policy: .after(.now.addingTimeInterval(3600 * 2)))) }
}
struct TodayWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "today", provider: Source()) { m in Text(m.glance?.items.first?.title ?? "Open the app to set up your garden").containerBackground(Ink.page, for: .widget) }.configurationDisplayName("Today in the garden").description("The next thing to do.").supportedFamilies([.systemSmall, .systemMedium]) }
}
@main struct GardenWidgetBundle: WidgetBundle { var body: some Widget { TodayWidget() } }
