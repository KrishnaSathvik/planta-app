import CoreLocation
import MapKit
import GardenKit

/// Turns a ZIP code, a town or the phone's location into a place with frost dates.
enum Finder {
    enum Trouble: Error { case notFound, notUS, offline, denied }
    /// What went wrong last, for tests.
    static var why = ""
    static func place(_ text: String) async throws -> Place {
        guard let r = MKGeocodingRequest(addressString: text.allSatisfy(\.isNumber) ? "\(text), USA" : text) else { throw Trouble.notFound }
        do { let m = try await r.mapItems; guard let i = m.first else { throw Trouble.notFound }; return try await make(i.location, i) } catch let e as Trouble { throw e } catch { why = "\(error as NSError)"; throw (error as NSError).domain == NSURLErrorDomain ? Trouble.offline : Trouble.notFound }
    }
    /// The map service sometimes needs a second try.
    private static func named(_ l: CLLocation) async throws -> CLPlacemark? {
        for wait in [1.0, 2.5] { if let x = try? await CLGeocoder().reverseGeocodeLocation(l).first { return x }; try await Task.sleep(for: .seconds(wait)) }
        return try await CLGeocoder().reverseGeocodeLocation(l).first
    }
    /// City and state from what the search itself said, for when the second lookup doesn't answer.
    private static func said(_ i: MKMapItem?) -> (String, String)? {
        guard let a = i?.addressRepresentations, a.region?.identifier == "US", let city = a.cityName, let line = a.cityWithContext ?? a.fullAddress(includingRegion: false, singleLine: true),
              let st = line.components(separatedBy: CharacterSet.alphanumerics.inverted).last(where: { $0.count == 2 && $0 == $0.uppercased() && $0.allSatisfy(\.isLetter) }) else { return nil }
        return (city, st)
    }
    /// Hawaii's high ground has its own planting dates, so there we ask how high the garden is.
    private static func height(_ la: Double, _ lo: Double, _ st: String) async -> Double? {
        guard st == "HI", let d = try? await WeatherStore.get(WeatherSources.pointURL(la, lo)), let p = WeatherSources.point(d), let g = try? await WeatherStore.get(p.grid) else { return nil }
        return WeatherSources.elevation(g)
    }
    static func make(_ l: CLLocation, _ i: MKMapItem? = nil) async throws -> Place {
        func place(_ city: String, _ st: String, _ county: String?) async -> Place {
            // Rounded to about half a mile. The app never needs the house.
            let la = (l.coordinate.latitude * 100).rounded() / 100, lo = (l.coordinate.longitude * 100).rounded() / 100
            return Place(name: "Home", city: city, state: st, county: county, lat: la, lon: lo, climate: Climate.at(lat: la, lon: lo, state: st, county: county, elevation: await height(la, lo, st)))
        }
        let m: CLPlacemark; do { guard let x = try await named(l) else { throw Trouble.notFound }; m = x } catch let e as Trouble { throw e } catch { if let (c, st) = said(i) { return await place(c, st, nil) }; why = "\(error as NSError)"; throw Trouble.offline }
        guard m.isoCountryCode == "US", let st = m.administrativeArea else { throw Trouble.notUS }
        return await place(m.locality ?? m.subAdministrativeArea ?? st, st, m.subAdministrativeArea)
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
