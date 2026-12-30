import SwiftUI
import GardenKit

/// What is this? What's wrong? Read this packet. Answer my question.
struct HelpTab: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dynamicTypeSize) private var type
    @State private var text = ""
    @FocusState private var typing: Bool
    var body: some View {
        ScrollViewReader { r in
            PageScroll {
                VStack(alignment: .leading, spacing: 30) {
                    if m.chat.isEmpty {
                        Headline("What do you need a hand with?")
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: type.isAccessibilitySize ? 1 : 2), spacing: 20) {
                            tile("A plant looks sick", "Find the cause and what to do", "problem-septoria", "wrong") { m.panel = .whatsWrong(nil) }
                            tile("What plant is this?", "Name it from a photo", "monstera", "identify") { m.panel = .identify }
                            tile("Read a seed packet", "We’ll fill in the details", "seedtray", "packet") { m.panel = .packet }
                            tile("I’m going away", "Keep it alive while you’re gone", "watering", "trip") { m.panel = .trip }
                        }
                        Part("People often ask") {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Ask.ideas, id: \.self) { q in Button { send(q) } label: { Row(q, nil) }.buttonStyle(Press()).accessibilityIdentifier("ask-\(q)"); if q != Ask.ideas.last { Rule() } }
                            }
                        }
                    } else {
                        ForEach(m.chat) { s in SaidView(said: s).id(s.id) }
                        Button("Start over") { withAnimation { m.chat = [] } }.buttonStyle(TextButton())
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 24)
            }
            .onChange(of: m.chat.count) { withAnimation { r.scrollTo(m.chat.last?.id, anchor: .top) } }
        }
        .background(Ink.page).navigationTitle("Help").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 8) {
                TextField("Ask about your garden", text: $text, axis: .vertical).font(.read(17)).lineLimit(1...4).focused($typing).submitLabel(.send).onSubmit { send(text) }.padding(.horizontal, 18).padding(.vertical, 13).background(Ink.soft, in: .rect(cornerRadius: 24, style: .continuous)).accessibilityIdentifier("askField")
                    .onChange(of: text) { _, t in if t.hasSuffix("\n") { send(t) } }
                if !text.isEmpty { Button { send(text) } label: { Image(systemName: "arrow.up").font(.system(size: 18, weight: .bold)).foregroundStyle(Ink.onGreen).frame(width: 46, height: 46).background(Ink.greenFill, in: .circle) }.accessibilityLabel("Send").accessibilityIdentifier("send") }
            }.padding(.horizontal, 20).padding(.vertical, 10).background(Ink.page)
        }
    }
    private func tile(_ t: String, _ s: String, _ p: String, _ id: String, _ f: @escaping () -> Void) -> some View {
        Button(action: f) {
            VStack(alignment: .leading, spacing: 10) {
                PhotoView(.asset(p)).frame(height: 132).clipShape(.rect(cornerRadius: 22, style: .continuous))
                VStack(alignment: .leading, spacing: 2) { Text(t).font(.semi(17)).foregroundStyle(Ink.main); Text(s).font(.read(14, .footnote)).foregroundStyle(Ink.sub) }.multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.buttonStyle(Press()).accessibilityIdentifier("help-\(id)")
    }
    private func send(_ q: String) {
        let q = q.trimmingCharacters(in: .whitespacesAndNewlines); guard !q.isEmpty else { return }; text = ""; typing = false
        var a = Ask.answer(q, m.garden, m.weather, on: m.today); let i = Said(question: q, photo: nil, answer: a.known ? a : nil); m.chat.append(i)
        guard !a.known else { return }
        Task {
            // On phones that can, let the phone work out what was meant. The answer still comes from checked facts.
            if let (t, p) = await QuestionReader.read(q) { let b = Ask.answer(t, p, q, m.garden, m.weather, on: m.today); if b.known { a = b } }
            if let k = m.chat.firstIndex(where: { $0.id == i.id }) { m.chat[k].answer = a }
        }
    }
}

struct SaidView: View {
    @Environment(AppModel.self) private var m
    let said: Said
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(said.question).font(.med(17)).foregroundStyle(Ink.main).padding(.horizontal, 16).padding(.vertical, 11).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)).frame(maxWidth: .infinity, alignment: .trailing)
            if let a = said.answer {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) { Text(a.text).font(.mid(22, .title3)).foregroundStyle(Ink.main).accessibilityIdentifier("answer"); if let t = a.more { Text(t).font(.read(16)).foregroundStyle(Ink.sub) } }.fixedSize(horizontal: false, vertical: true)
                    shown(a.show)
                    if let act = a.act, let n = a.actName { Button(n) { go(act) }.buttonStyle(MainButton()).accessibilityIdentifier("answerGo") }
                    if let s = a.sources.first, let u = URL(string: s.url) { Link(destination: u) { Text("From \(s.title)").font(.read(14, .footnote)).foregroundStyle(Ink.sub).underline().multilineTextAlignment(.leading) } }
                }
            } else { ProgressView().frame(minHeight: 44) }
        }
    }
    @ViewBuilder private func shown(_ s: Answer.Show) -> some View {
        if let c = m.climate {
            switch s {
            case .plant(let i): if let p = Library.shared[i] { NavigationLink(value: Route.plant(i)) { PhotoView(.asset(i)).frame(height: 190).clipShape(.rect(cornerRadius: 22, style: .continuous)).overlay(alignment: .bottomTrailing) { EmptyView() } }.buttonStyle(Press()).accessibilityLabel("Open \(p.name)") }
            case .window(let i): if let p = Library.shared[i] { NavigationLink(value: Route.plant(i)) { HStack(spacing: 14) { PhotoView(.asset(i)).frame(width: 84, height: 84).clipShape(.rect(cornerRadius: 18, style: .continuous)); Text("Open \(p.name.lowercased())").font(.semi(17)).foregroundStyle(Ink.greenText); Spacer() } }.buttonStyle(Press()); PlantYear(plant: p, climate: c, year: m.today.year, today: m.today) }
            case .water(let i): if let x = m.garden.space(i), let k = Water.check(x, m.garden, m.weather, on: m.today) { WaterGauge(had: k.had, coming: k.coming, need: k.need) }
            case .frost: if let p = m.garden.place { SeasonBand(climate: c, lat: p.lat, today: m.today); Key(("No frost", Ink.green), ("Can freeze", Ink.blue), ("Today", Ink.main)) }
            case .forecast: if let w = m.weather { WeekTemps(days: w.days.filter { $0.day >= m.today && $0.day <= m.today + 6 }, today: m.today).frame(height: 190) }
            case .problem(let i): NavigationLink(value: Route.problem(i, nil)) { Row(photo: .asset("problem-\(i)"), Library.shared.problem(i)?.name ?? "") }.buttonStyle(Press())
            case .jobs: VStack(spacing: 14) { ForEach(m.jobs.prefix(4)) { JobRow(job: $0, canTick: false) } }
            case .compare(let a, let b): HStack(spacing: 12) { ForEach([a, b], id: \.self) { i in NavigationLink(value: Route.plant(i)) { VStack(alignment: .leading, spacing: 8) { PhotoView(.asset(i)).frame(height: 130).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(Library.shared[i]?.name ?? "").font(.semi(16)).foregroundStyle(Ink.main) } }.buttonStyle(Press()) } }
            case .none: EmptyView()
            }
        }
    }
    private func go(_ a: Answer.Act) {
        switch a {
        case .openPlant(let i): m.go(.plant(i))
        case .add(let i): m.panel = .add(i, nil)
        case .log(let i, let lb, let n): m.change { g in let p = g.growing.first { $0.plantID == i }; g.entries.append(GardenKit.Entry(day: m.today, kind: .picked, plantingID: p?.id, spaceID: p?.spaceID, plantID: i, amount: lb, pieces: n)) }; m.say("Added to your harvest.")
        case .watered(let s): if let s { m.panel = .water(s) } else if let s = m.garden.here.first { m.panel = .water(s.id) }
        case .whatsWrong(let i): m.panel = .whatsWrong(m.garden.growing.first { $0.plantID == i }?.id)
        case .trip: m.panel = .trip
        case .planNow: m.tab = .explore
        case .missed(let i): m.go(.missed(i))
        case .soil: m.go(.calculator)
        }
    }
}

