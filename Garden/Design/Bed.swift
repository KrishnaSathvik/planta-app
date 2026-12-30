import SwiftUI
import GardenKit

/// A bed or a patch of ground from above, drawn to scale. Plants are as big as they'd be on the day shown.
struct BedPicture: View {
    @Environment(AppModel.self) private var m
    let space: Space, day: Day
    var sideways = false       // lies on its side, for small pictures
    var tags = false
    var selected: UUID?
    var extra: [Planting] = [] // plants being placed
    var climate: Climate?       // for a garden that isn't saved yet
    var only = false            // show just the extra ones
    var tap: ((UUID?) -> Void)?

    private var plants: [Planting] { (only ? [] : m.garden.plantings.filter { $0.spaceID == space.id && !$0.spots.isEmpty }) + extra }
    private var c: Climate? { climate ?? m.climate }
    var body: some View {
        let w = sideways ? space.length : space.width, h = sideways ? space.width : space.length
        GeometryReader { g in
            let edge: CGFloat = space.kind == .bed ? min(16, g.size.width * 0.035) : 0
            let k = min((g.size.width - edge * 2) / w, (g.size.height - edge * 2) / h)
            ZStack(alignment: .topLeading) {
                Tile("soil", 260).clipShape(.rect(cornerRadius: space.kind == .bed ? 2 : 18, style: .continuous)).padding(edge)
                if let c {
                    ForEach(plants) { p in
                        PlantingTop(planting: p, size: p.started == nil && day <= m.today && p.outside <= day ? 0.001 : p.size(on: day, c), scale: k, faded: selected != nil && selected != p.id, place: { spot($0, k, edge) })
                    }
                }
                if edge > 0 { Frame(edge: edge) }
                if tags, let c { ForEach(plants.filter { $0.size(on: day, c) > 0 }) { p in Tag(text: name(p), on: selected == p.id).position(middle(p, k, edge)) } }
            }
            .frame(width: w * k + edge * 2, height: h * k + edge * 2)
            .contentShape(.rect)
            .gesture(SpatialTapGesture().onEnded { e in tap?(hit(e.location, k, edge)) }, including: tap == nil ? .none : .all)
        }
        .aspectRatio(w / h, contentMode: .fit)
        .accessibilityElement().accessibilityLabel("\(space.name) from above").accessibilityValue(said)
    }
    private func name(_ p: Planting) -> String { p.plant?.short ?? p.title }
    private var said: String { guard let c else { return "" }; let a = plants.filter { $0.size(on: day, c) > 0 }.map { "\($0.count) \($0.plant?.many ?? "")" }; return a.isEmpty ? "Empty on \(Say.short(day))" : a.joined(separator: ", ") }
    private func spot(_ s: Spot, _ k: Double, _ e: CGFloat) -> CGPoint { sideways ? CGPoint(x: e + s.y * k, y: e + (space.width - s.x) * k) : CGPoint(x: e + s.x * k, y: e + s.y * k) }
    private func middle(_ p: Planting, _ k: Double, _ e: CGFloat) -> CGPoint {
        let a = p.spots.map { spot($0, k, e) }, n = CGFloat(max(1, a.count)), low = a.map(\.y).max() ?? 0, r = (p.spots.map(\.r).max() ?? 6) * k
        return CGPoint(x: a.reduce(0) { $0 + $1.x } / n, y: min(low + r * 0.62, (sideways ? space.width : space.length) * k + e - 12))
    }
    private func hit(_ at: CGPoint, _ k: Double, _ e: CGFloat) -> UUID? {
        guard let c else { return nil }
        let near = plants.filter { $0.size(on: day, c) > 0 }.compactMap { p -> (UUID, CGFloat)? in
            let d = p.spots.map { s -> CGFloat in let q = spot(s, k, e); return hypot(q.x - at.x, q.y - at.y) / (s.r * k) }.min() ?? 9
            return d < 1.35 ? (p.id, d) : nil
        }
        return near.min { $0.1 < $1.1 }?.0
    }
    struct Tag: View {
        let text: String, on: Bool
        var body: some View { Text(text).font(.system(size: 12, weight: .semibold)).foregroundStyle(on ? .white : .black).lineLimit(1).fixedSize().padding(.horizontal, 7).padding(.vertical, 3).background(on ? .black : .white, in: .rect(cornerRadius: 6)).shadow(color: .black.opacity(0.35), radius: 2, y: 1) }
    }
    /// Four boards around the soil.
    struct Frame: View {
        let edge: CGFloat
        var body: some View {
            GeometryReader { g in
                let w = g.size.width, h = g.size.height
                ZStack(alignment: .topLeading) {
                    // The boards cast a little shade on the soil.
                    Rectangle().stroke(.black.opacity(0.35), lineWidth: 5).blur(radius: 3).padding(edge)
                    Tile("wood-side", 220).frame(width: edge, height: h)
                    Tile("wood-side", 220).frame(width: edge, height: h).offset(x: w - edge)
                    Tile("wood", 220).frame(width: w, height: edge)
                    Tile("wood", 220).frame(width: w, height: edge).offset(y: h - edge)
                }
            }.clipShape(.rect(cornerRadius: 4, style: .continuous)).allowsHitTesting(false)
        }
    }
}

