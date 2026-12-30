import SwiftUI
import GardenKit

/// One plant: is it right for me, is it the right time, and what does it need?
struct PlantPage: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    var body: some View {
        PhotoPage(.asset(plant.id), height: 390) {
            Headline(plant.name, plant.blurb)
            if !plant.indoor { TimingPart(plant: plant) }
            FitPart(plant: plant)
            Needs(plant: plant)
            if plant.height != nil, plant.spacing != nil || plant.spread != nil { SizePart(plant: plant) }
            HowPart(plant: plant)
            if let r = plant.ready { ReadyPart(plant: plant, ready: r) }
            Friends(plant: plant)
            Wrong(plant: plant)
            More(plant: plant)
        } foot: {
            Button("Add to my garden") { m.panel = .add(plant.id, nil) }.buttonStyle(MainButton()).accessibilityIdentifier("addPlant")
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                let on = m.garden.settings.saved.contains(plant.id)
                Button(on ? "Saved" : "Save", systemImage: on ? "heart.fill" : "heart") { m.toggleSaved(plant.id) }.tint(on ? Ink.greenText : Ink.main).accessibilityIdentifier("save")
            }
        }
        .onAppear { m.seen(plant.id) }
    }
}

private struct TimingPart: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    var body: some View {
        if let c = m.climate {
            let t = plant.timing(c, on: m.today), city = m.garden.place?.city ?? "your area"
            Part(title(t), note: note(t, c, city)) {
                if t != .unknown {
                    PlantYear(plant: plant, climate: c, year: year(t), today: m.today)
                }
            }
        } else if !m.garden.places.isEmpty {
            Part("When to plant it depends on where you live", note: "Tell us your town and we’ll look up the dates.") { Button("Set my town") { m.panel = .place }.buttonStyle(SoftButton()).accessibilityIdentifier("setTown") }
        }
    }
    private func year(_ t: Timing) -> Int { if case .later(let w, _) = t, w.from.year > m.today.year, m.today.month > 9 { return w.from.year }; return m.today.year }
    private func title(_ t: Timing) -> String {
        switch t {
        case .now(let w, _) where w.allYear: "Any time of year works here"
        case .now(_, let l): l == 0 ? "Today is the last good day" : l <= 14 ? "Good time now, with \(Say.span(l)) left" : "Now is a good time"
        case .late(_, let u): "A little late, but fine until \(Say.short(u))"
        case .soon(let w, _): "Wait until \(Say.near(w.from, from: m.today))"
        case .later(let w, _): w.from.year > m.today.year ? "Next time is \(Say.month(w.from))" : "Not yet. It goes in from \(Say.short(w.from))"
        case .anytime: "Any time is fine"
        case .unknown: "No planting dates for it here yet"
        }
    }
    private func note(_ t: Timing, _ c: Climate, _ city: String) -> String {
        guard let w = t.window else { return "We only use published dates, and found none for \(city). The rest of this page still holds. Your county extension office can tell you when." }
        let start = max(w.from, m.today), h = plant.harvest(start: start, way: w.way, climate: c)
        let eat = h.map { plant.kind == .flower ? "" : " \(w.from > m.today ? "You’d pick" : "Start today and you’d pick") from \(Say.about($0.from))." } ?? ""
        if w.allYear { return "\(w.way.verb(plant)) in \(city) whenever you like.\(eat)" }
        return "\(w.way.verb(plant)) in \(city) \(Say.range(w.from, w.to))\(w.from.year > m.today.year ? ", \(w.from.year)" : "").\(eat)"
    }
}

