import SwiftUI

struct NowPlayingView: View {
    @Environment(PlayerEngine.self) private var engine
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    /// How far the screen has been pulled down by a swipe; 0 when it's not being dragged.
    @State private var dragOffset: CGFloat = 0
    /// What to show before anything plays; once a song is playing, the engine's track wins.
    let track: Track

    private var shown: Track { engine.currentTrack ?? track }
    // Before the playlist loads the player doesn't know the length; tracks.json does.
    private var duration: Double { engine.duration > 0 ? engine.duration : shown.durationSeconds }

    var body: some View {
        VStack(spacing: 28) {
            closeButton
            Spacer(minLength: 0)
            // A double tap on the cover opens the hidden 3D sleeve (Dec 18).
            CoverStage(track: shown) { artwork }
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
        .offset(y: dragOffset)
        .gesture(swipeToClose)
        // The screen paints its own black above, so the presentation itself can be clear:
        // that way the Library shows through while the screen is pulled down.
        .presentationBackground(.clear)
        // VoiceOver's "escape" gesture (two-finger scrub) closes it too, like the chevron.
        .accessibilityAction(.escape) { dismiss() }
        .preferredColorScheme(.dark)
    }

    // Swipe down anywhere to close, as in Spotify and Apple Music. The screen follows the finger;
    // let go far enough down, or with a quick flick, and it closes, otherwise it springs back.
    // The two distances are tuned by feel on the device, not taken from a source. The scrubber
    // keeps working: a drag that starts on it belongs to the scrubber, not to this gesture.
    private var swipeToClose: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                // Only downwards: pulling up has nowhere to go.
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > 200 || value.predictedEndTranslation.height > 200 {
                    dismiss()
                } else {
                    withAnimation(.spring(duration: 0.3)) { dragOffset = 0 }
                }
            }
    }

    private var artwork: some View {
        // 400 pt is about the widest the cover gets on an iPhone; the cache never decodes past the
        // picture's own 600 px, so asking a little more than needed costs nothing.
        CoverImage(url: shown.artworkURL, pointSize: 400) {
            // While loading, and for songs whose cover isn't published yet.
            ZStack {
                Theme.card
                Image(systemName: "music.note")
                    .font(.system(size: 72))
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true) // decorative: VoiceOver reads the title and artist instead
    }

    // Now Playing covers the whole screen, so the chevron is the way back to the Library.
    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.down")
                .font(.title3.weight(.semibold))
                .frame(width: 44, height: 44)
        }
        .foregroundStyle(Theme.primaryText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("Close Now Playing")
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

            if settings.showsQualityBadge, let kbps = engine.qualityKbps {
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
            Button { engine.previous() } label: {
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

            // Greyed out on the last song of the list: there's no repeat (yet).
            Button { engine.next() } label: {
                Image(systemName: "forward.end.fill").frame(width: 44, height: 44)
            }
            .disabled(!engine.hasNext)
            // Our explicit white color overrides SwiftUI's automatic dimming, so dim by hand.
            .opacity(engine.hasNext ? 1 : 0.3)
            .accessibilityLabel("Next")
        }
        .font(.system(size: 28))
        .foregroundStyle(Theme.primaryText)
    }

    /// Errors and "Buffering" always show: they explain why there's no sound. The numbers are
    /// optional (Settings › On screen).
    private var statusLine: some View {
        VStack(spacing: 4) {
            Group {
                if let error = engine.errorMessage {
                    Text("\(error) · tap play to retry")
                        .foregroundStyle(.red)
                } else if engine.isBuffering {
                    Text(engine.waitingReason ?? "Loading…")
                        .foregroundStyle(Theme.secondaryText)
                } else if engine.currentTrack != nil, settings.showsPlaybackStats {
                    Text("Buffered \(Int(engine.bufferedAhead)) s ahead")
                        .foregroundStyle(Theme.accent)
                }
            }
            if engine.currentTrack != nil, settings.showsPlaybackStats {
                // Orange: the adaptive buffer at work, the learning goal made visible. It stays
                // on screen during a stall too. Data used stays here until the Lab exists.
                Group {
                    Text("Target \(bufferTargetLabel) · \(engine.bytesDownloaded.formatted(.byteCount(style: .file))) downloaded")
                    // Tap-to-sound (decided Dec 18), the number prefetching has to bring down. The line
                    // keeps its place while there's no number yet, so the screen doesn't jump when it appears.
                    // Verbatim: a plain Text formats the number for the phone's region, and showed
                    // "1.078 ms" in the simulator (Dec 18).
                    // Always says how much was prefetched (Dec 19), so the cases can be compared at a glance.
                    Text(verbatim: "Tap to sound \(tapToSoundMilliseconds ?? 0) ms" + " · \(headStartLabel)")
                        .opacity(tapToSoundMilliseconds == nil ? 0 : 1)
                        .accessibilityHidden(tapToSoundMilliseconds == nil)
                }
                .foregroundStyle(Theme.accent)
            }
        }
        .font(.footnote.monospacedDigit())
        .frame(minHeight: 40)
    }

    /// Whole milliseconds, with no thousands separator: "1.234 ms" would read as one and a bit.
    private var tapToSoundMilliseconds: Int? {
        engine.tapToSound.map { Int(($0 / .milliseconds(1)).rounded()) }
    }

    private var headStartLabel: String {
        switch engine.headStart {
        case .full: "prefetched"
        case .partial: "partly prefetched"
        case .none: "not prefetched"
        }
    }

    private var bufferTargetLabel: String {
        switch engine.bufferTarget {
        case .ahead(let seconds): "\(Int(seconds)) s ahead"
        case .restOfSong(.listened): "whole song"
        case .restOfSong(.stalled): "whole song (after a stall)"
        case .systemDecides: "set by iOS"
        }
    }
}

#Preview {
    NowPlayingView(track: .sample)
        .environment(PlayerEngine())
        .environment(ArtworkCache())
        .environment(AppSettings())
}
