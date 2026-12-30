import Foundation

/// A calendar day with no clock and no time zone, so the same garden gives the same answer everywhere.
public struct Day: Hashable, Comparable, Codable, Sendable, Strideable, CustomStringConvertible {
    public var number: Int // days since 1970-01-01
    public init(number: Int) { self.number = number }
    public init(_ y: Int, _ m: Int, _ d: Int) {
        let y2 = m <= 2 ? y - 1 : y, era = (y2 >= 0 ? y2 : y2 - 399) / 400, yoe = y2 - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1, doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        number = era * 146097 + doe - 719468
    }
    public init(_ date: Date, _ cal: Calendar = .current) {
        let c = cal.dateComponents([.year, .month, .day], from: date); self.init(c.year!, c.month!, c.day!)
    }
    public init?(_ s: String) {
        let p = s.prefix(10).split(separator: "-").compactMap { Int($0) }; guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
        self.init(p[0], p[1], p[2])
    }
    public var parts: (year: Int, month: Int, day: Int) {
        let z = number + 719468, era = (z >= 0 ? z : z - 146096) / 146097, doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365, doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1, m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }
    public var year: Int { parts.year }
    public var month: Int { parts.month }
    public var dayOfYear: Int { number - Day(year, 1, 1).number + 1 }
    /// 0 is Sunday.
    public var weekday: Int { ((number % 7) + 11) % 7 }
    public func date(_ cal: Calendar = .current, hour: Int = 12) -> Date { let p = parts; return cal.date(from: DateComponents(year: p.year, month: p.month, day: p.day, hour: hour)) ?? Date(timeIntervalSince1970: Double(number) * 86400) }
    public static func < (a: Day, b: Day) -> Bool { a.number < b.number }
    public static func + (a: Day, n: Int) -> Day { Day(number: a.number + n) }
    public static func - (a: Day, n: Int) -> Day { Day(number: a.number - n) }
    public static func - (a: Day, b: Day) -> Int { a.number - b.number }
    public func distance(to other: Day) -> Int { other.number - number }
    public func advanced(by n: Int) -> Day { self + n }
    public var description: String { let p = parts; func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }; return "\(p.year)-\(two(p.month))-\(two(p.day))" }
    public init(from d: Decoder) throws { let s = try d.singleValueContainer().decode(String.self); guard let v = Day(s) else { throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "not a day: \(s)")) }; self = v }
    public func encode(to e: Encoder) throws { var c = e.singleValueContainer(); try c.encode(description) }
}

/// A date that comes back every year, like the last frost.
public struct MonthDay: Hashable, Codable, Sendable {
    public var month: Int, day: Int
    public init(_ m: Int, _ d: Int) { month = m; day = d }
    public init(from d: Decoder) throws {
        let s = try d.singleValueContainer().decode(String.self), p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 2, (1...12).contains(p[0]), (1...31).contains(p[1]) else { throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "not a date: \(s)")) }
        self.init(p[0], p[1])
    }
    public func encode(to e: Encoder) throws { var c = e.singleValueContainer(); func two(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }; try c.encode("\(two(month))-\(two(day))") }
    public func on(_ year: Int) -> Day { Day(year, month, month == 2 ? min(day, 28) : day) }
}

