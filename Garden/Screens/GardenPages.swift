import SwiftUI
import GardenKit

/// Photos and notes, newest first.
struct JournalView: View {
    @Environment(AppModel.self) private var m
    @State private var only = "all"
    var body: some View {
        let e = m.garden.entries.filter { x in x.day <= m.today && (only == "all" ? x.photo != nil || [.note, .picked, .problem, .planted, .flowered, .sprouted, .finished].contains(x.kind) : only == "photos" ? x.photo != nil : only == "notes" ? x.kind == .note || (x.text != nil && x.photo != nil) : x.kind == .picked) }.sorted { ($0.day, $0.photo == nil ? 0 : 1) > ($1.day, $1.photo == nil ? 0 : 1) }
        let months = Dictionary(grouping: e) { "\($0.day.year)-\($0.day.month)" }.values.sorted { $0[0].day > $1[0].day }
        Page("Journal", spacing: 26) {
            if m.garden.entries.isEmpty { PhotoView(.asset("tomato-flower")).frame(height: 240).clipShape(.rect(cornerRadius: 24, style: .continuous)); Headline("Your garden’s story starts here", "Add a photo or a line whenever something happens. In winter you’ll be glad you did.") } else {
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach([("all", "Everything"), ("photos", "Photos"), ("notes", "Notes"), ("picked", "Harvests")], id: \.0) { i, n in Pill(text: n, on: only == i) { only = i } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
                if e.isEmpty { Text("Nothing like that yet.").font(.read(17)).foregroundStyle(Ink.sub) }
                ForEach(months.prefix(18), id: \.[0].id) { a in Part("\(Say.month(a[0].day)) \(a[0].day.year == m.today.year ? "" : String(a[0].day.year))") { VStack(alignment: .leading, spacing: 18) { ForEach(a) { JournalRow(entry: $0) } } } }
            }
        } foot: { Button("Add a photo or note") { m.panel = .note(nil) }.buttonStyle(MainButton()).accessibilityIdentifier("addNote") }
    }
}
struct JournalRow: View {
    @Environment(AppModel.self) private var m
    let entry: GardenKit.Entry
    var body: some View {
        let name = (entry.plantID ?? m.garden.planting(entry.plantingID)?.plantID).flatMap { Library.shared[$0]?.name }
        if let p = entry.photo {
            VStack(alignment: .leading, spacing: 10) {
                PhotoView(Picture(p)).frame(height: 250).clipShape(.rect(cornerRadius: 24, style: .continuous))
                VStack(alignment: .leading, spacing: 2) { if let t = entry.text { Text(t).font(.mid(19, .title3)).foregroundStyle(Ink.main) }; Text([name, Say.short(entry.day)].compactMap { $0 }.joined(separator: ", ")).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
            }.accessibilityElement(children: .combine)
        } else { EntryLine(entry: entry) }
    }
}
/// One plant from its first day to now. Drag to go through time.
struct PhotosView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var at = 1.0
    var body: some View {
        let e = m.garden.entries.filter { $0.plantingID == id && $0.photo != nil }.sorted { $0.day < $1.day }
        if let p = m.garden.planting(id), !e.isEmpty {
            let i = min(e.count - 1, max(0, Int((at * Double(e.count - 1)).rounded()))), x = e[i]
            Page("\(p.title) in photos", spacing: 20) {
                PhotoView(Picture(x.photo)).frame(height: 460).clipShape(.rect(cornerRadius: 26, style: .continuous)).id(i).transition(.opacity)
                VStack(alignment: .leading, spacing: 4) { Text(Say.short(x.day)).font(.head(29)).foregroundStyle(Ink.main); Text([(p.added == nil ? p.started : nil).map { "Day \(max(1, x.day - $0 + 1))" }, x.text].compactMap { $0 }.joined(separator: ". ")).font(.read(17)).foregroundStyle(Ink.sub) }
                if e.count > 1 {
                    HStack(spacing: 8) { ForEach(e.indices, id: \.self) { k in Button { withAnimation { at = Double(k) / Double(e.count - 1) } } label: { PhotoView(Picture(e[k].photo)).frame(height: 62).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 12, style: .continuous)).overlay { if k == i { RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Ink.green, lineWidth: 3) } } }.buttonStyle(Press()).accessibilityLabel(Say.short(e[k].day)) } }
                }
            } foot: { Button("Add today’s photo") { m.panel = .note(id) }.buttonStyle(MainButton()) }
        } else { Gone() }
    }
}

