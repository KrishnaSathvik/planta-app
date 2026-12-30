import SwiftUI
import UserNotifications
import GardenKit

struct SettingsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let s = m.garden.settings
        Page("Settings") {
            VStack(spacing: 12) {
                link(.places, "mappin.and.ellipse", "Where you garden", m.garden.place.map { "\($0.city), \($0.state)" } ?? "Not set", "places")
                link(.reminders, "bell", "Reminders", s.remind ? "On, around \(hour(s.remindHour))" : "Off", "reminders")
                Toggle(isOn: Binding { s.pets } set: { v in m.change { $0.settings.pets = v } }) { Row(symbol: "pawprint", "I have a cat or dog", "Warn me about harmful plants", arrow: false) }.tint(Ink.green).accessibilityIdentifier("petsToggle")
                Button { m.panel = .prices } label: { Row(symbol: "tag", "Store prices", s.prices.isEmpty ? "For working out what you saved" : "\(Say.count(s.prices.count, "price")) set") }.buttonStyle(Press())
                link(.data, "externaldrive", "Your data", "Make a copy, or delete everything", "data")
                link(.pro, "sparkles", "What may cost money later", "Nothing is for sale yet", "pro")
                link(.about, "info.circle", "Sources and photo credits", "Where the facts and pictures come from", "about")
            }
            Text("\(Brand.name) keeps everything on this phone. It asks the US weather services about your area, never about you.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func link(_ r: Route, _ s: String, _ t: String, _ sub: String, _ id: String) -> some View { NavigationLink(value: r) { Row(symbol: s, t, sub) }.buttonStyle(Press()).accessibilityIdentifier("set-\(id)") }
}
func hour(_ h: Int) -> String { h == 0 ? "midnight" : h == 12 ? "noon" : h < 12 ? "\(h) AM" : "\(h - 12) PM" }

struct RemindersView: View {
    @Environment(AppModel.self) private var m
    @State private var status = UNAuthorizationStatus.notDetermined
    @Environment(\.openURL) private var open
    var body: some View {
        let s = m.garden.settings, notes = Reminders.notes({ var g = m.garden; g.settings.remind = true; return g }(), m.weather, from: m.today).sorted { ($0.day, $0.hour) < ($1.day, $1.hour) }
        Page("Reminders") {
            Headline(s.remind ? "One reminder a day, at most" : "Want a nudge when something’s due?", "Frost warnings are extra, because they can’t wait.")
            Toggle(isOn: Binding { s.remind } set: { turn($0) }) { Text("Remind me").font(.semi(18)).foregroundStyle(Ink.main) }.tint(Ink.green).accessibilityIdentifier("remind")
            if s.remind, status == .denied { VStack(alignment: .leading, spacing: 8) { Label("Notifications are off for this app in your phone’s settings.", systemImage: "exclamationmark.circle.fill").font(.med(16)).foregroundStyle(Ink.orangeText); Button("Open phone settings") { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { open(u) } }.buttonStyle(TextButton()) } }
            if !notes.isEmpty {
                Part(s.remind ? "Coming this week" : "What you’d get this week") { VStack(alignment: .leading, spacing: 14) { ForEach(notes.prefix(4), id: \.self) { n in HStack(alignment: .top, spacing: 12) { Image(systemName: n.id.hasPrefix("frost") ? "thermometer.snowflake" : "bell.fill").foregroundStyle(n.id.hasPrefix("frost") ? Ink.blue : Ink.green).frame(width: 24); VStack(alignment: .leading, spacing: 2) { Text(n.title).font(.semi(16)).foregroundStyle(Ink.main); Text("\(Say.capital(Say.near(n.day, from: m.today))) at \(hour(n.hour))").font(.read(14, .footnote)).foregroundStyle(Ink.sub) } } } } }
            }
            if s.remind {
                Part("When") {
                    Count("Remind me at", bind(\.remindHour), 5...20, "") { hour(Int($0)) }
                    pick("Quiet from", \.quietFrom, 18...23); pick("Until", \.quietTo, 4...10)
                }
                Part("What about") { VStack(spacing: 14) { t("Frost", "The evening before", \.frostAlerts, Ink.blue); t("Watering", "Only when rain won’t do it", \.wateringAlerts, Ink.blue); t("Planting days", "Before a window closes", \.plantingAlerts, Ink.green); t("Picking and care", "Ripe food, tying, feeding", \.checkAlerts, Ink.orange) } }
            }
        }.task { status = await Reminders.allowed() }
    }
    private func bind(_ k: WritableKeyPath<GardenKit.Settings, Int>) -> Binding<Double> { Binding { Double(m.garden.settings[keyPath: k]) } set: { v in m.change { $0.settings[keyPath: k] = Int(v) } } }
    private func pick(_ n: String, _ k: WritableKeyPath<GardenKit.Settings, Int>, _ r: ClosedRange<Int>) -> some View { HStack { Text(n).font(.med(17)).foregroundStyle(Ink.main); Spacer(); Picker(n, selection: Binding { m.garden.settings[keyPath: k] } set: { v in m.change { $0.settings[keyPath: k] = v } }) { ForEach(Array(r), id: \.self) { Text(hour($0)).tag($0) } }.tint(Ink.greenText) } }
    private func t(_ n: String, _ s: String, _ k: WritableKeyPath<GardenKit.Settings, Bool>, _ c: Color) -> some View { Toggle(isOn: Binding { m.garden.settings[keyPath: k] } set: { v in m.change { $0.settings[keyPath: k] = v } }) { VStack(alignment: .leading, spacing: 2) { Text(n).font(.semi(17)).foregroundStyle(Ink.main); Text(s).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.tint(c) }
    private func turn(_ on: Bool) { m.change { $0.settings.remind = on }; if on, !m.garden.example { Task { _ = await Reminders.ask(); status = await Reminders.allowed(); m.after() } } else if !on { Reminders.clear() } }
}

struct PlacesView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        Page("Where you garden") {
            ForEach(m.garden.places) { p in
                let on = p.id == m.garden.place?.id
                VStack(alignment: .leading, spacing: 14) {
                    Choice(p.name == "Home" ? "\(p.city), \(p.state)" : "\(p.name), \(p.city)", p.climate.lastFrost(m.today.year).flatMap { a in p.climate.firstFrost(m.today.year).map { "Frost free from \(Say.short(a)) to \(Say.short($0))" } } ?? "Rarely freezes", on: on) { m.change { $0.placeID = p.id }; m.weather = nil; Task { await m.loadWeather(force: true) } }
                    if on { SeasonBand(climate: p.climate, lat: p.lat, today: m.today); Text("Weather station: \(p.climate.station.name.capitalized), \(Say.count(max(1, Int(p.climate.miles.rounded())), "mile")) away").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
                }
            }
        } foot: { Button("Add another place") { m.panel = .place }.buttonStyle(MainButton()).accessibilityIdentifier("addPlace") }
    }
}

struct DataView: View {
    @Environment(AppModel.self) private var m
    @State private var copy: URL?
    @State private var sure = false
    var body: some View {
        Page("Your data") {
            Headline("It’s all on this phone", "\(Say.count(m.garden.plantings.count, "plant")), \(Say.count(m.garden.entries.count, "note")) and \(Say.count(m.garden.entries.filter { $0.photo != nil }.count, "photo")). There’s no account, so if you delete the app, it goes too.")
            Part("Keep a copy", note: "A file with your plants, dates and notes. Photos stay in the app.") {
                if let copy { ShareLink(item: copy) { Label("Save or send the copy", systemImage: "square.and.arrow.up") }.buttonStyle(SoftButton()).accessibilityIdentifier("shareCopy") } else { Button("Make a copy") { make() }.buttonStyle(SoftButton()).accessibilityIdentifier("makeCopy") }
            }
            if !m.garden.example { Part("Start over") { Button("Delete everything") { sure = true }.font(.semi(17)).foregroundStyle(Ink.orangeText).frame(minHeight: 44).accessibilityIdentifier("deleteAll") } }
        }
        .confirmationDialog("Delete your whole garden?", isPresented: $sure, titleVisibility: .visible) { Button("Delete everything", role: .destructive) { m.erase() } } message: { Text("Plants, notes and photos in this app are gone for good.") }
    }
    private func make() { let u = URL.temporaryDirectory.appending(path: "My garden \(m.today).json"), e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys]; if let d = try? e.encode(m.garden), (try? d.write(to: u, options: .atomic)) != nil { copy = u } else { m.say("The copy couldn’t be made.") } }
}

struct ProView: View {
    var body: some View {
        Page("Later") {
            Headline("Nothing is for sale yet", "Everything you see works for free. These extras cost money to run, so they’d be part of a paid plan if they’re added.")
            VStack(alignment: .leading, spacing: 22) {
                item("camera.viewfinder", "Name any plant from a photo", "For now, your iPhone’s own Look Up can name many of them.")
                item("cross.case", "Check a sick plant from a photo", "For now, you pick what you see and we compare it with known problems.")
                item("text.bubble", "Ask anything, in any words", "For now, answers come from the facts already in the app.")
            }
            Part("What we have in mind") { HStack(spacing: 12) { price("$5.99", "a month"); price("$29.99", "a year") } }
            Text("You can’t buy this here, and nothing will be charged.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub)
        }
    }
    private func item(_ s: String, _ t: String, _ d: String) -> some View { HStack(alignment: .top, spacing: 16) { Image(systemName: s).font(.system(size: 24)).foregroundStyle(Ink.greenText).frame(width: 32); VStack(alignment: .leading, spacing: 3) { Text(t).font(.semi(17)).foregroundStyle(Ink.main); Text(d).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true) } }
    private func price(_ a: String, _ b: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(a).font(.head(28)).foregroundStyle(Ink.main); Text(b).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)) }
}

