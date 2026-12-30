import SwiftUI
import PhotosUI

/// Take a photo or choose one. Shows what was picked and lets you swap it.
struct PhotoPick: View {
    @Binding var name: String?
    var height: CGFloat = 260
    var say = "Take a photo"
    var got: (UIImage) -> Void = { _ in }
    @State private var item: PhotosPickerItem?
    @State private var camera = false
    @State private var trouble: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let name { PhotoView(Picture(name)).frame(height: height).clipShape(.rect(cornerRadius: 24, style: .continuous)) }
            if let trouble { Label(trouble, systemImage: "exclamationmark.circle.fill").font(.med(15, .subheadline)).foregroundStyle(Ink.orangeText) }
            HStack(spacing: 10) {
                if Camera.there { Button { camera = true } label: { Label(name == nil ? say : "Take another", systemImage: "camera.fill") }.buttonStyle(SoftButton()).accessibilityIdentifier("takePhoto") }
                PhotosPicker(selection: $item, matching: .images) { Label(name == nil ? "Choose a photo" : "Choose another", systemImage: "photo.fill").font(.semi(17)).foregroundStyle(Ink.main).frame(maxWidth: .infinity, minHeight: 28).padding(.vertical, 12).padding(.horizontal, 8).background(Ink.soft, in: .rect(cornerRadius: 16, style: .continuous)) }.accessibilityIdentifier("choosePhoto")
            }
        }
        .onChange(of: item) { _, i in guard let i else { return }; Task { if let d = try? await i.loadTransferable(type: Data.self), let u = UIImage(data: d) { take(u) } else { trouble = "That photo couldn’t be opened." }; item = nil } }
        .fullScreenCover(isPresented: $camera) { Camera { i in camera = false; if let i { take(i) } }.ignoresSafeArea() }
    }
    private func take(_ u: UIImage) { trouble = Eyes.trouble(u); if let n = Store.keep(u) { name = n; got(u) } else { trouble = "That photo couldn’t be saved. Your phone may be full." } }
}
