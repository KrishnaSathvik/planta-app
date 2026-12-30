import SwiftUI
import GardenKit

/// Where a picture comes from: one that ships with the app, or one the gardener took.
enum Picture: Hashable {
    case asset(String), mine(String), empty
    init(_ s: String?) { guard let s else { self = .empty; return }; self = s.hasPrefix("asset:") ? .asset(String(s.dropFirst(6))) : .mine(s) }
}

enum Pictures {
    static let cache: NSCache<NSString, UIImage> = { let c = NSCache<NSString, UIImage>(); c.totalCostLimit = 160_000_000; return c }()
    static func bundled(_ n: String) -> UIImage? {
        if let i = cache.object(forKey: n as NSString) { return i }
        guard let u = Bundle.main.url(forResource: n, withExtension: "jpg") ?? Bundle.main.url(forResource: n, withExtension: "webp"), let i = UIImage(contentsOfFile: u.path)?.preparingForDisplay() else { return nil }
        cache.setObject(i, forKey: n as NSString, cost: Int(i.size.width * i.size.height * 4)); return i
    }
    static func image(_ p: Picture) -> UIImage? {
        switch p {
        case .asset(let n): return bundled(n)
        case .mine(let n): if let i = cache.object(forKey: "me-\(n)" as NSString) { return i }
            guard let i = UIImage(contentsOfFile: Store.photos.appending(path: n).path)?.preparingForDisplay() else { return nil }
            cache.setObject(i, forKey: "me-\(n)" as NSString, cost: Int(i.size.width * i.size.height * i.scale * i.scale * 4)); return i
        case .empty: return nil
        }
    }
    static func has(_ n: String) -> Bool { Bundle.main.url(forResource: n, withExtension: "jpg") != nil }
    /// The plant as it should look at a stage, falling back to the grown plant.
    static func stage(_ id: String, _ s: Stage) -> Picture {
        let base = id == "cherry-tomato" && [.sprout, .growing, .flowering].contains(s) ? "tomato" : id == "hot-pepper" && [.sprout, .growing, .flowering].contains(s) ? "bell-pepper" : id
        let names: [String] = switch s {
        case .planned: [id]; case .seed: ["seedtray"]; case .sprout: ["\(base)-seedling", "seedtray"]; case .growing: ["\(base)-young", id]
        case .flowering: ["\(base)-flower", id]; case .fruiting: ["\(base)-green", "\(base)-flower", id]; case .ready: [id]; default: [id] }
        return .asset(names.first { has($0) } ?? id)
    }
}

struct PhotoCredit: Codable { var file: String, author: String?, licence: String?, credit: String?, source: String?, focus: [Double]? }
enum Credits {
    static let all: [String: PhotoCredit] = { guard let u = Bundle.main.url(forResource: "photo-credits", withExtension: "json"), let d = try? Data(contentsOf: u), let a = try? JSONDecoder().decode([PhotoCredit].self, from: d) else { return [:] }; return Dictionary(a.map { (($0.file as NSString).deletingPathExtension, $0) }, uniquingKeysWith: { a, _ in a }) }()
}

/// Fills its frame, keeping the subject in view.
struct PhotoView: View {
    let picture: Picture
    var showCredit = false
    init(_ p: Picture, showCredit: Bool = false) { picture = p; self.showCredit = showCredit }
    var body: some View {
        GeometryReader { g in
            if let i = Pictures.image(picture) {
                let f = focus, k = max(g.size.width / i.size.width, g.size.height / i.size.height), w = i.size.width * k, h = i.size.height * k
                let x = min(0, max(g.size.width - w, g.size.width / 2 - w * f.x)), y = min(0, max(g.size.height - h, g.size.height / 2 - h * f.y))
                Image(uiImage: i).resizable().interpolation(.high).frame(width: w, height: h).offset(x: x, y: y)
            } else { Ink.soft.overlay { Image(systemName: "leaf").font(.system(size: min(g.size.width, g.size.height) * 0.3)).foregroundStyle(Ink.faint) } }
        }
        .clipped()
        .overlay(alignment: .bottomTrailing) {
            if showCredit, let c = credit { Text(c).font(.system(size: 10)).foregroundStyle(.white).padding(.horizontal, 7).padding(.vertical, 3).background(.black.opacity(0.55), in: .capsule).padding(.trailing, 12).padding(.bottom, 36) }
        }
        .accessibilityHidden(true)
    }
    private var focus: CGPoint { if case .asset(let n) = picture, let f = Credits.all[n]?.focus, f.count == 2 { return CGPoint(x: f[0], y: f[1]) }; return CGPoint(x: 0.5, y: 0.5) }
    private var credit: String? { if case .asset(let n) = picture { return Credits.all[n]?.credit }; return nil }
}

extension Garden {
    /// Someone's own latest photo of a plant, or how it should look by now.
    func picture(_ p: Planting, on d: Day) -> Picture {
        if let e = latestPhoto(p.id), d - e.day < 40 || p.ended != nil, !(e.photo?.contains("problem") ?? false) { return Picture(e.photo) }
        return Pictures.stage(p.plantID, climate.map { p.growth(on: d, $0).stage } ?? .ready)
    }
}
