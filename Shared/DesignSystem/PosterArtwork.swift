import NoticeboardKit
import SwiftUI
import UIKit

/// Shows the captured poster if there is one, otherwise the category artwork.
/// Images are decoded and downsampled off the main thread, then cached.
struct PosterArtwork: View {
    let imageData: Data?
    let category: EventCategory
    /// A stable key for the cache, usually the event id.
    var cacheKey: String?
    /// The longest side, in points, the image will be drawn at.
    var targetLength: CGFloat = Size.detailHeader
    var showsCentreSymbol = true
    /// `.fit` shows the whole poster, which is how the detail header presents it.
    var contentMode: ContentMode = .fill

    @Environment(\.displayScale) private var displayScale
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
                    .transition(.opacity)
            } else {
                CategoryArtwork(category: category, showsCentreSymbol: showsCentreSymbol)
            }
        }
        .clipped()
        .task(id: taskID) { await load() }
        .accessibilityHidden(true)
    }

    private var taskID: String {
        "\(cacheKey ?? "none")-\(imageData?.count ?? 0)-\(Int(targetLength))"
    }

    private func load() async {
        guard let imageData else {
            image = nil
            return
        }
        let key = taskID as NSString
        if let cached = PosterImageCache.shared.object(forKey: key) {
            image = cached
            return
        }
        let pixelLength = targetLength * displayScale
        let decoded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let full = UIImage(data: imageData) else { return nil }
            let scale = min(1, pixelLength / max(full.size.width, full.size.height))
            let size = CGSize(width: full.size.width * scale, height: full.size.height * scale)
            return await full.byPreparingThumbnail(ofSize: size) ?? full
        }.value
        if let decoded {
            PosterImageCache.shared.setObject(decoded, forKey: key)
        }
        image = decoded
    }
}

/// `NSCache` is thread safe, which is why the shared instance can be used from any context.
enum PosterImageCache {
    nonisolated(unsafe) static let shared: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 80
        return cache
    }()
}

#Preview("Poster fallback") {
    PosterArtwork(imageData: nil, category: .arts)
        .frame(width: Size.thumbnailWidth, height: Size.thumbnailHeight)
        .clipShape(.rect(cornerRadius: Radius.m, style: .continuous))
        .padding(Spacing.screen)
        .paperBackground()
}

#Preview("Poster image") {
    PosterArtwork(imageData: PreviewData.posterJPEG, category: .music, cacheKey: "preview")
        .frame(height: Size.detailHeader)
        .ignoresSafeArea()
}
