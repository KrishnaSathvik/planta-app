import UIKit
import GardenKit

/// One file with everything someone has told the app, and a folder with their photos. Nothing leaves the phone.
struct Store {
    static let folder: URL = { let f = Glance.folder.appending(path: "garden", directoryHint: .isDirectory); try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true); return f }()
    static let photos: URL = { let f = folder.appending(path: "photos", directoryHint: .isDirectory); try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true); return f }()
    var file = Store.folder.appending(path: "garden.json")
    enum Trouble: Error { case damaged }

    func load() throws -> Garden? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        let d = try Data(contentsOf: file)
        do { return try JSONDecoder().decode(Garden.self, from: d) } catch {
            // Keep the file that wouldn't open, so nothing is lost.
            try? FileManager.default.copyItem(at: file, to: file.deletingPathExtension().appendingPathExtension("damaged-\(Int(Date.now.timeIntervalSince1970)).json")); throw Trouble.damaged
        }
    }
    func save(_ g: Garden) throws { let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; try e.encode(g).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    func erase() { try? FileManager.default.removeItem(at: file); try? FileManager.default.removeItem(at: Store.photos); try? FileManager.default.createDirectory(at: Store.photos, withIntermediateDirectories: true); try? FileManager.default.removeItem(at: Glance.file) }
    /// Saves a photo small enough to keep hundreds. Location data is left out.
    static func keep(_ i: UIImage) -> String? {
        let k = min(1, 1800 / max(i.size.width * i.scale, i.size.height * i.scale)), size = CGSize(width: i.size.width * i.scale * k, height: i.size.height * i.scale * k), f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = true
        guard let d = UIGraphicsImageRenderer(size: size, format: f).image(actions: { _ in i.draw(in: CGRect(origin: .zero, size: size)) }).jpegData(compressionQuality: 0.82) else { return nil }
        let n = UUID().uuidString + ".jpg"; do { try d.write(to: photos.appending(path: n), options: .atomic); return n } catch { return nil }
    }
}