/// Whether it suits the spots someone has.
private struct FitPart: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    var body: some View {
        let s = m.garden.here
        if !s.isEmpty {
            let good = s.filter { plant.fit($0).works }
            VStack(alignment: .leading, spacing: 12) {
                ForEach(good.isEmpty ? Array(s.prefix(1)) : Array(good.prefix(2))) { x in
                    let f = plant.fit(x)
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: f.works ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(f.works ? Ink.green : Ink.orange).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(f.works ? "It suits your \(x.name.lowercased())" : "Not a match for your \(x.name.lowercased())").font(.semi(17)).foregroundStyle(Ink.main)
                            if let t = said(f, x) { Text(t).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
                        }.fixedSize(horizontal: false, vertical: true)
                    }
                }
                ForEach([pets].compactMap { $0 }, id: \.0) { t, sub, ok in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: ok ? "pawprint.circle.fill" : "exclamationmark.triangle.fill").foregroundStyle(ok ? Ink.green : Ink.orange).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) { Text(t).font(.semi(17)).foregroundStyle(Ink.main); if let sub { Text(sub).font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
    private func said(_ f: Fit, _ s: Space) -> String? {
        switch f {
        case .no(let w): return w
        case .notes(let n): return n.joined(separator: " ")
        case .good:
            guard s.kind == .bed || s.kind == .ground, !plant.indoor else { return nil }
            let n = GardenKit.Layout.room(for: plant, in: s, m.garden, from: m.today, to: m.today + 60)
            return n > 0 ? "There’s room for \(n) more right now." : "It’s full right now, so you’d wait for space."
        }
    }
    private var pets: (String, String?, Bool)? {
        guard let p = plant.pets else { return nil }
        if p.harmful { return ("Keep \(Say.list([p.dogs == "toxic" ? "dogs" : nil, p.cats == "toxic" ? "cats" : nil].compactMap { $0 })) away from it", p.note, false) }
        return p.safe ? ("Safe for cats and dogs", p.note, true) : nil
    }
}

struct Tileful<Pic: View>: View {
    let title: String, sub: String
    @ViewBuilder var pic: Pic
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            pic.frame(maxWidth: .infinity).frame(height: 66)
            VStack(alignment: .leading, spacing: 2) { Text(title).font(.semi(17)).foregroundStyle(Ink.main); Text(sub).font(.read(14, .footnote)).foregroundStyle(Ink.sub) }.fixedSize(horizontal: false, vertical: true)
        }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Ink.soft, in: .rect(cornerRadius: 22, style: .continuous))
    }
}

private struct Needs: View {
    @Environment(\.dynamicTypeSize) private var type
    let plant: Plant
    var body: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: type.isAccessibilitySize ? 1 : 2)
        Part("What it needs from you") {
            LazyVGrid(columns: cols, spacing: 12) {
                if let s = plant.sun { Tileful(title: "\(Say.number(s.least)) to \(Say.number(max(s.best, s.least))) hours of sun", sub: s.note ?? (s.least >= 6 ? "The sunniest spot you have" : "Some shade is fine")) { SunArc(least: s.least, best: s.best) } }
                if let l = plant.light { Tileful(title: "\(Say.capital(l.level)) light", sub: l.note ?? "") { LightBars(level: l.level) } }
                if let w = plant.water, let a = w.inchesLow { let b = w.inchesHigh ?? a; Tileful(title: "\(a == b ? Say.inches(a) : "\(Say.number(a)) to \(Say.inches(b))") of water a week", sub: w.note ?? "Rain counts") { Drops(n: b) } }
                if let w = plant.indoorWater { Tileful(title: w.summerDays.map { $0[0] == $0[1] ? "Water every \($0[0]) days" : "Water every \($0[0]) to \($0[1]) days" } ?? w.whenDryInches.map { "Water when \(Say.inches($0)) down is dry" } ?? "Water when dry", sub: [w.note, w.winterDays != nil ? "Less in winter." : nil].compactMap { $0 }.joined(separator: " ")) { EveryDots(gap: w.summerDays?[0] ?? 7) } }
                if let d = plant.days, plant.kind != .flower { Tileful(title: "\(Say.span(d[0]).components(separatedBy: " ")[0]) to \(Say.span(d[1])) to food", sub: plant.daysFrom == "plant" ? "From a small plant" : "From seed") { WeeksLine(low: d[0], high: d[1]) } }
                Tileful(title: ["", "Easy to grow", "Takes some care", "Needs attention"][min(3, max(1, plant.difficulty))], sub: plant.difficultyWhy ?? "") { Effort(n: plant.difficulty) }
            }
        }
    }
    struct LightBars: View { let level: String
        var body: some View { let n = level.contains("low") ? 1 : level.contains("medium") ? 2 : 3
            HStack(alignment: .bottom, spacing: 8) { ForEach(1...3, id: \.self) { i in RoundedRectangle(cornerRadius: 6).fill(i <= n ? Ink.orange : Ink.line).frame(width: 26, height: CGFloat(18 + i * 15)) } }.frame(maxHeight: .infinity, alignment: .bottom).accessibilityHidden(true) } }
    struct Drops: View { let n: Double
        var body: some View { HStack(alignment: .bottom, spacing: 6) { ForEach(0..<max(1, Int(n.rounded(.up))), id: \.self) { i in Image(systemName: "drop.fill").font(.system(size: 44)).foregroundStyle(Ink.blue) } }.frame(maxHeight: .infinity, alignment: .center).accessibilityHidden(true) } }
    struct EveryDots: View { let gap: Int
        var body: some View { VStack(spacing: 14) { ForEach(0..<3, id: \.self) { r in HStack(spacing: 6) { ForEach(0..<7, id: \.self) { c in Circle().fill((r * 7 + c) % max(1, gap) == 0 ? Ink.blue : Ink.line).frame(width: 13, height: 13) } } } }.accessibilityHidden(true) } }
    struct WeeksLine: View { let low: Int, high: Int
        var body: some View { let a = Double(low) / 7, b = Double(high) / 7, n = max(16, Int(b.rounded(.up)))
            HStack(alignment: .bottom, spacing: 2) { ForEach(0..<n, id: \.self) { i in Capsule().fill(Double(i) >= a - 1 && Double(i) < b ? Ink.orange : Double(i) < a - 1 ? Ink.green : Ink.line).frame(height: 14 + 40 * min(1, Double(i + 1) / max(1, a))) } }.frame(maxHeight: .infinity, alignment: .bottom).accessibilityHidden(true) } }
    struct Effort: View { let n: Int
        var body: some View { HStack(spacing: 8) { ForEach(1...3, id: \.self) { i in Image(systemName: "hand.raised.fingers.spread.fill").font(.system(size: 34)).foregroundStyle(i <= n ? Ink.green : Ink.line) } }.frame(maxHeight: .infinity).accessibilityHidden(true) } }
}

