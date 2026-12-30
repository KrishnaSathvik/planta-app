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
            TabView(selection: $page) { Jobs_(glance: g).tag(0); Water_(glance: g).tag(1); Year_(glance: g).tag(2) }.tabViewStyle(.verticalPage)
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
            Text(glance.water).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.horizontal, 8).accessibilityElement(children: .combine)
    }
}
struct Year_: View {
    let glance: Glance
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(glance.weeks ?? "Your growing year").font(.title3.bold())
            HStack(alignment: .bottom, spacing: 2) { ForEach(0..<26, id: \.self) { i in let x = (Double(i) + 0.5) / 26, free = x > (glance.frostStart ?? 0) && x < (glance.frostEnd ?? 1), here = Int(glance.today * 26) == i, h = 0.55 + 0.45 * sin((x - 0.22) * 2 * .pi); Capsule().fill(here ? .white : (free ? Ink.green : Ink.blue).opacity(x < glance.today ? 0.45 : 1)).frame(height: max(8, 50 * h) + (here ? 8 : 0)) } }.frame(height: 60, alignment: .bottom)
        }.padding(.horizontal, 8)
    }
}
