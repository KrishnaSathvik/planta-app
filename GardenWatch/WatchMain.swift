import SwiftUI
import WatchConnectivity

@main struct WatchMain: App {
    @State private var link = Link()
    var body: some Scene { WindowGroup { WatchRoot().environment(link) } }
}

/// Holds what the phone last sent and tells it what got ticked off here.
@Observable final class Link: NSObject, WCSessionDelegate {
    var glance: Glance?
    var done: Set<String> = []
    @ObservationIgnored private var file: URL { URL.documentsDirectory.appending(path: "glance.json") }
    override init() {
        super.init()
        if ProcessInfo.processInfo.arguments.contains("-example") { glance = .sample; return }
        glance = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Glance.self, from: $0) }
        WCSession.default.delegate = self; WCSession.default.activate()
    }
    func tick(_ i: Glance.Item) { done.insert(i.id); if WCSession.default.activationState == .activated { WCSession.default.transferUserInfo(["done": i.id]) } }
    private func take(_ d: Data) { guard let g = try? JSONDecoder().decode(Glance.self, from: d) else { return }; glance = g; done = done.intersection(g.items.map(\.id)); try? d.write(to: file) }
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { let d = s.receivedApplicationContext["glance"] as? Data; Task { @MainActor in if let d { self.take(d) } } }
    nonisolated func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { let d = c["glance"] as? Data; Task { @MainActor in if let d { self.take(d) } } }
}

struct WatchRoot: View {
    @Environment(Link.self) private var link
    @State private var page = ProcessInfo.processInfo.arguments.firstIndex(of: "-page").flatMap { Int(ProcessInfo.processInfo.arguments[$0 + 1]) } ?? 0
    var body: some View {
        if let g = link.glance {
            TabView(selection: $page) { Jobs_(glance: g).tag(0); Water_(glance: g).tag(1); if g.inside != true { Year_(glance: g).tag(2) } }.tabViewStyle(.verticalPage)
        } else {
            VStack(spacing: 10) { Image(systemName: "leaf.fill").font(.system(size: 34)).foregroundStyle(Ink.green); Text("Set up your garden on your iPhone first").font(.headline).multilineTextAlignment(.center) }.padding()
        }
    }
}
struct Jobs_: View {
    @Environment(Link.self) private var link
    let glance: Glance
    var body: some View {
        let left = glance.items.filter { !link.done.contains($0.id) }
        NavigationStack {
            List {
                if left.isEmpty { VStack(alignment: .leading, spacing: 6) { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Ink.green); Text("All done").font(.headline); Text(glance.quiet).font(.footnote).foregroundStyle(.secondary) } }
                ForEach(left) { i in
                    NavigationLink { Detail(item: i) } label: { VStack(alignment: .leading, spacing: 2) { Text(i.title).font(.headline).fixedSize(horizontal: false, vertical: true) } }
                }
            }.navigationTitle("Today")
        }
    }
    struct Detail: View {
        @Environment(Link.self) private var link
        @Environment(\.dismiss) private var dismiss
        let item: Glance.Item
        var body: some View { ScrollView { VStack(alignment: .leading, spacing: 10) { Text(item.title).font(.title3.bold()); Text(item.why).font(.body).foregroundStyle(.secondary); Button("Done") { link.tick(item); dismiss() }.tint(Ink.green).buttonStyle(.borderedProminent) }.frame(maxWidth: .infinity, alignment: .leading) } }
    }
}
struct Water_: View {
    let glance: Glance
    var body: some View {
        let had = glance.rain.prefix(7).reduce(0, +), top = max(glance.need * 1.35, had)
        HStack(alignment: .bottom, spacing: 14) {
            GeometryReader { g in ZStack(alignment: .bottom) { Ink.soft; Ink.blue.frame(height: g.size.height * had / top) }.clipShape(.rect(topLeadingRadius: 5, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 5)).overlay(alignment: .top) { Capsule().fill(.white).frame(width: 44, height: 3).offset(y: g.size.height * (1 - glance.need / top)) } }.frame(width: 36, height: 120)
            VStack(alignment: .leading, spacing: 6) {
                Text(glance.water).font(.title3.bold())
                Text(glance.inside == true ? "Go by touch. Water only when the soil is dry." : "\(one(had)) of \(one(glance.need)) inches in the last week").font(.footnote).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 8).accessibilityElement(children: .combine)
    }
    private func one(_ d: Double) -> String { d.formatted(.number.precision(.fractionLength(0...1))) }
}
struct Year_: View {
    let glance: Glance
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(glance.weeks ?? "Your growing year").font(.title3.bold()).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 4) {
                YearLine(a: glance.frostStart, b: glance.frostEnd, today: glance.today).frame(height: 44)
                HStack { Text("Jan"); Spacer(); Text("Jun"); Spacer(); Text("Dec") }.font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            if let a = glance.frostStart, let b = glance.frostEnd { Text("Frost usually ends \(day(a)) and comes back \(day(b))").font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }.padding(.horizontal, 8)
    }
    private func day(_ part: Double) -> String { Date(timeIntervalSince1970: 1_798_761_600 + ((part * 365).rounded() - 1) * 86_400).formatted(Date.FormatStyle(timeZone: .gmt).month(.abbreviated).day()) }
}