/// How much room it takes, from above and next to a person.
private struct SizePart: View {
    let plant: Plant
    var body: some View {
        let wide = plant.width, tall = plant.height ?? 24, room = plant.spacing
        Part(room.map { "Leave \(Say.inches($0)) between plants" } ?? "It spreads to about \(Say.inches(wide))", note: "Grown, it’s about \(Say.inches(tall)) tall and \(Say.inches(wide)) wide.") {
            HStack(alignment: .bottom, spacing: 12) {
                if plant.indoor { PhotoView(.asset(plant.id)).frame(height: 150).clipShape(.rect(cornerRadius: 18, style: .continuous)) } else { VStack(spacing: 10) {
                    ZStack {
                        Tile("soil", 220).clipShape(.rect(cornerRadius: 18, style: .continuous))
                        GeometryReader { g in
                            let gap = room ?? wide, k = g.size.width / (gap * 2.05), d = min(wide, gap * 1.15) * k
                            ForEach(0..<2, id: \.self) { i in
                                let x = g.size.width / 2 + (Double(i) - 0.5) * gap * k
                                Circle().stroke(.white.opacity(0.75), style: .init(lineWidth: 1.5, dash: [5, 4])).frame(width: gap * k, height: gap * k).position(x: x, y: g.size.height / 2)
                                if let u = Pictures.bundled("top-\(plant.id)") ?? Pictures.bundled("top-seedling") { Image(uiImage: u).resizable().scaledToFit().frame(width: d, height: d).rotationEffect(.degrees(Double(i) * 140)).shadow(color: .black.opacity(0.4), radius: 3, y: 2).position(x: x, y: g.size.height / 2) }
                            }
                        }
                    }.frame(height: 150)
                    Text("From above").font(.read(13, .caption)).foregroundStyle(Ink.sub)
                } }
                VStack(spacing: 10) {
                    GeometryReader { g in
                        let top = max(76, tall * 1.04), k = g.size.height / top
                        HStack(alignment: .bottom, spacing: 10) {
                            Image(systemName: "figure.stand").resizable().scaledToFit().frame(height: 67 * k).foregroundStyle(Ink.faint)
                            Sprig(tall: tall).fill(Ink.green).frame(width: min(40, max(16, plant.width * k)), height: max(10, tall * k))
                        }.frame(width: g.size.width, height: g.size.height, alignment: .bottom)
                    }.frame(width: 104, height: 150)
                    Text("Next to you").font(.read(13, .caption)).foregroundStyle(Ink.sub)
                }
            }.accessibilityHidden(true)
        }
    }
}

