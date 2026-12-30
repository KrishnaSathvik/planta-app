import UserNotifications
import BackgroundTasks
import GardenKit

/// Reminders on this phone only. One a day at most for ordinary jobs, plus frost.
enum Reminders {
    static let task = "app.gardencompanion.weather"
    static func ask() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false }
    static func allowed() async -> UNAuthorizationStatus { await UNUserNotificationCenter.current().notificationSettings().authorizationStatus }
    static func clear() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }

    struct Note: Hashable { var id: String, day: Day, hour: Int, title: String, body: String }
    /// What would be sent over the next week. Kept apart so it can be shown and tested.
    static func notes(_ g: Garden, _ w: Weather?, from d: Day) -> [Note] {
        let s = g.settings; guard s.remind else { return [] }
        var out: [Note] = [], told = Set<String>()
        for i in 0...7 { let x = d + i, all = Jobs.on(x, g, w)
            if s.frostAlerts, let j = all.first(where: { $0.kind == .cover }), told.insert(j.id).inserted { out.append(Note(id: "frost-\(x)", day: x, hour: min(max(15, s.quietTo), max(8, s.quietFrom - 1)), title: j.title, body: j.why)) }
            let day = all.filter { j in switch j.kind { case .cover, .heat, .missed: false; case .water: s.wateringAlerts && i < 4; case .plant, .sow, .sowInside, .moveOut: s.plantingAlerts; default: s.checkAlerts } }.filter { $0.kind == .water || told.insert($0.id).inserted }
            if let f = day.first { let hour = quiet(s.remindHour, s) ? s.quietTo : s.remindHour; out.append(Note(id: "day-\(x)", day: x, hour: hour, title: f.title, body: day.count == 1 ? f.why : "And \(Say.count(day.count - 1, "more thing")) in the garden today.")) }
        }
        return out
    }
    static func quiet(_ h: Int, _ s: GardenKit.Settings) -> Bool { s.quietFrom > s.quietTo ? h >= s.quietFrom || h < s.quietTo : h >= s.quietFrom && h < s.quietTo }
    static func plan(_ g: Garden, _ w: Weather?) async {
        let c = UNUserNotificationCenter.current(); c.removeAllPendingNotificationRequests(); guard g.settings.remind, !g.example, await allowed() == .authorized else { return }
        for n in notes(g, w, from: Day(.now)) {
            let when = n.day.date(hour: n.hour); guard when > .now else { continue }
            let k = UNMutableNotificationContent(); k.title = n.title; k.body = n.body; k.sound = .default
            try? await c.add(UNNotificationRequest(identifier: n.id, content: k, trigger: UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.year, .month, .day, .hour], from: when), repeats: false)))
        }
        let r = BGAppRefreshTaskRequest(identifier: task); r.earliestBeginDate = .now.addingTimeInterval(4 * 3600); try? BGTaskScheduler.shared.submit(r)
    }
}
