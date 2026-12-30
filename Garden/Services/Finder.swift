import CoreLocation
import MapKit
import GardenKit

/// Turns a ZIP code, a town or the phone's location into a place with frost dates.
enum Finder {
    enum Trouble: Error { case notFound, notUS, offline, denied }
    static func place(_ text: String) async throws -> Place {
        guard let r = MKGeocodingRequest(addressString: text.allSatisfy(\.isNumber) ? "\(text), USA" : text) else { throw Trouble.notFound }
        do { let m = try await r.mapItems; guard let i = m.first else { throw Trouble.notFound }; return try await make(i.location) } catch let e as Trouble { throw e } catch { throw (error as NSError).domain == NSURLErrorDomain ? Trouble.offline : Trouble.notFound }
    }
    /// The map service sometimes needs a second try.
    private static func named(_ l: CLLocation) async throws -> CLPlacemark? {
        for wait in [1.0, 2.5] { if let x = try? await CLGeocoder().reverseGeocodeLocation(l).first { return x }; try await Task.sleep(for: .seconds(wait)) }
        return try await CLGeocoder().reverseGeocodeLocation(l).first
    }
    static func make(_ l: CLLocation) async throws -> Place {
        let m: CLPlacemark; do { guard let x = try await named(l) else { throw Trouble.notFound }; m = x } catch let e as Trouble { throw e } catch { throw Trouble.offline }
        guard m.isoCountryCode == "US", let st = m.administrativeArea else { throw Trouble.notUS }
        // Rounded to about half a mile. The app never needs the house.
        let la = (l.coordinate.latitude * 100).rounded() / 100, lo = (l.coordinate.longitude * 100).rounded() / 100, city = m.locality ?? m.subAdministrativeArea ?? st
        return Place(name: "Home", city: city, state: st, county: m.subAdministrativeArea, lat: la, lon: lo, climate: Climate.at(lat: la, lon: lo, state: st, county: m.subAdministrativeArea))
    }
}

final class Locator: NSObject, CLLocationManagerDelegate {
    private let m = CLLocationManager(); private var waiting: CheckedContinuation<CLLocation, Error>?
    override init() { super.init(); m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyKilometer }
    func here() async throws -> CLLocation {
        if m.authorizationStatus == .denied || m.authorizationStatus == .restricted { throw Finder.Trouble.denied }
        return try await withCheckedThrowingContinuation { c in waiting = c; if m.authorizationStatus == .notDetermined { m.requestWhenInUseAuthorization() } else { m.requestLocation() } }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ x: CLLocationManager) { MainActor.assumeIsolated { guard waiting != nil else { return }; switch m.authorizationStatus { case .authorizedAlways, .authorizedWhenInUse: m.requestLocation(); case .denied, .restricted: waiting?.resume(throwing: Finder.Trouble.denied); waiting = nil; default: break } } }
    nonisolated func locationManager(_ x: CLLocationManager, didUpdateLocations l: [CLLocation]) { let last = l.last; MainActor.assumeIsolated { if let last { waiting?.resume(returning: last); waiting = nil } } }
    nonisolated func locationManager(_ x: CLLocationManager, didFailWithError e: Error) { MainActor.assumeIsolated { waiting?.resume(throwing: Finder.Trouble.offline); waiting = nil } }
}