/// A texture repeated to fill the space.
struct Tile: View {
    let name: String, size: CGFloat
    init(_ n: String, _ s: CGFloat) { name = n; size = s }
    var body: some View {
        if let i = Pictures.bundled(name) {
            Rectangle().fill(ImagePaint(image: Image(uiImage: i), scale: size / max(i.size.width, i.size.height))).clipped()
        } else { Color.brown }
    }
}

/// One planting seen from above.
private struct PlantingTop: View {
    let planting: Planting, size: Double, scale: Double, faded: Bool
    let place: (Spot) -> CGPoint
    var body: some View {
        if size > 0 {
            ForEach(Array(planting.spots.enumerated()), id: \.offset) { i, s in
                if size < 0.05 { Seeds(n: s.n, r: s.r * scale).position(place(s)) }
                else if s.n > 1 { patch(s, i) }
                else { top(s.r * 2 * scale * 1.22, i).position(place(s)) }
            }.opacity(faded ? 0.35 : 1).animation(.smooth(duration: 0.2), value: faded)
        }
    }
    private var id: String { size < 0.36 ? "top-seedling" : "top-\(planting.plantID)" }
    private func turn(_ i: Int) -> Angle { .degrees(Double((planting.plantID.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 9973 } + i * 137) % 360)) }
    private func top(_ full: Double, _ i: Int) -> some View {
        let d = full * size
        return Group {
            if let u = Pictures.bundled(id) ?? Pictures.bundled("top-seedling") { Image(uiImage: u).resizable().interpolation(.high).scaledToFit() } else { Circle().fill(Ink.green) }
        }.frame(width: d, height: d).rotationEffect(turn(i)).shadow(color: .black.opacity(0.45), radius: max(1, d * 0.05), x: 0, y: max(1, d * 0.03))
    }
    /// Small crops sown close together.
    private func patch(_ s: Spot, _ i: Int) -> some View {
        let side = max(2, Int(Double(s.n).squareRoot().rounded(.up))), step = s.r * 2 * scale / Double(side), c = place(s)
        return ForEach(0..<min(s.n, 25), id: \.self) { k in
            let x = c.x + (Double(k % side) - Double(side - 1) / 2) * step, y = c.y + (Double(k / side) - Double(side - 1) / 2) * step
            top(step * 1.5, i * 25 + k).position(x: x, y: y)
        }
    }
    struct Seeds: View {
        let n: Int, r: Double
        var body: some View {
            ZStack {
                Circle().stroke(.white.opacity(0.85), style: .init(lineWidth: 1.5, dash: [4, 4]))
                Image(systemName: "circle.fill").font(.system(size: 5)).foregroundStyle(.white.opacity(0.9))
            }.frame(width: r * 1.7, height: r * 1.7)
        }
    }
}

