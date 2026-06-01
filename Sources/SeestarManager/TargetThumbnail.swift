import SwiftUI
import AppKit

struct TargetThumbnail: View {
    let target: Target
    var size: CGFloat = 44

    @State private var image: NSImage? = nil
    @State private var loaded: Bool = false

    var body: some View {
        ZStack {
            placeholderBackground

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else if !loaded {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "moon.stars")
                    .foregroundStyle(.white.opacity(0.75))
                    .font(.system(size: size * 0.45, weight: .light))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
        .task(id: target.id) {
            image = nil
            loaded = false
            if let url = await SkyImageStore.shared.image(for: target.name),
               let nsImage = NSImage(contentsOf: url) {
                image = nsImage
            }
            loaded = true
        }
    }

    private var placeholderBackground: some View {
        LinearGradient(
            colors: [Color(red: 0.10, green: 0.13, blue: 0.28),
                     Color(red: 0.03, green: 0.04, blue: 0.10)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
