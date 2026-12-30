import UIKit
import Vision
import VisionKit
import SwiftUI

/// What the phone itself can see. Free, on the phone, no account.
enum Eyes {
    /// Reads the words on a seed packet or label, top to bottom.
    static func words(_ i: UIImage) async -> [String] {
        guard let c = i.cgImage else { return [] }
        var r = RecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = true
        let o = CGImagePropertyOrientation(i.imageOrientation); guard let found = try? await r.perform(on: c, orientation: o) else { return [] }
        return found.sorted { a, b in abs(a.boundingBox.cgRect.midY - b.boundingBox.cgRect.midY) > 0.02 ? a.boundingBox.cgRect.midY > b.boundingBox.cgRect.midY : a.boundingBox.cgRect.minX < b.boundingBox.cgRect.minX }.compactMap { $0.topCandidates(1).first?.string }
    }
    /// Too dark, too blurry or too small to be useful?
    static func trouble(_ i: UIImage) -> String? {
        guard let c = i.cgImage else { return nil }; if min(c.width, c.height) < 500 { return "This photo is small. A closer one will help." }
        let n = 48; var px = [UInt8](repeating: 0, count: n * n); guard let x = CGContext(data: &px, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        x.draw(c, in: CGRect(x: 0, y: 0, width: n, height: n)); let mean = px.reduce(0) { $0 + Int($1) } / px.count
        return mean < 38 ? "This photo is dark. Try again in daylight." : mean > 235 ? "This photo is very bright. Try in shade." : nil
    }
    static var canLookUp: Bool { ImageAnalyzer.isSupported }
}
extension CGImagePropertyOrientation { init(_ o: UIImage.Orientation) { self = switch o { case .up: .up; case .down: .down; case .left: .left; case .right: .right; case .upMirrored: .upMirrored; case .downMirrored: .downMirrored; case .leftMirrored: .leftMirrored; case .rightMirrored: .rightMirrored; @unknown default: .up } } }

/// Apple's own Look Up on a photo. It names many plants. The name shows in Apple's sheet, so the gardener reads it and picks the plant here.
struct LookUpPhoto: UIViewRepresentable {
    let image: UIImage
    @Binding var found: Bool?
    func makeCoordinator() -> Helper { Helper() }
    final class Helper { let analyzer = ImageAnalyzer(), touch = ImageAnalysisInteraction() }
    func makeUIView(context c: Context) -> UIImageView { let v = UIImageView(image: image); v.contentMode = .scaleAspectFill; v.clipsToBounds = true; v.isUserInteractionEnabled = true; v.setContentHuggingPriority(.defaultLow, for: .vertical); v.setContentCompressionResistancePriority(.defaultLow, for: .vertical); v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal); v.addInteraction(c.coordinator.touch)
        Task { guard Eyes.canLookUp else { found = false; return }; do { let a = try await c.coordinator.analyzer.analyze(image, configuration: .init([.visualLookUp])); c.coordinator.touch.analysis = a; c.coordinator.touch.preferredInteractionTypes = [.visualLookUp]; found = a.hasResults(for: .visualLookUp) } catch { found = false } }
        return v }
    func updateUIView(_ v: UIImageView, context: Context) { v.image = image }
}

/// Photo naming, photo health checks and open questions need a paid service and a key. None is connected, so these stay off and the app says so.
enum PhotoService {
    static let connected = false
}

struct Camera: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void
    static var there: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    func makeCoordinator() -> Helper { Helper(done) }
    func makeUIViewController(context c: Context) -> UIImagePickerController { let p = UIImagePickerController(); p.sourceType = .camera; p.delegate = c.coordinator; return p }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
    final class Helper: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate { let done: (UIImage?) -> Void; init(_ d: @escaping (UIImage?) -> Void) { done = d }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) } }
}
