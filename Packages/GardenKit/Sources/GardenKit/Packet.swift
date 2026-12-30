import Foundation

/// What could be read off a seed packet or a plant label.
public struct PacketFacts: Hashable, Sendable {
    public var plantID: String?, variety: String?, company: String?, days: Int?, daysHigh: Int?, depth: Double?, spacing: Double?, sprout: [Int]?, year: Int?, sun: String?
    public init() {}
    public var found: Int { [plantID != nil, variety != nil, company != nil, days != nil, depth != nil, spacing != nil, sprout != nil, year != nil, sun != nil].filter { $0 }.count }
}

public enum PacketReader {
    static let companies = ["Burpee", "Ferry-Morse", "Botanical Interests", "Johnny's Selected Seeds", "Johnny's", "Baker Creek", "Rare Seeds", "Seed Savers Exchange", "Park Seed", "Renee's Garden", "High Mowing", "Territorial Seed", "Hudson Valley Seed", "American Seed", "Livingston Seed", "Lake Valley", "Back to the Roots", "Bonnie Plants", "NK Lawn", "Southern Exposure", "MIgardener", "True Leaf Market", "Eden Brothers", "Sow Right Seeds"]
    static func first(_ s: String, _ pattern: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]), let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
    }
    static func fraction(_ s: String) -> Double? {
        let t = s.replacingOccurrences(of: "½", with: " 1/2").replacingOccurrences(of: "¼", with: " 1/4").replacingOccurrences(of: "¾", with: " 3/4").replacingOccurrences(of: "⅛", with: " 1/8").replacingOccurrences(of: "-", with: " ").split(separator: " ")
        var v = 0.0, any = false
        for p in t { if p.contains("/") { let q = p.split(separator: "/").compactMap { Double($0) }; if q.count == 2, q[1] != 0 { v += q[0] / q[1]; any = true } } else if let d = Double(p) { v += d; any = true } }
        return any ? v : nil
    }
    /// Reads lines of text, top to bottom. Leaves out anything it can't find.
    public static func read(_ raw: [String], today: Int, lib: Library = .shared) -> PacketFacts {
        let lines = raw.map { $0.replacingOccurrences(of: "’", with: "'") }
        var f = PacketFacts(); let all = lines.joined(separator: "\n"), num = #"(\d+(?:\s*\d/\d)?|\d?\s?[½¼¾⅛]|\d/\d)"#, inch = #"\s*(?:"|”|''|in\b|in\.|inch(?:es)?)"#
        f.company = companies.first { all.range(of: $0, options: .caseInsensitive) != nil }
        // Longest plant name wins, so "Cherry tomato" beats "Tomato".
        let turned = lines.compactMap { l -> String? in let p = l.split(separator: ","); return p.count == 2 && l.count < 40 ? "\(p[1]) \(p[0])" : nil } // "Tomato, Cherry"
        let flat = " \(Library.plain((turned + lines).joined(separator: "\n"))) "
        let names: [(String, Plant)] = lib.plants.flatMap { p in ([p.name, p.many, p.one] + p.otherNames).map { (Library.plain($0), p) } } + [("green bean", lib["bush-beans"]!), ("snap bean", lib["bush-beans"]!), ("lettuce", lib["leaf-lettuce"]!), ("sweet pepper", lib["bell-pepper"]!), ("pepper", lib["bell-pepper"]!), ("jalapeno", lib["hot-pepper"]!), ("summer squash", lib["zucchini"]!), ("bean", lib["bush-beans"]!)]
        let hits = names.filter { !$0.0.isEmpty && (flat.contains(" \($0.0) ") || flat.contains(" \($0.0)s ") || flat.contains(" \($0.0)es ")) }
        // The crop is usually in the first lines, companions and tips come later.
        func place(_ n: String) -> Int { lines.firstIndex { " \(Library.plain($0)) ".contains(" \(n)") } ?? (turned.contains { " \(Library.plain($0)) ".contains(" \(n)") } ? 0 : 99) }
        let hit = hits.min { (min(place($0.0), 6), -$0.0.count) < (min(place($1.0), 6), -$1.0.count) }; f.plantID = hit?.1.id
        for l in lines where l.range(of: "germin|sprout|emerg", options: [.regularExpression, .caseInsensitive]) == nil {
            if let m = first(l, #"(\d{2,3})\s*(?:-|–|to)\s*(\d{2,3})\s*days?"#), let a = Int(m[1]), let b = Int(m[2]), a >= 18 { f.days = a; f.daysHigh = b; break }
            if let m = first(l, #"\b(\d{2,3})\s*days?\b"#), let a = Int(m[1]), a >= 18, a < 300 { f.days = a; break }
        }
        for p in [#"(?:harvest|matur\w+|days to maturity|days to harvest)[^\d\n]{0,24}(\d{2,3})(?:\s*(?:-|–|to)\s*(\d{2,3}))?"#, #"(\d{2,3})(?:\s*(?:-|–|to)\s*(\d{2,3}))?\s*days?\s*(?:to|until)\s*(?:harvest|maturity)"#] { if let m = first(all, p), let a = Int(m[1]), a >= 18, a < 300 { f.days = a; f.daysHigh = m.count > 2 ? Int(m[2]) : nil; break } }
        for p in [#"(?:sprout\w*|germinat\w+|emerg\w+)[^\d\n]{0,24}(\d{1,2})\s*(?:-|–|to)\s*(\d{1,2})"#, #"(\d{1,2})\s*(?:-|–|to)\s*(\d{1,2})\s*days?\s*(?:to|until)?\s*(?:sprout|germinat|emerg)"#] { if let m = first(all, p), let a = Int(m[1]), let b = Int(m[2]), a <= b, b < 60 { f.sprout = [a, b]; break } }
        for p in [#"(?:depth|deep|sow|plant)[^\d\n½¼¾⅛]{0,26}"# + num + inch, num + inch + #"\s*deep"#] { if let m = first(all, p), let v = fraction(m[1]), v > 0, v <= 8 { f.depth = v; break } }
        for p in [#"(?:thin|spac\w+|apart)[^\d\n]{0,26}(\d{1,2})(?:\s*(?:-|–|to)\s*\d{1,2})?"# + inch, #"(\d{1,2})(?:\s*(?:-|–|to)\s*\d{1,2})?"# + inch + #"\s*apart"#] { if let m = first(all, p), let v = Double(m[1]), v > 0 { f.spacing = v; break } }
        for p in [#"(?:packed for|sell by|pack\w* for|season)[^\d\n]{0,12}(20\d{2})"#, #"\b(20[12]\d)\b"#] { if let m = first(all, p), let y = Int(m[1]), y <= today + 1, y > today - 15 { f.year = y; break } }
        if all.range(of: "full sun", options: .caseInsensitive) != nil { f.sun = "Full sun" } else if all.range(of: #"part(?:ial)? (?:sun|shade)"#, options: [.caseInsensitive, .regularExpression]) != nil { f.sun = "Some shade is fine" }
        f.variety = variety(lines, hit?.0, f.company)
        return f
    }
    static func variety(_ lines: [String], _ plant: String?, _ company: String?) -> String? {
        let dull = ["seeds", "seed", "organic", "heirloom", "non gmo", "vegetable", "vegetables", "herb", "flower", "annual", "perennial", "hybrid", "full sun", "net wt", "packed", "since", "certified", "easy", "days", "sow", "plant", "depth", "harvest"]
        func clean(_ s: String) -> String? {
            var t = s.trimmingCharacters(in: CharacterSet(charactersIn: " ,.:;'\"‘’“”®™*-")); if let c = company { t = t.replacingOccurrences(of: c, with: "", options: .caseInsensitive) }
            if let p = plant { for w in [p + "es", p + "s", p] { if let r = t.range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) { t.removeSubrange(r); break } } }
            for w in ["heirloom", "organic", "hybrid", "seeds", "seed", "bush", "pole"] { t = t.replacingOccurrences(of: #"\b\#(w)\b"#, with: "", options: [.regularExpression, .caseInsensitive]) }
            t = t.split(separator: " ").joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,.:;'\"‘’“”®™*-"))
            let low = Library.plain(t); guard t.count >= 3, t.count <= 32, t.rangeOfCharacter(from: .decimalDigits) == nil || t.count < 20, !dull.contains(low), !dull.contains(where: { low.hasPrefix($0 + " ") && $0.count > 3 }) else { return nil }
            return t == t.uppercased() ? t.lowercased().split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ") : t
        }
        guard let plant, let i = lines.firstIndex(where: { " \(Library.plain($0)) ".contains(" \(plant)") }) else { return nil }
        if let same = clean(lines[i]) { return same }
        for k in [i + 1, i - 1] where lines.indices.contains(k) { if let v = clean(lines[k]) { return v } }
        return nil
    }
}