/// How dates and amounts read on screen.
public enum Say {
    static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    static let long = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    static let week = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    public static func short(_ d: Day) -> String { let p = d.parts; return "\(months[p.month - 1]) \(p.day)" }
    public static func month(_ d: Day) -> String { long[d.parts.month - 1] }
    public static func monthShort(_ m: Int) -> String { months[(m - 1 + 12) % 12] }
    public static func weekday(_ d: Day) -> String { week[d.weekday] }
    public static func full(_ d: Day) -> String { "\(week[d.weekday]), \(long[d.parts.month - 1]) \(d.parts.day)" }
    /// "early October", "mid October", "late October"
    public static func about(_ d: Day) -> String { let p = d.parts; return "\(p.day <= 10 ? "early" : p.day <= 20 ? "mid" : "late") \(long[p.month - 1])" }
    /// "today", "tomorrow", "Friday", "Aug 5"
    public static func near(_ d: Day, from t: Day) -> String {
        switch d - t { case 0: "today"; case 1: "tomorrow"; case -1: "yesterday"; case 2...6: weekday(d); default: d.year == t.year || abs(d - t) < 200 ? short(d) : "\(short(d)), \(d.year)" }
    }
    public static func by(_ d: Day, from t: Day) -> String { "by \(near(d, from: t))" }
    public static func ago(_ d: Day, from t: Day) -> String {
        let n = t - d; return switch n { case ..<1: "today"; case 1: "yesterday"; case 2...13: "\(n) days ago"; case 14...59: "\(n / 7) weeks ago"; default: "\(short(d))\(d.year == t.year ? "" : ", \(d.year)")" }
    }
    public static func span(_ days: Int) -> String { days < 14 ? "\(max(0, days)) day\(days == 1 ? "" : "s")" : days < 70 ? "\(Int((Double(days) / 7).rounded())) weeks" : days < 150 ? "\(Int((Double(days) / 7).rounded())) weeks" : "\(Int((Double(days) / 30.4).rounded())) months" }
    public static func range(_ a: Day, _ b: Day) -> String { a == b ? short(a) : a.parts.month == b.parts.month && a.year == b.year ? "\(short(a)) to \(b.parts.day)" : "\(short(a)) to \(short(b))" }
    public static func number(_ x: Double) -> String {
        if abs(x - x.rounded()) < 0.05 { return String(Int(x.rounded())) }
        let t = (x * 10).rounded(); let s = "\(Int(abs(t)) / 10).\(Int(abs(t)) % 10)"; return t < 0 ? "-\(s)" : s
    }
    /// Inches as people say them: 1/4 inch, 1 1/2 inches, 2 feet.
    /// Water, as in "0.4 inches" and "1 inch".
    public static func wet(_ x: Double) -> String { let n = number(x); return n == "1" ? "1 inch" : "\(n) inches" }
    public static func inches(_ x: Double) -> String {
        if x >= 24, x.truncatingRemainder(dividingBy: 6) == 0 { return "\(number(x / 12)) feet" }
        if x == 12 { return "1 foot" }
        let w = Int(x), f = x - Double(w), q = Int((f * 8).rounded()), parts = [0: "", 1: "1/8", 2: "1/4", 3: "3/8", 4: "1/2", 5: "5/8", 6: "3/4", 7: "7/8"]
        if q == 8 { return "\(w + 1) inches" }
        let t = [w > 0 ? "\(w)" : "", parts[q] ?? ""].filter { !$0.isEmpty }.joined(separator: " ")
        return "\(t.isEmpty ? "0" : t) inch\(x > 1 ? "es" : "")"
    }
    public static func feet(_ inches: Double) -> String { number(inches / 12) }
    public static func pounds(_ x: Double) -> String { x < 0.95 ? "\(Int((x * 16).rounded())) oz" : "\(number(x)) lb" }
    public static func gallons(_ x: Double) -> String { x < 1 ? "\(max(1, Int((x * 4).rounded()))) quart\(x * 4 < 1.5 ? "" : "s")" : "\(x < 10 ? number((x * 2).rounded() / 2) : String(Int(x.rounded()))) gallon\(x > 1.24 ? "s" : "")" }
    public static func list(_ a: [String], and: String = "and") -> String { a.count < 2 ? a.first ?? "" : a.count == 2 ? "\(a[0]) \(and) \(a[1])" : a.dropLast().joined(separator: ", ") + " \(and) \(a.last!)" }
    public static func count(_ n: Int, _ one: String, _ many: String? = nil) -> String { "\(n) \(n == 1 ? one : many ?? one + "s")" }
    public static func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}