// MARK: What's wrong

struct WrongDraft { var planting: UUID?, plant: String?, photo: String?, signs: Set<String> = [], places: Set<String> = [], step = 0 }
/// Lets a picture or a test start part way through a flow.
enum Drafts { static var wrong: WrongDraft?, facts: PacketFacts?, plan: [String]?, planStep = 0, begin: StartDraft?, place: Place?, shift = 0.0, trip: Trip? }

struct WhatsWrongFlow: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var d: WrongDraft
    @State private var other = false
    @State private var shown = 0
    @State private var more = false
    init(planting: UUID?) { var x = Drafts.wrong ?? WrongDraft(); if let planting { x.planting = planting; x.step = max(1, x.step) }; _d = State(initialValue: x) }
    private var plant: Plant? { d.plant.flatMap { Library.shared[$0] } ?? m.garden.planting(d.planting)?.plant }
    var body: some View {
        SheetFrame("Step \(min(5, d.step + 1)) of 5") {
            switch d.step {
            case 0: which
            case 1: photo
            case 2: signs
            case 3: places
            default: result
            }
        } foot: {
            switch d.step {
            case 0: EmptyView()
            case 1: Button(d.photo == nil ? "Skip the photo" : "Next") { d.step = 2 }.buttonStyle(MainButton()).accessibilityIdentifier("next")
            case 2: Button("Next") { d.step = 3 }.buttonStyle(MainButton()).disabled(d.signs.isEmpty).accessibilityIdentifier("next")
            case 3: Button(d.places.isEmpty ? "I’m not sure" : "Show what it could be") { d.step = 4 }.buttonStyle(MainButton()).accessibilityIdentifier("next")
            default: finish
            }
            if d.step > 0, !(d.step == 1 && d.planting != nil && Drafts.wrong == nil) { Button("Back") { d.step -= 1; shown = 0 }.buttonStyle(TextButton()).frame(minHeight: 36).accessibilityIdentifier("back") }
        }
        .animation(.snappy, value: d.step).interactiveDismissDisabled(!d.signs.isEmpty)
        .sheet(isPresented: $other) { PlantPicker(title: "Which plant?") { d.plant = $0; d.planting = nil; other = false; d.step = 1 } }
    }
    private var which: some View {
        VStack(alignment: .leading, spacing: 18) {
            Headline("Which plant looks sick?")
            VStack(spacing: 14) {
                ForEach(m.garden.growing) { p in Button { d.planting = p.id; d.plant = nil; d.step = 1 } label: { Row(photo: m.garden.picture(p, on: m.today), p.title, m.space(p)) }.buttonStyle(Press()).accessibilityIdentifier("which-\(p.plantID)") }
                Button { other = true } label: { Row(symbol: "magnifyingglass", "Another plant", "One that isn’t in your garden") }.buttonStyle(Press()).accessibilityIdentifier("which-other")
            }
        }
    }
    private var photo: some View {
        VStack(alignment: .leading, spacing: 22) {
            Headline("Add a photo of the trouble", "You’ll hold it up against ours, and next week you can see if it’s better.")
            PhotoPick(name: $d.photo, height: 300)
            VStack(alignment: .leading, spacing: 10) { ForEach(["Get close to one bad leaf", "Use daylight, not flash", "Check under the leaf too"], id: \.self) { t in Label { Text(t).font(.read(16)).foregroundStyle(Ink.main) } icon: { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.green) } } }
        }
    }
    private var signs: some View {
        VStack(alignment: .leading, spacing: 20) {
            Headline("What do you see on your \(plant?.many ?? "plant")?", "Pick everything that fits.")
            let all = plant.map { Sign.likely(on: $0) } ?? Sign.all, top = all.prefix(8), list = more ? all : all.filter { s in top.contains(s) || d.signs.contains(s.id) }
            Grid2 { ForEach(list) { s in SignTile(sign: s, on: d.signs.contains(s.id)) { if d.signs.remove(s.id) == nil { d.signs.insert(s.id) } } } }
            if !more, all.count > 8 { Button("Something else") { withAnimation(.snappy) { more = true } }.buttonStyle(TextButton()).accessibilityIdentifier("moreSigns") }
        }
    }
    private var places: some View {
        VStack(alignment: .leading, spacing: 20) {
            Headline("Where is it worst?", "This helps tell look-alikes apart.")
            VStack(spacing: 10) { ForEach(Whereabouts.all) { w in Choice(w.name, on: d.places.contains(w.id)) { if d.places.remove(w.id) == nil { d.places.insert(w.id) } }.accessibilityIdentifier("where-\(w.id)") } }
        }
    }
    private var guesses: [Guess] {
        guard let p = plant else { return [] }
        let c = m.garden.planting(d.planting).map { Diagnosis.conditions($0, m.garden, m.weather, on: m.today) } ?? []
        return Diagnosis.rank(p, signs: d.signs, places: d.places, conditions: c)
    }
    @ViewBuilder private var result: some View {
        let a = guesses
        if a.isEmpty {
            Headline("We don’t recognize this one", "Nothing we know fits what you saw. Your county extension office can look at a photo, usually for free.")
            Button("Change what I saw") { d.step = 2 }.buttonStyle(SoftButton())
        } else {
            let g = a[min(shown, a.count - 1)], q = g.problem
            VStack(alignment: .leading, spacing: 8) {
                Stamp(shown > 0 ? "It could also be" : g.sure == .could ? "One possibility" : "Most likely", Ink.orangeText)
                Headline(q.name, q.looks)
            }
            Side(mine: d.photo, theirs: Pictures.has("problem-\(q.id)") ? "problem-\(q.id)" : nil)
            Sure(sure: shown > 0 ? .could : g.sure, reasons: g.reasons)
            if let t = q.tellApart { Part("Check it’s this one") { Text(t).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
            Part("What to do today") { Numbered(lines: q.doNow) }
            if a.count > 1 {
                Part("Doesn’t look like it? It could be") {
                    VStack(spacing: 14) { ForEach(Array(a.enumerated()).filter { $0.offset != shown }.prefix(4), id: \.element.id) { i, x in Button { withAnimation(.snappy) { shown = i } } label: { Row(photo: Pictures.has("problem-\(x.id)") ? .asset("problem-\(x.id)") : nil, sign: Pictures.has("problem-\(x.id)") ? nil : x.problem.signs.first, x.problem.name, x.problem.looks.split(separator: ".").first.map { "\($0)." }) }.buttonStyle(Press()).accessibilityIdentifier("guess-\(i)") } }
                }
            }
            Text("This compares what you picked with known problems. It can be wrong. If the plant matters a lot to you, ask your county extension office before you treat it.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true)
        }
    }
    @ViewBuilder private var finish: some View {
        let a = guesses
        if let id = d.planting, !a.isEmpty {
            let q = a[min(shown, a.count - 1)].problem
            Button("This is it, help me watch it") {
                m.change { g in
                    var t = GardenKit.Trouble(plantingID: id, problemID: q.id, signs: Array(d.signs).sorted(), started: m.today, photo: d.photo, next: m.today + q.checkAgainDays); t.closed = nil; g.troubles.append(t)
                    g.entries.append(GardenKit.Entry(day: m.today, kind: .problem, plantingID: id, spaceID: g.planting(id)?.spaceID, plantID: g.planting(id)?.plantID, text: q.name, photo: nil))
                }
                m.panel = nil; if let t = m.garden.troubles.last { m.go(.recovery(t.id)) }; m.say("We’ll ask how it looks \(Say.near(m.today + q.checkAgainDays, from: m.today)).")
            }.buttonStyle(MainButton()).accessibilityIdentifier("watch")
        } else { Button("Done") { dismiss() }.buttonStyle(MainButton()) }
    }
}
struct Grid2<C: View>: View {
    @Environment(\.dynamicTypeSize) private var type
    @ViewBuilder var content: C
    var body: some View { LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: type.isAccessibilitySize ? 1 : 2), spacing: 10) { content } }
}
struct SignTile: View {
    let sign: Sign, on: Bool, tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                SignMark(id: sign.id).frame(width: 40, height: 40)
                Text(sign.name).font(.semi(16)).foregroundStyle(Ink.main).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }.padding(12).frame(maxWidth: .infinity, minHeight: 72).background(on ? Ink.greenSoft : Ink.soft, in: .rect(cornerRadius: 18, style: .continuous)).overlay { if on { RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Ink.green, lineWidth: 2) } }
        }.buttonStyle(Press()).accessibilityAddTraits(on ? .isSelected : []).accessibilityIdentifier("sign-\(sign.id)")
    }
}
/// A little drawing of each sign on a leaf, so nobody has to know the word.
struct SignMark: View {
    let id: String
    var body: some View {
        Canvas { c, s in
            let w = s.width, h = s.height
            func leaf(_ k: Color) { var p = Path(); p.move(to: .init(x: w * 0.5, y: h * 0.02)); p.addCurve(to: .init(x: w * 0.5, y: h * 0.98), control1: .init(x: w * 1.12, y: h * 0.26), control2: .init(x: w * 0.98, y: h * 0.82)); p.addCurve(to: .init(x: w * 0.5, y: h * 0.02), control1: .init(x: w * 0.02, y: h * 0.82), control2: .init(x: -w * 0.12, y: h * 0.26)); c.fill(p, with: .color(k)); var v = Path(); v.move(to: .init(x: w * 0.5, y: h * 0.14)); v.addLine(to: .init(x: w * 0.5, y: h * 0.98)); c.stroke(v, with: .color(.white.opacity(0.65)), lineWidth: 1.6) }
            func dot(_ x: Double, _ y: Double, _ r: Double, _ k: Color) { c.fill(Path(ellipseIn: .init(x: w * x - w * r, y: h * y - h * r, width: w * r * 2, height: h * r * 2)), with: .color(k)) }
            func fruit(_ k: Color) { dot(0.5, 0.56, 0.4, k); var p = Path(); p.move(to: .init(x: w * 0.5, y: h * 0.2)); p.addLine(to: .init(x: w * 0.56, y: h * 0.02)); c.stroke(p, with: .color(green), style: .init(lineWidth: 3, lineCap: .round)) }
            func stem(_ bend: Double, _ k: Color) { var p = Path(); p.move(to: .init(x: w * 0.5, y: h)); p.addQuadCurve(to: .init(x: w * (0.5 + bend), y: h * (0.12 + abs(bend) * 0.9)), control: .init(x: w * 0.5, y: h * 0.1)); c.stroke(p, with: .color(k), style: .init(lineWidth: 3.5, lineCap: .round)) }
            let green = Color(hex: 0x2FA24F), brown = Color(hex: 0x7A4A22), yellow = Color(hex: 0xF0C02B), red = Color(hex: 0xE2502B)
            switch id {
            case "spots": leaf(green); for (x, y) in [(0.34, 0.36), (0.66, 0.3), (0.62, 0.58), (0.36, 0.66), (0.52, 0.8)] { dot(x, y, 0.075, brown) }
            case "yellow": leaf(yellow)
            case "brown": leaf(brown)
            case "pale": leaf(Color(hex: 0xB9D9A4))
            case "purple": leaf(Color(hex: 0x7B4B94))
            case "holes": leaf(green); c.blendMode = .destinationOut; for (x, y, r) in [(0.33, 0.4, 0.11), (0.68, 0.36, 0.09), (0.62, 0.66, 0.13)] { dot(x, y, r, .black) }
            case "powder": leaf(green); for (x, y, r) in [(0.36, 0.34, 0.13), (0.64, 0.44, 0.15), (0.4, 0.68, 0.14)] { dot(x, y, r, .white.opacity(0.92)) }
            case "bugs": leaf(green); for (x, y, r) in [(0.4, 0.34, 0.075), (0.6, 0.66, 0.085)] {
                var p = Path(); for t in [-0.5, 0.0, 0.5] { p.move(to: .init(x: w * (x - r * 1.7), y: h * (y + r * t * 1.6))); p.addLine(to: .init(x: w * (x + r * 1.7), y: h * (y + r * t * 1.6))) }
                c.stroke(p, with: .color(.black), lineWidth: 1.2); dot(x, y, r, .black); dot(x, y - r * 1.1, r * 0.55, .black) }
            case "webs": leaf(green); var p = Path(); let o = CGPoint(x: w * 0.5, y: h * 0.5)
                for i in 0..<8 { let a = Double(i) * .pi / 4 + 0.2; p.move(to: o); p.addLine(to: .init(x: o.x + w * 0.44 * cos(a), y: o.y + h * 0.44 * sin(a))) }
                for r in [0.16, 0.29, 0.42] { for i in 0...8 { let a = Double(i) * .pi / 4 + 0.2, q = CGPoint(x: o.x + w * r * cos(a), y: o.y + h * r * sin(a)); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } } }
                c.stroke(p, with: .color(.white.opacity(0.9)), lineWidth: 1.1)
            case "sticky": leaf(green); var p = Path(); p.move(to: .init(x: w * 0.56, y: h * 0.3)); p.addQuadCurve(to: .init(x: w * 0.56, y: h * 0.78), control: .init(x: w * 0.84, y: h * 0.74)); p.addQuadCurve(to: .init(x: w * 0.56, y: h * 0.3), control: .init(x: w * 0.28, y: h * 0.74)); c.fill(p, with: .color(Color(hex: 0x8FC8FF)))
            case "curling": var p = Path(); p.addArc(center: .init(x: w * 0.5, y: h * 0.5), radius: w * 0.36, startAngle: .degrees(-60), endAngle: .degrees(230), clockwise: false); p.addArc(center: .init(x: w * 0.44, y: h * 0.42), radius: w * 0.16, startAngle: .degrees(230), endAngle: .degrees(0), clockwise: true); c.stroke(p, with: .color(green), style: .init(lineWidth: 8, lineCap: .round))
            case "wilting": stem(0.34, green); c.translateBy(x: w * 0.56, y: h * 0.42); c.scaleBy(x: 0.42, y: 0.55); leaf(green)
            case "dropping": stem(0, green); dot(0.3, 0.9, 0.1, yellow); dot(0.72, 0.94, 0.09, yellow); dot(0.72, 0.62, 0.08, yellow)
            case "slow": var p = Path(); p.addRect(.init(x: w * 0.1, y: h * 0.82, width: w * 0.8, height: h * 0.14)); c.fill(p, with: .color(brown)); c.translateBy(x: w * 0.34, y: h * 0.46); c.scaleBy(x: 0.32, y: 0.36); leaf(green)
            case "leggy": stem(0.05, green); dot(0.38, 0.14, 0.12, green); dot(0.68, 0.12, 0.12, green)
            case "fruitSpots": fruit(red); dot(0.38, 0.5, 0.09, brown); dot(0.6, 0.68, 0.11, brown)
            case "fruitSplit": fruit(red); var p = Path(); p.move(to: .init(x: w * 0.5, y: h * 0.24)); p.addLine(to: .init(x: w * 0.44, y: h * 0.46)); p.addLine(to: .init(x: w * 0.56, y: h * 0.6)); p.addLine(to: .init(x: w * 0.48, y: h * 0.84)); c.stroke(p, with: .color(Color(hex: 0x5A1408)), lineWidth: 3)
            case "noFruit", "noFlowers": stem(0, green); let k = id == "noFruit" ? red : Color(hex: 0xFF8A00); var p = Path(); p.addEllipse(in: .init(x: w * 0.24, y: h * 0.06, width: w * 0.52, height: h * 0.52)); c.stroke(p, with: .color(k), style: .init(lineWidth: 2.5, dash: [4, 4]))
            case "rot": fruit(Color(hex: 0x8A5A2E)); dot(0.42, 0.66, 0.16, Color(hex: 0x4A2C14))
            default: leaf(green)
            }
        }.compositingGroup().accessibilityHidden(true)
    }
}
/// Yours next to a known case.
struct Side: View {
    let mine: String?, theirs: String?
    var body: some View {
        if mine != nil || theirs != nil {
            HStack(alignment: .top, spacing: 10) {
                if let mine { one(Picture(mine), "Yours") }
                if let theirs { one(.asset(theirs), mine == nil ? "It looks like this" : "What it looks like") }
            }
        }
    }
    private func one(_ p: Picture, _ t: String) -> some View { VStack(alignment: .leading, spacing: 8) { PhotoView(p, showCredit: false).frame(height: mine != nil && theirs != nil ? 210 : 250).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(t).font(.med(15, .subheadline)).foregroundStyle(Ink.sub) } }
}
struct Sure: View {
    let sure: Guess.Sure, reasons: [String]
    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            HStack(alignment: .bottom, spacing: 4) { ForEach(0..<3, id: \.self) { i in RoundedRectangle(cornerRadius: 3).fill(i <= sure.rawValue ? Ink.orange : Ink.faint).frame(width: 11, height: CGFloat(14 + i * 11)) } }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(sure == .veryLikely ? "A strong match" : sure == .likely ? "A good match, not certain" : "Possible, look closely").font(.semi(17)).foregroundStyle(Ink.main)
                if !reasons.isEmpty { Text("\(reasons.enumerated().map { $0.offset == 0 ? $0.element : $0.element.small }.joined(separator: " and ")), which it likes.").font(.read(15, .subheadline)).foregroundStyle(Ink.sub) }
            }.fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.padding(16).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous))
    }
}
struct Numbered: View {
    let lines: [String]
    var body: some View { VStack(alignment: .leading, spacing: 14) { ForEach(Array(lines.enumerated()), id: \.offset) { i, s in HStack(alignment: .firstTextBaseline, spacing: 14) { Text("\(i + 1)").font(.head(22, .title3)).foregroundStyle(Ink.greenText).frame(width: 20); Text(s).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } } } }
}