/// A plain plant shape: a stem with a pair of leaves for every foot or so.
private struct Sprig: Shape {
    let tall: Double
    func path(in r: CGRect) -> Path {
        var p = Path(); let n = min(6, max(1, Int((tall / 11).rounded()))), step = r.height / (CGFloat(n) + 0.35), leaf = min(step * 1.25, r.width * 0.62)
        p.addRoundedRect(in: .init(x: r.midX - 1.5, y: r.minY + leaf * 0.5, width: 3, height: r.height - leaf * 0.5), cornerSize: .init(width: 1.5, height: 1.5))
        func blade(_ at: CGPoint, _ side: CGFloat, _ l: CGFloat) {
            let tip = CGPoint(x: at.x + side * l * 0.86, y: at.y - l * 0.5)
            p.move(to: at); p.addQuadCurve(to: tip, control: .init(x: at.x + side * l * 0.2, y: at.y - l * 0.75)); p.addQuadCurve(to: at, control: .init(x: at.x + side * l * 0.85, y: at.y + l * 0.12))
        }
        for i in 0..<n { let y = r.maxY - step * (CGFloat(i) + 0.55), l = leaf * (1 - CGFloat(i) * 0.07); blade(.init(x: r.midX, y: y), -1, l); blade(.init(x: r.midX, y: y - step * 0.2), 1, l) }
        p.move(to: .init(x: r.midX, y: r.minY + leaf * 0.75)); p.addQuadCurve(to: .init(x: r.midX, y: r.minY), control: .init(x: r.midX - leaf * 0.36, y: r.minY + leaf * 0.35)); p.addQuadCurve(to: .init(x: r.midX, y: r.minY + leaf * 0.75), control: .init(x: r.midX + leaf * 0.36, y: r.minY + leaf * 0.35))
        return p
    }
}

private struct HowPart: View {
    let plant: Plant
    var body: some View {
        Part("How to \(plant.indoor ? "settle it in" : "plant it")", to: .howTo(plant.id)) {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(plant.how.prefix(3).enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.head(22, .title3)).foregroundStyle(Ink.greenText).frame(width: 20); Text(s.title).font(.med(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) }
                }
                NavigationLink(value: Route.howTo(plant.id)) { Text(plant.how.count > 3 ? "All \(plant.how.count) steps" : "See the steps") }.buttonStyle(TextButton()).accessibilityIdentifier("howTo")
            }
        }
    }
}

