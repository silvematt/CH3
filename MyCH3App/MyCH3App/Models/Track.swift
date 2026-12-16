import Foundation

/// One entry from tracks.json.
struct Track: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let durationSeconds: Double
    let artworkURL: URL
    let streamURL: URL
    let license: String
    let credit: String
}

extension Track {
    /// A sample song for SwiftUI previews. The app itself gets its songs from TrackCatalog.
    static let september = Track(
        id: "oceanking-september",
        title: "September",
        artist: "OceanKing",
        durationSeconds: 149,
        artworkURL: URL(string: "https://silvematt.github.io/academy-music-cdn/artwork/oceanking-september.jpg")!,
        streamURL: URL(string: "https://silvematt.github.io/academy-music-cdn/hls/oceanking-september/master.m3u8")!,
        license: "Pixabay Content License",
        credit: "OceanKing, Pixabay (track 219737)"
    )
}
