import WatchConnectivity
import GardenKit

/// Sends today's list to the watch and hears back when something is ticked off there.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    weak var model: AppModel?
    func start(_ m: AppModel) { model = m; guard WCSession.isSupported() else { return }; WCSession.default.delegate = self; WCSession.default.activate() }
    func send() { guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled, let m = model, !m.garden.example, let d = try? JSONEncoder().encode(m.glance()) else { return }; try? WCSession.default.updateApplicationContext(["glance": d]) }
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { Task { @MainActor in self.send() } }
    nonisolated func sessionDidBecomeInactive(_ s: WCSession) {}
    nonisolated func sessionDidDeactivate(_ s: WCSession) { s.activate() }
    nonisolated func session(_ s: WCSession, didReceiveUserInfo u: [String: Any] = [:]) { guard let id = u["done"] as? String else { return }; Task { @MainActor in if let m = self.model, let j = m.job(id) { if j.kind == .pick || j.kind == .sprouts || j.kind == .look || j.kind == .missed || j.kind == .trip { m.change { $0.marks.append(Mark(job: j.id, day: m.today, what: .done)) } } else { m.finish(j) } } } }
}