/// Pots on a patio from above.
struct PotsPicture: View {
    @Environment(AppModel.self) private var m
    let space: Space, day: Day
    var across = 3
    var tags = false
    var tap: ((UUID?) -> Void)?
    private var filled: [Planting?] {
        guard let c = m.climate else { return [] }
        let live = m.garden.plantings.filter { $0.spaceID == space.id && ($0.ended == nil || $0.ended! > day) && $0.outside <= day && $0.leaves(c) >= day }
        let a = live.flatMap { p in Array(repeating: Optional(p), count: p.plant.map { ($0.spacing ?? 12) < 8 } ?? false ? 1 : p.count) }
        return Array((a + Array(repeating: nil, count: max(0, space.pots - a.count))).prefix(max(space.pots, a.count)))
    }
    var body: some View {
        let all = filled, rows = (all.count + across - 1) / across
        VStack(spacing: 14) {
            ForEach(0..<max(1, rows), id: \.self) { r in
                HStack(spacing: 14) {
                    ForEach(0..<across, id: \.self) { c in
                        let i = r * across + c
                        if i < all.count { pot(all[i], i) } else { Color.clear.aspectRatio(1, contentMode: .fit) }
                    }
                }
            }
        }
        .padding(18).background(Ink.soft, in: .rect(cornerRadius: 24, style: .continuous))
    }
    private func pot(_ p: Planting?, _ i: Int) -> some View {
        Button { tap?(p?.id) } label: {
            VStack(spacing: 6) {
                GeometryReader { g in
                    let d = g.size.width
                    ZStack {
                        Circle().fill(Color(hex: 0xB8623A)).shadow(color: .black.opacity(0.22), radius: 5, y: 4)
                        Circle().stroke(Color(hex: 0xD98A5F), lineWidth: d * 0.05).padding(d * 0.025)
                        Tile("soil", 160).clipShape(.circle).padding(d * 0.1)
                        if let p, let c = m.climate {
                            let s = p.started == nil ? 0.12 : max(0.2, p.size(on: day, c))
                            if let u = Pictures.bundled(s < 0.36 ? "top-seedling" : "top-\(p.plantID)") ?? Pictures.bundled("top-seedling") {
                                Image(uiImage: u).resizable().scaledToFit().frame(width: d * 1.12 * s, height: d * 1.12 * s).rotationEffect(.degrees(Double(i * 77 % 360))).shadow(color: .black.opacity(0.4), radius: 4, y: 3)
                            }
                        }
                    }
                }.aspectRatio(1, contentMode: .fit)
                if tags { Text(p?.plant?.short ?? "Empty").font(.med(13, .footnote)).foregroundStyle(p == nil ? Ink.sub : Ink.main).lineLimit(1).minimumScaleFactor(0.8) }
            }
        }.buttonStyle(Press()).disabled(tap == nil).accessibilityLabel(p?.plant?.name ?? "Empty pot")
    }
}

/// The growing year as something to drag through. Each bar is a week, as tall as its days are long.
struct SeasonScrub: View {
    let climate: Climate, lat: Double, today: Day
    @Binding var day: Day
    var body: some View {
        let y = today.year, a = climate.lastFrost(y), b = climate.firstFrost(y), here = min(51, max(0, (day - Day(y, 1, 1)) / 7)), now = min(51, (today.dayOfYear - 1) / 7)
        VStack(spacing: 6) {
            GeometryReader { g in
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(0..<52, id: \.self) { i in
                        let d = Day(y, 1, 1) + i * 7 + 3, free = (a.map { d >= $0 } ?? true) && (b.map { d < $0 } ?? true), h = (Sun.daylight(d, lat: lat) - 6) / 10
                        Capsule().fill(i == here ? Ink.main : (free ? Ink.green : Ink.blue).opacity(abs(i - here) > 2 ? 0.55 : 0.85)).frame(height: max(8, 40 * h) + (i == here ? 14 : 0))
                            .overlay(alignment: .bottom) { if i == now, i != here { Circle().fill(Ink.main).frame(width: 5, height: 5).offset(y: 9) } }
                    }
                }
                .frame(height: 58, alignment: .bottom).contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0).onChanged { v in let i = Int(min(51, max(0, v.location.x / g.size.width * 52))); let d = i == now ? today : Day(y, 1, 1) + i * 7 + 3; if d != day { day = d } })
                .sensoryFeedback(.selection, trigger: day)
            }.frame(height: 58)
            HStack { ForEach(["Jan", "Apr", "Jul", "Oct"], id: \.self) { Text($0).frame(maxWidth: .infinity, alignment: .leading) } }.font(.read(12, .caption)).foregroundStyle(Ink.sub).padding(.top, 6)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement().accessibilityLabel("Time of year").accessibilityValue(Say.short(day))
        .accessibilityAdjustableAction { x in day = x == .increment ? min(Day(y, 12, 31), day + 14) : max(Day(y, 1, 1), day - 14) }
        .accessibilityIdentifier("season")
    }
}