struct AboutView: View {
    var body: some View {
        let c = Credits.all.values.filter { $0.author != nil }.sorted { $0.file < $1.file }
        Page("Sources and credits") {
            Headline("Where it all comes from")
            Part("Facts") { VStack(alignment: .leading, spacing: 14) {
                line("Planting, care and problems", "State university extension services, mostly. Each plant and problem lists its own.")
                line("Frost dates and usual weather", "NOAA’s 30 year averages, 1991 to 2020.")
                line("Rain and forecast", "The National Weather Service and the NOAA Regional Climate Centers.")
                line("Daylight and growth", "North Carolina State Extension, on the weeks under 10 hours.")
                line("Pets", "The ASPCA’s plant lists.")
                line("Lettering", "Based on Mona Sans by GitHub, under the Open Font License.")
            } }
            Part("What it can’t do") { Text("Dates are averages, and gardens differ. Problem matches are a best guess from what you pick, not a diagnosis. For anything that worries you, ask your county extension office, or your vet if a pet has eaten something.").font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) }
            Part("Photos") { VStack(alignment: .leading, spacing: 12) { ForEach(c, id: \.file) { p in
                let who = p.author.flatMap { $0.hasPrefix("not recorded") ? nil : $0 }, t = [name(p.file), who, p.licence].compactMap { $0 }.joined(separator: ", ")
                if let u = p.source.flatMap(URL.init(string:)) { Link(destination: u) { Text(t).font(.read(15, .subheadline)).foregroundStyle(Ink.sub).multilineTextAlignment(.leading) } } else { Text(t).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
            } } }
        }
    }
    private func line(_ a: String, _ b: String) -> some View { VStack(alignment: .leading, spacing: 2) { Text(a).font(.semi(17)).foregroundStyle(Ink.main); Text(b).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true) }
    private func name(_ f: String) -> String { let n = (f as NSString).deletingPathExtension; return Library.shared[n]?.name ?? Say.capital(n.replacingOccurrences(of: "problem-", with: "").replacingOccurrences(of: "-", with: " ")) }
}