struct SeedsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let y = m.today.year, s = m.garden.seeds.sorted { rank($0) < rank($1) }, open = s.filter { k in k.amount != "Empty" && now(k) }
        Page("Seed box") {
            if s.isEmpty { PhotoView(.asset("seedtray")).frame(height: 240).clipShape(.rect(cornerRadius: 24, style: .continuous)); Headline("Which seeds do you have?", "Take a photo of a packet and we’ll read it. You’ll see what’s still good and what can go in now.") } else {
                Headline(open.isEmpty ? "None of yours can go in right now" : "You can sow \(Say.list(open.prefix(3).map { $0.plantID.flatMap { Library.shared[$0]?.many } ?? $0.name.lowercased() })) now", "Kept cool and dry, seeds last years. The bar shows what’s left.")
                VStack(spacing: 18) { ForEach(s) { k in Button { m.panel = .seed(k.id) } label: { SeedRow(seed: k, year: y, now: now(k)) }.buttonStyle(Press()) } }
                NavigationLink(value: Route.sources("seeds")) { Text("How long seeds keep").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).underline() }.buttonStyle(Press())
            }
        } foot: { Button("Add a packet") { m.panel = .packet }.buttonStyle(MainButton()).accessibilityIdentifier("addPacket") }
    }
    private func now(_ k: SeedPacket) -> Bool { guard let c = m.climate, let p = k.plantID.flatMap({ Library.shared[$0] }) else { return false }; return p.timing(c, on: m.today, ways: [.seedOutdoors, .seedIndoors]).isNow }
    private func rank(_ k: SeedPacket) -> Int { k.amount == "Empty" ? 3 : now(k) ? 0 : { if case .old = k.age(in: m.today.year) { 2 } else { 1 } }() }
}
struct SeedRow: View {
    let seed: SeedPacket, year: Int, now: Bool
    var body: some View {
        HStack(spacing: 14) {
            PhotoView(seed.photo.map { Picture($0) } ?? seed.plantID.map { .asset($0) } ?? .empty).frame(width: 58, height: 74).clipShape(.rect(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) { Text([seed.name, seed.variety].compactMap { $0 }.joined(separator: ", ")).font(.semi(17)).foregroundStyle(Ink.main); Spacer(minLength: 6); if now, seed.amount != "Empty" { Stamp("Sow now") } }
                if case .fresh(let n) = seed.age(in: year), let all = seed.plantID.flatMap({ SeedLife.years($0) }) { HStack(spacing: 3) { ForEach(0..<all + 1, id: \.self) { i in Capsule().fill(i < all - n ? Ink.line : Ink.green).frame(height: 6) } }.accessibilityHidden(true) } else if case .old = seed.age(in: year) { Capsule().fill(Ink.orange).frame(width: 26, height: 6).accessibilityHidden(true) }
                Text("\(seed.amount == "Empty" ? "Empty" : age), \(seed.amount == "Full" ? "a full packet" : seed.amount == "Half" ? "half left" : seed.amount == "Empty" ? "from \(String(seed.year))" : "a few left")").font(.read(14, .footnote)).foregroundStyle(Ink.sub)
            }.multilineTextAlignment(.leading)
        }.contentShape(.rect)
    }
    private var age: String { switch seed.age(in: year) { case .fresh(0): "Use this year"; case .fresh(let n): "Good for \(Say.count(n, "more year"))"; case .old: "Old, may not all sprout"; case .unknown: "From \(String(seed.year))" } }
}

struct PastView: View {
    @Environment(AppModel.self) private var m
    let year: Int
    @State private var pick: Int?
    var body: some View {
        let y = pick ?? year, years = Set(m.garden.plantings.compactMap { $0.ended?.year }).sorted(by: >), ps = m.garden.plantings.filter { $0.ended?.year == y }.sorted { $0.ended! > $1.ended! }, b = YearBook(m.garden, year: y, today: m.today)
        Page("Past plants") {
            if years.count > 1 { HStack(spacing: 8) { ForEach(years, id: \.self) { k in Pill(text: String(k), on: k == y) { pick = k } } } }
            Headline("\(Say.capital(Say.words(ps.count))) finished in \(String(y))", "When you plan again, put each kind in a different spot than last time. It keeps some soil diseases from building up.")
            VStack(spacing: 16) { ForEach(ps) { p in
                let lb = m.garden.entries.filter { $0.plantingID == p.id && $0.kind == .picked }.reduce(0) { $0 + ($1.amount ?? 0) }
                NavigationLink(value: Route.planting(p.id)) { Row(photo: m.garden.picture(p, on: m.today), [p.title, p.variety].compactMap { $0 }.joined(separator: ", "), "\(p.started.map { p.added == nil ? Say.range($0, p.ended!) : "Until \(Say.short(p.ended!))" } ?? ""), \(m.space(p).lowercased())") { VStack(alignment: .trailing, spacing: 2) { Text(lb > 0 ? Say.pounds(lb) : ending(p)).font(.semi(16)).foregroundStyle(lb > 0 ? Ink.orangeText : Ink.sub) } } }.buttonStyle(Press())
            } }
            if b.grown > 0 { NavigationLink(value: Route.year(y)) { Row(symbol: "book.pages", "Look back at \(String(y))", "The whole year on one page") }.buttonStyle(Press()) }
        }
    }
    private func ending(_ p: Planting) -> String { switch p.ending { case .died: "Didn’t make it"; case .notSprouted: "Never came up"; case .removed: "Pulled out"; default: "Finished" } }
}