/// One known problem, start to finish.
struct ProblemView: View {
    @Environment(AppModel.self) private var m
    let problem: Problem
    var body: some View {
        let has = Pictures.has("problem-\(problem.id)")
        if has { PhotoPage(.asset("problem-\(problem.id)"), height: 360) { inside } foot: { foot } } else { Page(problem.name) { inside } foot: { foot } }
    }
    @ViewBuilder private var inside: some View {
        Headline(problem.name, problem.looks)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) { HStack(spacing: 4) { ForEach(1...3, id: \.self) { i in Capsule().fill(i <= problem.serious ? Ink.orange : Ink.faint).frame(height: 8) } }; Text(["", "Mild", "Deal with it soon", "Act today"][min(3, max(1, problem.serious))]).font(.semi(16)).foregroundStyle(Ink.main) }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous))
            VStack(alignment: .leading, spacing: 8) { HStack(spacing: 5) { ForEach(0..<4, id: \.self) { i in Circle().fill(i == 0 ? Ink.orange : problem.spreads ? Ink.orange.opacity(0.75 - Double(i) * 0.18) : Ink.faint).frame(width: 8, height: 8) } }.frame(height: 8); Text(problem.spreads ? "Can spread" : "Stays on this plant").font(.semi(16)).foregroundStyle(Ink.main) }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous))
        }.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        if let t = problem.tellApart { Part("How to be sure") { Text(t).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
        Part("What to do today") { Numbered(lines: problem.doNow) }
        if !problem.dont.isEmpty { Part("What not to do") { VStack(alignment: .leading, spacing: 12) { ForEach(problem.dont, id: \.self) { s in Label { Text(s).font(.read(17)).foregroundStyle(Ink.main) } icon: { Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Ink.orange) } } } } }
        if let w = problem.watch { Part("Then look again in \(Say.span(problem.checkAgainDays))") { Text(w).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
        if let h = problem.getHelp { Part("When to get help") { VStack(alignment: .leading, spacing: 10) { Text(h).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true); Link("Find your county extension office", destination: URL(string: "https://extension.org/find-cooperative-extension-in-your-state/")!).font(.semi(16)).foregroundStyle(Ink.greenText) } } }
        VStack(alignment: .leading, spacing: 10) { Text("Garden books call it \(problem.proper.small).").font(.read(15, .subheadline)).foregroundStyle(Ink.sub); ForEach(problem.sources.prefix(3), id: \.self) { s in if let u = URL(string: s.url) { Link(destination: u) { Text(s.title).font(.read(15, .subheadline)).foregroundStyle(Ink.sub).underline().multilineTextAlignment(.leading) } } } }
    }
    @ViewBuilder private var foot: some View { Button("Check one of my plants") { m.panel = .whatsWrong(nil) }.buttonStyle(MainButton()) }
}