private struct ReadyPart: View {
    let plant: Plant, ready: Plant.Ready
    var body: some View {
        let own = Pictures.has("\(plant.id)-ripe")
        Part(own ? "Pick it when it looks like this" : "How you’ll know it’s ready") {
            VStack(alignment: .leading, spacing: 16) {
                if own { PhotoView(.asset("\(plant.id)-ripe")).frame(height: 190).clipShape(.rect(cornerRadius: 22, style: .continuous)) }
                ForEach(ready.signs, id: \.self) { s in Label { Text(s).font(.med(17)).foregroundStyle(Ink.main) } icon: { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.orange) } }
                if let h = ready.how { Text(h).font(.read(16)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
                if let k = ready.keep { Text("To keep it: \(k.small)").font(.read(16)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
            }
        }
    }
}

private struct Friends: View {
    let plant: Plant
    var body: some View {
        if !(plant.goodWith + plant.keepApart).isEmpty {
            Part("Who it likes to grow beside") {
                VStack(spacing: 10) {
                    ForEach(plant.goodWith.filter { Library.shared[$0.id] != nil }, id: \.id) { row($0, true) }
                    ForEach(plant.keepApart.filter { Library.shared[$0.id] != nil }, id: \.id) { row($0, false) }
                }
            }
        }
    }
    private func row(_ f: Plant.Friend, _ good: Bool) -> some View {
        NavigationLink(value: Route.plant(f.id)) { Row(photo: .asset(f.id), "\(good ? "Good with" : "Keep away from") \(Library.shared[f.id]?.many ?? "")", f.why, arrow: false) { Image(systemName: good ? "checkmark.circle.fill" : "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(good ? Ink.green : Ink.orange).accessibilityHidden(true) } }.buttonStyle(Press())
    }
}

private struct Wrong: View {
    let plant: Plant
    var body: some View {
        let a = Library.shared.problems.filter { $0.affects(plant) && Pictures.has("problem-\($0.id)") && !$0.plants.contains("any") }
        if !a.isEmpty {
            Part("What can go wrong", to: .troubles(plant.id)) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(a) { q in
                            NavigationLink(value: Route.problem(q.id, nil)) {
                                VStack(alignment: .leading, spacing: 8) { PhotoView(.asset("problem-\(q.id)")).frame(width: 128, height: 128).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(q.name).font(.semi(15, .subheadline)).foregroundStyle(Ink.main).multilineTextAlignment(.leading) }.frame(width: 128, alignment: .leading)
                            }.buttonStyle(Press())
                        }
                    }.padding(.horizontal, 20)
                }.scrollIndicators(.hidden).padding(.horizontal, -20)
            }
        }
    }
}

private struct More: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    var body: some View {
        VStack(spacing: 14) {
            if !plant.varieties.isEmpty { NavigationLink(value: Route.kinds(plant.id)) { Row(symbol: "square.stack.3d.up", "Kinds to look for", plant.varieties.map(\.name).prefix(3).joined(separator: ", ")) }.buttonStyle(Press()) }
            if let other { NavigationLink(value: Route.compare(plant.id, other)) { Row(symbol: "arrow.left.arrow.right", "Compare with another plant", "Side by side: sun, room, time to food") }.buttonStyle(Press()).accessibilityIdentifier("compare") }
            NavigationLink(value: Route.sources(plant.id)) { Row(symbol: "book.closed", "Where these facts come from", "\(plant.sources.count + (m.climate?.calendar?.sources(for: plant.id).count ?? 0)) sources, mostly state universities") }.buttonStyle(Press())
        }
    }
    private var other: String? { Library.shared.plants.first { $0.kind == plant.kind && $0.id != plant.id && $0.goodFor.contains(plant.goodFor.first ?? "") }?.id ?? Library.shared.plants.first { $0.kind == plant.kind && $0.id != plant.id }?.id }
}

// MARK: How to

/// The steps, big enough to read with dirty hands.
struct HowToView: View {
    @Environment(AppModel.self) private var m
    let plant: Plant
    @State private var done: Set<Int> = []
    var body: some View {
        Page("How to plant") {
            Headline("\(plant.how.count) steps for \(plant.many)", "Tap each one as you finish it.")
            if let d = plant.seedDepth, plant.ways.contains(where: { $0 != .plant }) { Part("Seeds go \(Say.inches(d)) deep", note: plant.spacing.map { "Leave \(Say.inches($0)) between plants." }) { DepthPicture(depth: d, spacing: plant.spacing ?? 12, plant: plant.id) } }
            VStack(spacing: 12) {
                ForEach(Array(plant.how.enumerated()), id: \.offset) { i, s in
                    let on = done.contains(i)
                    Button { withAnimation(.snappy) { if on { done.remove(i) } else { done.insert(i) } } } label: {
                        HStack(alignment: .top, spacing: 16) {
                            ZStack { if on { Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundStyle(Ink.green) } else { Text("\(i + 1)").font(.head(28)).foregroundStyle(Ink.greenText) } }.frame(width: 34)
                            VStack(alignment: .leading, spacing: 5) { Text(s.title).font(.mid(20, .title3)).foregroundStyle(on ? Ink.sub : Ink.main); Text(s.text).font(.read(17)).foregroundStyle(Ink.sub) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }.padding(18).background(on ? Ink.greenSoft : Ink.soft, in: .rect(cornerRadius: 22, style: .continuous))
                    }.buttonStyle(Press()).accessibilityIdentifier("step-\(i + 1)")
                }
            }
            if !plant.mistakes.isEmpty { Part("Easy to get wrong") { VStack(alignment: .leading, spacing: 12) { ForEach(plant.mistakes, id: \.self) { s in Label { Text(s).font(.read(17)).foregroundStyle(Ink.main) } icon: { Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Ink.orange) } } } } }
        } foot: { Button("Add to my garden") { m.panel = .add(plant.id, nil) }.buttonStyle(MainButton()) }
    }
}

/// A slice through the soil, to scale.
struct DepthPicture: View {
    let depth: Double, spacing: Double, plant: String
    var body: some View {
        GeometryReader { g in
            let sky: CGFloat = 58, soil = g.size.height - sky, k = min(soil * 0.62 / max(depth, 0.4), 60), y = sky + max(14, depth * k), n = 4, step = g.size.width / CGFloat(n)
            ZStack(alignment: .topLeading) {
                Tile("soil", 240).frame(height: soil).clipShape(.rect(cornerRadius: 18, style: .continuous)).offset(y: sky)
                ForEach(0..<n, id: \.self) { i in
                    let x = step * (CGFloat(i) + 0.5)
                    Path { p in p.move(to: .init(x: x, y: sky)); p.addLine(to: .init(x: x, y: y)) }.stroke(.white.opacity(0.8), style: .init(lineWidth: 1.5, dash: [3, 3]))
                    Ellipse().fill(Color(hex: 0xF2D9A6)).frame(width: 15, height: 10).position(x: x, y: y)
                }
                Path { p in let a = step * 0.5, b = step * 1.5; p.move(to: .init(x: a, y: 42)); p.addLine(to: .init(x: b, y: 42)); for x in [a, b] { p.move(to: .init(x: x, y: 36)); p.addLine(to: .init(x: x, y: 48)) } }.stroke(Ink.main, lineWidth: 2)
                Text(Say.inches(spacing)).font(.semi(14, .footnote)).foregroundStyle(Ink.main).fixedSize().position(x: step, y: 22)
                Text("\(Say.inches(depth)) deep").font(.system(size: 13, weight: .semibold)).foregroundStyle(.black).padding(.horizontal, 7).padding(.vertical, 3).background(.white, in: .rect(cornerRadius: 6)).fixedSize().position(x: step * 2.5, y: min(g.size.height - 16, y + 26))
            }
        }.frame(height: 190).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityElement().accessibilityLabel("Seeds \(Say.inches(depth)) deep and \(Say.inches(spacing)) apart")
    }
}

// MARK: Smaller pages

struct KindsView: View {
    let plant: Plant
    var body: some View {
        Page("Kinds") {
            Headline("Kinds of \(plant.many) to look for", "Fewer days means food sooner. Handy if your summer is short or you’re starting late.")
            let top = plant.varieties.compactMap(\.days).max() ?? 1
            VStack(alignment: .leading, spacing: 22) {
                ForEach(plant.varieties.sorted { ($0.days ?? 999) < ($1.days ?? 999) }, id: \.name) { v in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) { Text(v.name).font(.semi(18)).foregroundStyle(Ink.main); Spacer(); if let d = v.days { Text("\(d) days").font(.semi(16)).foregroundStyle(Ink.main) } }
                        if let d = v.days { GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Ink.soft); Capsule().fill(Ink.green).frame(width: g.size.width * Double(d) / Double(top)) } }.frame(height: 10).accessibilityHidden(true) }
                        if let s = v.say { Text(s).font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
                    }
                }
            }
        }
    }
}
struct TroublesView: View {
    let plant: Plant
    @State private var all = false
    var body: some View {
        let a = Library.shared.problems.filter { $0.affects(plant) }.sorted { rank($0) < rank($1) }
        Page("What can go wrong") {
            Headline("Things to watch for on \(plant.many)", "Most are easy to handle when you catch them early.")
            VStack(spacing: 14) { ForEach(all ? a : Array(a.prefix(8))) { q in NavigationLink(value: Route.problem(q.id, nil)) { Row(photo: Pictures.has("problem-\(q.id)") ? .asset("problem-\(q.id)") : nil, sign: Pictures.has("problem-\(q.id)") ? nil : q.signs.first, q.name, q.looks.split(separator: ".").first.map { String($0) + "." }) }.buttonStyle(Press()) } }
            if a.count > 8, !all { Button("Show \(a.count - 8) more") { withAnimation(.snappy) { all = true } }.buttonStyle(TextButton()).accessibilityIdentifier("moreTroubles") }
        }
    }
    /// This plant's own troubles first, and the ones with a photo to compare against before the rest.
    private func rank(_ q: Problem) -> Int { (q.plants.contains("any") ? 2 : 0) + (Pictures.has("problem-\(q.id)") ? 0 : 1) }
}
struct SourcesView: View {
    let title: String, sources: [Source]
    var body: some View {
        Page("Sources") {
            Headline(title, "Tap one to read the original page.")
            VStack(alignment: .leading, spacing: 18) {
                ForEach(sources, id: \.self) { s in
                    if let u = URL(string: s.url) { Link(destination: u) { VStack(alignment: .leading, spacing: 3) { Text(s.title).font(.med(17)).foregroundStyle(Ink.main).underline(color: Ink.faint); if let w = s.why { Text("Used for \(w)").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) } }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading) } }
                }
            }
        }
    }
}
struct BrowseView: View {
    @Environment(AppModel.self) private var m
    let kind: Kind
    @State private var pick = "all"
    private let filters = [("all", "All"), ("now", "Good now"), ("easy", "Easy"), ("pot", "Fine in pots"), ("shade", "Less sun"), ("pets", "Pet safe")]
    var body: some View {
        let names = [Kind.vegetable: "Vegetables", .herb: "Herbs", .fruit: "Fruit", .flower: "Flowers", .indoor: "Houseplants"]
        Page(names[kind] ?? "Plants", spacing: 20) {
            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(filters.filter { !(kind == .indoor && ["now", "pot"].contains($0.0)) }, id: \.0) { id, n in Pill(text: n, on: pick == id) { pick = id } } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
            let a = Library.shared.plants.filter { $0.kind == kind && fits($0) }.sorted { $0.name < $1.name }
            if a.isEmpty { VStack(alignment: .leading, spacing: 12) { Text("None of these match right now.").font(.read(17)).foregroundStyle(Ink.sub); Button("Show all") { pick = "all" }.buttonStyle(TextButton()) } }
            Tiles(plants: a)
        }
    }
    private func fits(_ p: Plant) -> Bool {
        switch pick {
        case "now": m.climate.map { p.timing($0, on: m.today).isNow } ?? false
        case "easy": p.difficulty == 1
        case "pot": p.pot?.ok == true
        case "shade": (p.sun?.least ?? 9) <= 4 || p.light?.level.contains("low") == true
        case "pets": p.pets?.safe == true
        default: true
        }
    }
}
/// Plants as tall pictures, two across.
struct Tiles: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dynamicTypeSize) private var type
    let plants: [Plant]
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: type.isAccessibilitySize ? 1 : 2), spacing: 22) {
            ForEach(plants) { p in
                let s = p.indoor ? p.light.map { ("\(Say.capital($0.level)) light", Ink.sub) } : m.timing(p).map { ($0.text, $0.color) }
                NavigationLink(value: Route.plant(p.id)) {
                    VStack(alignment: .leading, spacing: 9) {
                        PhotoView(.asset(p.id)).frame(height: 178).clipShape(.rect(cornerRadius: 22, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) { Text(p.name).font(.semi(17)).foregroundStyle(Ink.main); if let s { Text(s.0).font(.med(14, .footnote)).foregroundStyle(s.1) } }.multilineTextAlignment(.leading)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(Press())
            }
        }
    }
}
struct FoodView: View {
    @Environment(AppModel.self) private var m
    let food: Food
    var body: some View {
        let ps = food.plants.compactMap { Library.shared[$0] }
        Page(food.name) {
            Headline(food.name, food.say)
            Tiles(plants: ps)
        } foot: { Button("Plan these for my garden") { m.panel = .planFood(food.id) }.buttonStyle(MainButton()) }
    }
}
struct CompareView: View {
    @Environment(AppModel.self) private var m
    let a: String
    @State var b: String
    @State private var choosing = false
    var body: some View {
        if let p = Library.shared[a], let q = Library.shared[b] {
            Page("Compare") {
                Headline(verdict(p, q))
                HStack(alignment: .top, spacing: 14) { head(p, nil); head(q) { choosing = true } }
                VStack(spacing: 24) {
                    if p.sun != nil || q.sun != nil { duel("Hours of sun", p.sun?.best, q.sun?.best, Ink.orange) { "\(Say.number($0)) hours" } }
                    if p.days != nil || q.days != nil { duel("Time to food", p.days.map { Double($0[0]) }, q.days.map { Double($0[0]) }, Ink.green) { Say.span(Int($0)) } }
                    duel("Room each one takes", p.spacing ?? p.spread, q.spacing ?? q.spread, Ink.main) { Say.inches($0) }
                    duel("How tall", p.height, q.height, Ink.main) { Say.inches($0) }
                    if p.water?.inchesHigh != nil || q.water?.inchesHigh != nil { duel("Water a week", p.water?.inchesHigh, q.water?.inchesHigh, Ink.blue) { Say.inches($0) } }
                    if p.yield != nil, q.yield != nil { duel("Food from one plant", pounds(p), pounds(q), Ink.orange) { Say.pounds($0) } }
                }
            }
            .sheet(isPresented: $choosing) { PlantPicker(title: "Compare with") { b = $0; choosing = false } }
        }
    }
    private func pounds(_ p: Plant) -> Double? { p.yield.map { $0.per == "plant" ? $0.pounds : $0.pounds * (p.spacing ?? 12) / 12 } }
    private func verdict(_ p: Plant, _ q: Plant) -> String {
        if let a = p.days?[0], let b = q.days?[0], abs(a - b) >= 14 { let f = a < b ? p : q; return "\(Say.capital(f.many)) feed you \(Say.span(abs(a - b))) sooner" }
        if p.difficulty != q.difficulty { return "\(Say.capital((p.difficulty < q.difficulty ? p : q).many)) are easier" }
        return "They ask about the same of you"
    }
    private func head(_ p: Plant, _ change: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PhotoView(.asset(p.id)).frame(height: 150).clipShape(.rect(cornerRadius: 22, style: .continuous))
            Text(p.name).font(.semi(18)).foregroundStyle(Ink.main)
            if let change { Button("Change", action: change).buttonStyle(TextButton()).padding(.vertical, -10) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    /// Two bars growing out from the middle.
    private func duel(_ t: String, _ x: Double?, _ y: Double?, _ c: Color, _ say: @escaping (Double) -> String) -> some View {
        let top = max(x ?? 0, y ?? 0, 0.01)
        return VStack(spacing: 8) {
            HStack { Text(x.map(say) ?? "Not known").font(.semi(16)); Spacer(); Text(t).font(.read(14, .footnote)).foregroundStyle(Ink.sub); Spacer(); Text(y.map(say) ?? "Not known").font(.semi(16)) }.foregroundStyle(Ink.main)
            GeometryReader { g in let w = g.size.width / 2 - 2
                HStack(spacing: 4) {
                    ZStack(alignment: .trailing) { Capsule().fill(Ink.soft); Capsule().fill(c).frame(width: max(6, w * (x ?? 0) / top)) }
                    ZStack(alignment: .leading) { Capsule().fill(Ink.soft); Capsule().fill(c).frame(width: max(6, w * (y ?? 0) / top)) }
                } }.frame(height: 14).accessibilityHidden(true)
        }.accessibilityElement(children: .combine)
    }
}
/// Choose one plant.
struct PlantPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var m
    let title: String
    let done: (String) -> Void
    @State private var text = ""
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 6) {
                    let a = text.isEmpty ? Library.shared.plants.sorted { $0.name < $1.name } : Library.shared.search(text)
                    ForEach(a) { p in Button { done(p.id) } label: { Row(photo: .asset(p.id), p.name, p.indoor ? "Houseplant" : m.timing(p)?.text, arrow: false) }.buttonStyle(Press()).accessibilityIdentifier("pick-\(p.id)") }
                    if a.isEmpty { Text("We don’t know that one yet.").font(.read(17)).foregroundStyle(Ink.sub).padding(.top, 30) }
                }.padding(.horizontal, 20).padding(.bottom, 24)
            }
            .background(Ink.page).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Find a plant")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
    }
}
