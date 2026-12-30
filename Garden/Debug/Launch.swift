#if DEBUG
import SwiftUI
import GardenKit

/// Used only by tests and for taking pictures. Never part of the app people get.
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static func has(_ s: String) -> Bool { args.contains(s) }
    static func value(_ s: String) -> String? { args.firstIndex(of: s).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
    static func model() -> AppModel {
        guard has("-test") else { return AppModel() }
        let s = Store(file: Store.folder.appending(path: "test.json")); if has("-clean") { try? FileManager.default.removeItem(at: s.file) }
        return AppModel(store: s, now: value("-now").map { date($0) })
    }
    /// Local time, so the pictures say the same on every machine.
    static func date(_ s: String) -> Date { let f = DateFormatter(); f.locale = .init(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; return f.date(from: s) ?? .now }
    /// True when the app was opened straight into a state and must not load anything itself.
    static func run(_ m: AppModel) async -> Bool {
        guard has("-test") else { return false }
        if has("-tall") { await Tall.run(); return true }
        guard has("-example") else { return false }
        if let n = value("-shot"), let s = Gallery.all.first(where: { $0.name == n }) { s.go(m) } else { m.showExample() }
        return true
    }
}

/// Every screen worth a picture, by name.
struct Shot {
    var name: String, tab = MainTab.today, routes: [Route] = [], panel: Panel?, day = Example.summer, frost = false, noWeather = false
    var adjust: (inout Garden) -> Void = { _ in }
    var before: () -> Void = {}
    init(_ n: String, _ t: MainTab = .today, _ r: Route..., panel: Panel? = nil, day: Day = Example.summer, frost: Bool = false, noWeather: Bool = false, adjust: @escaping (inout Garden) -> Void = { _ in }, before: @escaping () -> Void = {}) { name = n; tab = t; routes = r; self.panel = panel; self.day = day; self.frost = frost; self.noWeather = noWeather; self.adjust = adjust; self.before = before }
    func go(_ m: AppModel) {
        Drafts.wrong = nil; Drafts.facts = nil; Drafts.plan = nil; Drafts.planStep = 0; Drafts.start = 0; before()
        var g = Example.garden(day); adjust(&g); m.fixedNow = day.date(hour: 9); m.showExample(g, weather: Example.weather(day, frost: frost, now: day.date(hour: 8)), day: day)
        if noWeather { m.weather = nil; m.sky = .failed }
        m.tab = tab; m.paths[tab] = routes; m.panel = panel
    }
}
enum Gallery {
    static let all: [Shot] = [
        Shot("today"), Shot("plant-now", .plant), Shot("plant-page", .plant, .plant("carrot")), Shot("plant-tomato", .plant, .plant("tomato")), Shot("how-to", .plant, .plant("carrot"), .howTo("carrot")),
        Shot("garden", .garden), Shot("bed", .garden, .space(Example.bed)), Shot("one-plant", .garden, .planting(Example.tomato)),
        Shot("help", .help), Shot("wrong-1-which", .help, panel: .whatsWrong(nil)), Shot("wrong-3-signs", .help, panel: .whatsWrong(nil), before: { Drafts.wrong = .init(planting: Example.tomato, photo: "asset:problem-septoria", signs: ["spots", "yellow"], step: 2) }),
        Shot("wrong-5-result", .help, panel: .whatsWrong(nil), before: { Drafts.wrong = .init(planting: Example.tomato, photo: "asset:problem-septoria", signs: ["spots", "yellow"], places: ["lowLeaves"], step: 4) }), Shot("problem", .help, .problem("septoria", nil)), Shot("watching", .garden, .recovery(Example.trouble)),
        Shot("frost-tonight", day: Day(2027, 10, 14), frost: true)
    ]
}

/// Pictures of whole screens, top to bottom, saved as files.
enum Tall {
    static func run() async {
        let out = URL.documentsDirectory.appending(path: "tall"), dark = Launch.has("-dark"), big = Launch.has("-big"), only = Launch.value("-only").map { Set($0.split(separator: ",").map(String.init)) }
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        for s in Gallery.all where only?.contains(s.name) ?? true {
            let m = AppModel(store: Store(file: URL.temporaryDirectory.appending(path: "tall.json"))); s.go(m); m.panel = nil
            let v: AnyView = s.name.hasPrefix("start") ? AnyView(StartFlow().environment(m)) : s.panel.map { AnyView(PanelFor(panel: $0).environment(m)) } ?? AnyView(MainTabs().environment(m))
            await draw(s.name, v, s.panel == nil ? 250 : 150, scene, out, dark, big)
        }
        try? Data().write(to: out.appending(path: "done"))
    }
    static func draw(_ name: String, _ v: AnyView, _ extra: CGFloat, _ scene: UIWindowScene, _ out: URL, _ dark: Bool, _ big: Bool) async {
        let root = AnyView(v.environment(\.wholePage, true).dynamicTypeSize(big ? .accessibility2 : .large).tint(Ink.greenText).transaction { $0.disablesAnimations = true })
        let w = UIWindow(windowScene: scene), h = UIHostingController(rootView: root)
        // The simulator can't draw a picture taller than 2,730 points, so long pages are drawn in parts and joined.
        let most: CGFloat = 2600, bars: CGFloat = 160, foot: CGFloat = 190, page = WholePage.shared
        page.heights = [:]; page.shift = 0
        w.overrideUserInterfaceStyle = dark ? .dark : .light; w.frame = .init(x: 0, y: 0, width: 402, height: most); h.view.frame = w.bounds
        h.additionalSafeAreaInsets = .init(top: max(0, 62 - w.safeAreaInsets.top), left: 0, bottom: 0, right: 0)
        w.rootViewController = h; w.makeKeyAndVisible(); try? await Task.sleep(for: .milliseconds(450))
        let tall = max(874, page.height + extra + (big ? 90 : 0)), view = min(most, tall)
        w.frame.size.height = view; try? await Task.sleep(for: .milliseconds(850))
        let f = UIGraphicsImageRendererFormat(); f.scale = 2
        func shot() -> UIImage { UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) } }
        var parts: [(UIImage, CGFloat, CGFloat, CGFloat)] = [(shot(), 0, 0, tall > most ? view - foot : view)], done = tall > most ? view - foot : tall
        while done < tall {
            page.shift = min(tall - view, done - bars); let last = page.shift == tall - view, end = last ? view : view - foot
            try? await Task.sleep(for: .milliseconds(500)); parts.append((shot(), done - page.shift, done, end)); done = end + page.shift
        }
        page.shift = 0
        let img = UIGraphicsImageRenderer(size: .init(width: 402, height: tall), format: f).image { c in
            for (p, from, at, end) in parts { c.cgContext.saveGState(); c.cgContext.clip(to: .init(x: 0, y: at, width: 402, height: end - from)); p.draw(at: .init(x: 0, y: at - from)); c.cgContext.restoreGState() }
        }
        try? img.jpegData(compressionQuality: 0.86)?.write(to: out.appending(path: "\(name)\(big ? "-large-text" : "")-\(dark ? "dark" : "light").jpg"), options: .atomic)
        w.isHidden = true; w.rootViewController = nil
    }
}
#endif