/// Is it getting better? Two photos and one question.
struct RecoveryView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var ask = false
    var body: some View {
        if let t = m.garden.troubles.first(where: { $0.id == id }), let p = m.garden.planting(t.plantingID) {
            let q = t.problemID.flatMap { Library.shared.problem($0) }, last = t.checks.last { $0.feel != nil }
            Page("Watching your \(p.plant?.one ?? "plant")") {
                Headline(title(t, last, p), "\(q?.name ?? "A problem"), first seen \(Say.ago(t.started, from: m.today)).")
                let photos = t.checks.filter { $0.photo != nil }
                if let a = photos.first { HStack(alignment: .top, spacing: 10) { one(a); if photos.count > 1, let b = photos.last { one(b) } else if t.closed == nil { Button { m.panel = .check(id) } label: { VStack(spacing: 10) { Image(systemName: "camera.fill").font(.system(size: 26)).foregroundStyle(Ink.greenText); Text("Add today’s photo").font(.semi(15, .subheadline)).foregroundStyle(Ink.main) }.frame(maxWidth: .infinity).frame(height: 220).background(Ink.soft, in: .rect(cornerRadius: 20, style: .continuous)) }.buttonStyle(Press()) } } }
                if t.checks.count > 1 { Part("How it’s gone") { Path_(checks: t.checks) } }
                if let q {
                    Part("Your steps", note: "Tick them off as you do them.") { VStack(spacing: 10) { ForEach(Array(q.doNow.enumerated()), id: \.offset) { i, s in Choice(s, on: t.done.contains(i)) { m.change { g in if let k = g.troubles.firstIndex(where: { $0.id == id }) { if g.troubles[k].done.remove(i) == nil { g.troubles[k].done.insert(i) } } } } } } }
                    if let w = q.watch { Part("What better looks like") { Text(w).font(.read(17)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) } }
                    NavigationLink(value: Route.problem(q.id, p.id)) { Row(photo: Pictures.has("problem-\(q.id)") ? .asset("problem-\(q.id)") : nil, sign: Pictures.has("problem-\(q.id)") ? nil : q.signs.first, "About \(q.name.small)", "What it is and when to get help") }.buttonStyle(Press())
                }
            } foot: {
                if t.closed == nil { Button("Check it now") { m.panel = .check(id) }.buttonStyle(MainButton()).accessibilityIdentifier("checkNow"); Button("Stop watching it") { ask = true }.buttonStyle(TextButton()) }
            }
            .confirmationDialog("Stop watching?", isPresented: $ask, titleVisibility: .visible) { Button("It’s better") { close(.better) }; Button("It didn’t make it") { m.panel = .end(p.id) }; Button("Just stop asking") { close(nil) } }
        } else { Gone() }
    }
    private func close(_ f: Check.Feel?) { m.change { g in if let k = g.troubles.firstIndex(where: { $0.id == id }) { g.troubles[k].closed = m.today; g.troubles[k].next = nil; if let f { g.troubles[k].checks.append(Check(day: m.today, feel: f, photo: nil)) } } }; m.say(f == .better ? "Good news. Well done." : "OK, we’ll stop asking.") }
    private func title(_ t: GardenKit.Trouble, _ last: Check?, _ p: Planting) -> String {
        if t.closed != nil { return last?.feel == .better ? "It got better" : "You stopped watching this" }
        switch last?.feel { case .better: return "It’s getting better"; case .same: return "No change yet"; case .worse: return "It’s getting worse"; case nil: return (t.next ?? m.today) <= m.today ? "Time for another look" : "Next look \(Say.near(t.next!, from: m.today))" }
    }
    private func one(_ c: Check) -> some View { VStack(alignment: .leading, spacing: 8) { PhotoView(Picture(c.photo)).frame(height: 220).clipShape(.rect(cornerRadius: 20, style: .continuous)); Text(Say.short(c.day)).font(.med(15, .subheadline)).foregroundStyle(Ink.sub) } }
    /// Up is better, down is worse.
    struct Path_: View {
        let checks: [Check]
        var body: some View {
            let steps = checks.reduce(into: [(Day, Double)]()) { a, c in let v = a.last?.1 ?? 0; a.append((c.day, v + (c.feel == .better ? 1 : c.feel == .worse ? -1 : 0))) }, lo = steps.map(\.1).min() ?? 0, hi = max(lo + 1, steps.map(\.1).max() ?? 1)
            GeometryReader { g in
                let n = max(1, steps.count - 1); let at: (Int) -> CGPoint = { (i: Int) -> CGPoint in CGPoint(x: 14 + (g.size.width - 28) * CGFloat(i) / CGFloat(n), y: 14 + (g.size.height - 44) * CGFloat(1 - (steps[i].1 - lo) / (hi - lo))) }
                Path { p in for i in steps.indices { i == 0 ? p.move(to: at(i)) : p.addLine(to: at(i)) } }.stroke(Ink.line, style: .init(lineWidth: 5, lineCap: .round, lineJoin: .round))
                ForEach(steps.indices, id: \.self) { i in let f = checks[i].feel; Circle().fill(f == .better ? Ink.green : f == .worse ? Ink.orange : Ink.main).frame(width: 18, height: 18).position(at(i)); Text(f == .better ? "Better" : f == .worse ? "Worse" : f == .same ? "Same" : "Found").font(.med(13, .caption)).foregroundStyle(Ink.sub).fixedSize().position(x: min(g.size.width - 24, max(24, at(i).x)), y: at(i).y + 22) }
            }.frame(height: 110).accessibilityElement().accessibilityLabel("Checks").accessibilityValue(checks.map { "\(Say.short($0.day)) \($0.feel?.rawValue ?? "found")" }.joined(separator: ", "))
        }
    }
}
