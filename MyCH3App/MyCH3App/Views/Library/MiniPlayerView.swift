import SwiftUI

/// The bar at the bottom of the screen while a song is loaded: cover, title, play/pause, and a
/// thin line with the played and buffered parts. Tapping it opens Now Playing.
struct MiniPlayerView: View {
    @Environment(PlayerEngine.self) private var engine
    let track: Track
    let open: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button(action: open) {
                    HStack(spacing: 10) {
                        cover
                        VStack(alignment: .leading, spacing: 1) {
                            Text(track.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.primaryText)
                            Text(track.artist)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 8)
                    }
                    // The whole bar opens Now Playing, empty space included.
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("\(track.title), \(track.artist)")
                .accessibilityHint("Opens Now Playing")

                playPauseButton
            }
            // Two buttons side by side: the plain style keeps their taps apart, as in the song rows.
            .buttonStyle(.plain)
            .padding(.leading, 8)
            .padding(.trailing, 4)
            .padding(.vertical, 6)

            progressLine
        }
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var cover: some View {
        AsyncImage(url: track.artworkURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Theme.background
        }
        .frame(width: 40, height: 40)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private var playPauseButton: some View {
        Button {
            if engine.wantsToPlay { engine.pause() } else { engine.play(track) }
        } label: {
            Group {
                if engine.isBuffering {
                    ProgressView().tint(Theme.primaryText)
                } else {
                    Image(systemName: engine.wantsToPlay ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.primaryText)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(engine.wantsToPlay ? "Pause" : "Play")
    }

    /// The same colours as Now Playing's scrubber, as one 2 pt line: white for played,
    /// grey for downloaded ahead, so the buffer is visible on every screen, not only Now Playing.
    private var progressLine: some View {
        // Before the playlist loads the player doesn't know the length; tracks.json does.
        let duration = engine.duration > 0 ? engine.duration : track.durationSeconds
        return GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .leading) {
                Theme.notLoaded
                Theme.buffered.frame(width: width * fraction(engine.bufferedUntil, of: duration))
                Theme.primaryText.frame(width: width * fraction(engine.elapsed, of: duration))
            }
        }
        .frame(height: 2)
        .accessibilityHidden(true) // Now Playing's scrubber carries the position for VoiceOver
    }

    private func fraction(_ seconds: Double, of duration: Double) -> CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(seconds / duration, 0), 1))
    }
}

#Preview {
    MiniPlayerView(track: .sample, open: {})
        .environment(PlayerEngine())
        .padding()
        .background(Theme.background)
}
