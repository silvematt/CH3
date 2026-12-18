import SwiftUI

/// The back of the hidden 3D sleeve, laid out like the back of a real record: album, artist, the
/// numbered track list and the credits. None of the albums came with back artwork (their downloads
/// hold no pictures), so the app draws it from the song list (decided Dec 18).
struct SleeveBack: View {
    let title: String
    let artist: String
    let tracks: [Track]
    let license: String
    let credit: String

    /// Drawn on a 512-point square and rendered at 2×: 1024 px, sharp enough for the 3D view.
    static let side: CGFloat = 512

    /// The back as a picture, for RealityKit. Every song of the album, in the list's order.
    @MainActor
    static func render(for track: Track, from list: [Track]) -> CGImage? {
        // Songs of one album share its cover, so that groups them when a saved list has no albums yet.
        let albumTracks = list.filter {
            track.album != nil ? $0.album == track.album : $0.artworkURL == track.artworkURL
        }
        let back = SleeveBack(
            title: track.album ?? track.artist,
            artist: track.artist,
            tracks: albumTracks.isEmpty ? [track] : albumTracks,
            license: track.license,
            credit: track.credit
        )
        let renderer = ImageRenderer(content: back)
        renderer.scale = 2
        return renderer.cgImage
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.primaryText)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(verbatim: artist)
                .font(.system(size: 18))
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 4)
            Rectangle()
                .fill(Theme.notLoaded)
                .frame(height: 1)
                .padding(.vertical, 20)
            trackList
            Spacer(minLength: 16)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: license)
                Text(verbatim: credit)
            }
            .font(.system(size: 11))
            .foregroundStyle(Theme.secondaryText)
        }
        .padding(36)
        .frame(width: Self.side, height: Self.side, alignment: .topLeading)
        .background(Color(hex: 0x181818))
    }

    /// One column up to 9 songs, two above that (Simple Music Box has 18).
    private var trackList: some View {
        let columns = tracks.count > 9 ? 2 : 1
        let perColumn = (tracks.count + columns - 1) / columns
        return HStack(alignment: .top, spacing: 24) {
            ForEach(0..<columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(tracks.enumerated().dropFirst(column * perColumn).prefix(perColumn)), id: \.element.id) { number, track in
                        HStack(spacing: 8) {
                            Text(verbatim: "\(number + 1)")
                                .foregroundStyle(Theme.secondaryText)
                                .frame(width: 22, alignment: .trailing)
                            Text(verbatim: track.title)
                                .foregroundStyle(Theme.primaryText)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text(verbatim: track.durationSeconds.minuteSecond)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                }
            }
        }
        .font(.system(size: columns == 2 ? 13 : 15).monospacedDigit())
    }
}

#Preview {
    SleeveBack(title: "After Dark", artist: "HoliznaCC0", tracks: [.sample], license: Track.sample.license,
               credit: Track.sample.credit)
}
