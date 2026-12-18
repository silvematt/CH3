import Foundation

/// One entry from tracks.json.
struct Track: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    /// Optional: lists saved on the phone before Dec 18 have no albums, and must still load.
    let album: String?
    let durationSeconds: Double
    let artworkURL: URL
    let streamURL: URL
    let license: String
    let credit: String
}

extension Track {
    /// A sample song for SwiftUI previews. The app itself gets its songs from TrackCatalog.
    static let sample = Track(
        id: "holiznacc0-its-a-trap",
        title: "ITS A TRAP",
        artist: "HoliznaCC0",
        album: "After Dark",
        durationSeconds: 71,
        artworkURL: URL(string: "https://silvematt.github.io/academy-music-cdn/artwork/holiznacc0-after-dark.jpg")!,
        streamURL: URL(string: "https://silvematt.github.io/academy-music-cdn/hls/holiznacc0-its-a-trap/master.m3u8")!,
        license: "CC0 1.0 Universal",
        credit: "HoliznaCC0, https://freemusicarchive.org/music/holiznacc0/after-dark"
    )
}
