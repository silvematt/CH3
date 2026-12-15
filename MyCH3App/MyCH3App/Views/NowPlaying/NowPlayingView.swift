import SwiftUI

struct NowPlayingView: View {
    @Environment(PlayerEngine.self) private var engine
    /// What to show before anything plays; once a song is playing, the engine's track wins.
    let track: Track

    private var shown: Track { engine.currentTrack ?? track }
    // Before the playlist loads the player doesn't know the length; tracks.json does.
    private var duration: Double { engine.duration > 0 ? engine.duration : shown.durationSeconds }

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 0)
            artwork
            titles
            BufferedScrubber(
                elapsed: engine.elapsed,
                duration: duration,
                loadedRanges: engine.loadedRanges,
                onSeek: { engine.seek(to: $0) }
            )
            controls
            statusLine
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.nowPlayingBackground)
        .preferredColorScheme(.dark)
    }

    private var artwork: some View {
        AsyncImage(url: shown.artworkURL) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                // While loading, and for songs whose cover isn't published yet.
                ZStack {
                    Theme.card
                    Image(systemName: "music.note")
                        .font(.system(size: 72))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true) // decorative: VoiceOver reads the title and artist instead
    }

    private var titles: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(shown.title)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.primaryText)
                Text(shown.artist)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let kbps = engine.qualityKbps {
                qualityBadge(kbps)
            }
        }
    }

    // Orange: the live bitrate is part of the learning goal. It changes on its own
    // when AVPlayer switches quality level, so the number rolls instead of jumping.
    private func qualityBadge(_ kbps: Int) -> some View {
        Text("\(kbps) kbps")
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
            .contentTransition(.numericText())
            .animation(.default, value: kbps)
            .accessibilityLabel("Streaming quality, \(kbps) kilobits per second")
    }

    private var controls: some View {
        HStack(spacing: 48) {
            // Until the queue exists, "previous" restarts the song, as most players do
            // once a song has been playing for a few seconds.
            Button { engine.seek(to: 0) } label: {
                Image(systemName: "backward.end.fill").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Previous")

            Button {
                if engine.wantsToPlay { engine.pause() } else { engine.play(shown) }
            } label: {
                ZStack {
                    Circle().fill(Theme.primaryText)
                    if engine.isBuffering {
                        ProgressView().tint(.black)
                    } else {
                        Image(systemName: engine.wantsToPlay ? "pause.fill" : "play.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.black)
                    }
                }
                .frame(width: 72, height: 72)
            }
            .accessibilityLabel(engine.wantsToPlay ? "Pause" : "Play")

            // Needs the queue (Library milestone).
            Button {} label: {
                Image(systemName: "forward.end.fill").frame(width: 44, height: 44)
            }
            .disabled(true)
            // Our explicit white color overrides SwiftUI's automatic dimming, so dim by hand.
            .opacity(0.3)
            .accessibilityLabel("Next")
        }
        .font(.system(size: 28))
        .foregroundStyle(Theme.primaryText)
    }

    private var statusLine: some View {
        Group {
            if let error = engine.errorMessage {
                Text("\(error) · tap play to retry")
                    .foregroundStyle(.red)
            } else if engine.isBuffering {
                Text(engine.waitingReason ?? "Loading…")
                    .foregroundStyle(Theme.secondaryText)
            } else if engine.currentTrack != nil {
                // Orange: this is the learning goal, made visible. Data used stays here
                // until the Lab exists, so the adaptive buffer's effect can be seen.
                Text("Buffered \(Int(engine.bufferedAhead)) s ahead · \(engine.bytesDownloaded.formatted(.byteCount(style: .file))) downloaded")
                    .foregroundStyle(Theme.accent)
            }
        }
        .font(.footnote.monospacedDigit())
        .frame(minHeight: 20)
    }
}

#Preview {
    NowPlayingView(track: .september)
        .environment(PlayerEngine())
}
