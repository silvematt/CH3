import SwiftUI

/// A song's cover from ArtworkCache, decoded for the size it's shown at. Used by the song rows,
/// the mini-player and Now Playing instead of AsyncImage, so they all share one copy of each cover.
struct CoverImage<Placeholder: View>: View {
    @Environment(ArtworkCache.self) private var artwork
    @Environment(\.displayScale) private var displayScale
    let url: URL
    /// The side, in points, the cover is shown at.
    let pointSize: CGFloat
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loaded: UIImage?
    @State private var loadedURL: URL?

    private var pixelSize: Int { Int((pointSize * displayScale).rounded(.up)) }

    var body: some View {
        Group {
            // Memory first, without waiting, so a cover already decoded is there in the first frame;
            // the loaded picture only counts if it belongs to this address (Now Playing changes song).
            if let image = artwork.cachedImage(for: url, pixelSize: pixelSize) ?? (loadedURL == url ? loaded : nil) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            let image = await artwork.image(for: url, pixelSize: pixelSize)
            loaded = image
            loadedURL = url
        }
    }
}
