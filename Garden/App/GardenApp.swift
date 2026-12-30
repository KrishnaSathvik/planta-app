import SwiftUI
import GardenKit
import BackgroundTasks

@main struct MainApp: SwiftUI.App {
    @State private var model: AppModel
    init() {
        #if DEBUG
        let m = Launch.model()
        #else
        let m = AppModel()
        #endif
        _model = State(initialValue: m)
        WatchLink.shared.start(m)
    }
    var body: some Scene {
        WindowGroup { RootView().environment(model) }
            .backgroundTask(.appRefresh(Reminders.task)) { await Self.refresh() }
    }
    /// Looks at the weather a few times a day so a frost warning can go out even when the app is closed.
    @MainActor static func refresh() async {
        guard let g = try? Store().load(), let p = g.place, let w = try? await WeatherStore.load(p, now: .now) else { return }
        await Reminders.plan(g, w)
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.scenePhase) private var scene
    var body: some View {
        ZStack {
            switch m.phase {
            case .opening: Ink.page.ignoresSafeArea()
            case .start: StartFlow().transition(.opacity)
            case .damaged: DamagedView()
            case .ready: MainTabs().transition(.opacity)
            }
        }
        .tint(Ink.greenText)
        .animation(.smooth, value: m.phase)
        .task {
            #if DEBUG
            if await Launch.run(m) { return }
            #endif
            await m.open()
        }
        .onChange(of: scene) { _, s in if s == .active { Task { await m.wake() } } }
        .onOpenURL { m.open(url: $0) }
    }
}

/// Shown if the garden file can't be read. A copy is kept.
struct DamagedView: View {
    @Environment(AppModel.self) private var m
    @State private var sure = false
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Headline("Your garden couldn’t be opened", "Your phone may still be starting up. Close the app and open it again. Nothing has been deleted.")
            Spacer()
            Button("Try again") { Task { await m.open() } }.buttonStyle(MainButton())
            Button("Start a new garden") { sure = true }.buttonStyle(SoftButton())
        }
        .padding(24).background(Ink.page)
        .confirmationDialog("Start a new garden?", isPresented: $sure, titleVisibility: .visible) { Button("Start new", role: .destructive) { m.phase = .start } } message: { Text("A copy of the old one stays on your phone.") }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        @Bindable var m = m
        VStack(spacing: 0) {
            if m.garden.example { ExampleBar() }
            TabView(selection: $m.tab) {
                Tab("Today", systemImage: "sun.max.fill", value: MainTab.today) { stack(.today) { TodayView() } }
                Tab("Plant", systemImage: "leaf.fill", value: MainTab.plant) { stack(.plant) { PlantTab() } }
                Tab("Garden", systemImage: "square.grid.2x2.fill", value: MainTab.garden) { stack(.garden) { GardenTab() } }
                Tab("Season", systemImage: "calendar", value: MainTab.season) { stack(.season) { SeasonTab() } }
                Tab("Help", systemImage: "questionmark", value: MainTab.help, role: .search) { stack(.help) { HelpTab() } }
            }
        }
        .tint(Ink.greenText)
        .sheet(item: $m.panel) { p in PanelFor(panel: p).environment(m).tint(Ink.greenText) }
        .overlay(alignment: .bottom) { ToastSpot() }
        .animation(.snappy, value: m.toast)
    }
    private func stack<V: View>(_ t: MainTab, @ViewBuilder _ v: () -> V) -> some View {
        NavigationStack(path: Binding { m.paths[t] ?? [] } set: { m.paths[t] = $0 }) {
            v().navigationDestination(for: Route.self) { ScreenFor(route: $0).environment(\.pageDepth, 1) }
        }
    }
}

struct ToastSpot: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        if let t = m.toast {
            Toast(text: t).padding(.bottom, 74)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: t) { try? await Task.sleep(for: .seconds(2.8)); m.toast = nil }
        }
    }
}

struct ExampleBar: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        HStack(spacing: 8) {
            Text("Example garden").font(.semi(14, .footnote))
            Spacer(minLength: 4)
            Button("Set up mine") { m.leaveExample() }
                .font(.semi(14, .footnote)).padding(.horizontal, 12).frame(minHeight: 30)
                .background(.white.opacity(0.2), in: .capsule).accessibilityIdentifier("leaveExample")
        }
        .foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 5)
        .background { Ink.pick(0x0B0F0C, 0x1E2120).ignoresSafeArea(edges: .top) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// A sheet with a title, a way out and one thing to finish.
struct SheetFrame<Content: View, Foot: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @ViewBuilder var content: Content
    @ViewBuilder var foot: Foot
    init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder foot: () -> Foot) { self.title = title; self.content = content(); self.foot = foot() }
    var body: some View {
        NavigationStack {
            Page(title, spacing: 26) { content } foot: { foot }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() }.accessibilityIdentifier("close") } }
                .navigationDestination(for: Route.self) { ScreenFor(route: $0) }
        }
    }
}
