import SwiftUI

/// The first screen: every song in the catalog. Tapping one plays it and opens Now Playing.
/// The mini-player and the artwork cache come in the next steps.
struct LibraryView: View {
    @Environment(TrackCatalog.self) private var catalog
    @Environment(PlayerEngine.self) private var engine
    /// The song whose Now Playing screen is open; nil while it's closed.
    @State private var nowPlaying: Track?

    var body: some View {
        NavigationStack {
            Group {
                if !catalog.tracks.isEmpty {
                    songList
                } else if let error = catalog.errorMessage {
                    failed(error)
                } else {
                    ProgressView("Loading songs…")
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Library")
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(item: $nowPlaying) { track in
            NowPlayingView(track: track)
                .environment(engine)
        }
    }

    private var songList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(catalog.tracks) { track in
                    TrackRow(
                        track: track,
                        playback: playback(of: track),
                        open: { open(track) },
                        togglePlayback: { togglePlayback(track) }
                    )
                    // Narrower insets than the default, because each row now has its own inner
                    // padding: that keeps the playing song's outline clear of its cover and text.
                    .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                    .listRowBackground(Theme.background)
                    .listRowSeparator(.hidden)
                }
                footer
                    .listRowBackground(Theme.background)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // Pull down to check for new songs now, instead of at the next launch.
            .refreshable { await catalog.refresh() }
            // Next, previous and auto-advance change the song while Now Playing hides the list.
            // As Now Playing closes, bring the playing song to the middle, so the list comes back
            // to where the music is, not to where it started. Only then, never while the list is
            // on screen: scrolling on its own would move the list under a browsing finger.
            .onChange(of: nowPlaying) { opened, current in
                guard current == nil, let opened, let playing = engine.currentTrack,
                      playing.id != opened.id else { return }
                proxy.scrollTo(playing.id, anchor: .center)
            }
        }
    }

    private func open(_ track: Track) {
        // The list as shown becomes the queue for next and previous. For the song
        // already loaded, play resumes instead of starting over.
        engine.play(track, in: catalog.tracks)
        nowPlaying = track
    }

    /// Only the loaded song has a playback state; every other row has none.
    private func playback(of track: Track) -> TrackRow.Playback? {
        guard engine.currentTrack?.id == track.id else { return nil }
        if engine.isBuffering { return .loading }
        return engine.wantsToPlay ? .playing : .paused
    }

    /// Play/pause from the list, without opening Now Playing.
    private func togglePlayback(_ track: Track) {
        if engine.wantsToPlay { engine.pause() } else { engine.play(track) }
    }

    // Orange: launch timing is part of the learning goal. It moves to the Lab once that exists.
    private var footer: some View {
        VStack(spacing: 4) {
            Text("\(catalog.tracks.count) songs")
                .foregroundStyle(Theme.secondaryText)
            Text(timingLine)
                .foregroundStyle(Theme.accent)
            if catalog.isOffline {
                Text("Offline: showing the saved list")
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .font(.footnote.monospacedDigit())
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    private var timingLine: String {
        var parts: [String] = []
        // With a saved list, GitHub usually answers "unchanged"; without one, it sends the whole list.
        if catalog.startedWithSavedList {
            parts.append("Saved list shown at once")
            parts.append(catalog.checkTime.map { "checked GitHub in \(seconds($0))" } ?? "checking GitHub…")
        } else {
            parts.append(catalog.checkTime.map { "list downloaded in \(seconds($0))" } ?? "downloading list…")
        }
        if let intro = catalog.introEndTime { parts.append("intro ended at \(seconds(intro))") }
        return parts.joined(separator: " · ")
    }

    private func seconds(_ duration: Duration) -> String {
        let (whole, fraction) = duration.components
        return String(format: "%.2f s", Double(whole) + Double(fraction) / 1e18)
    }

    private func failed(_ message: String) -> some View {
        VStack(spacing: 16) {
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.secondaryText)
            Button("Try again") {
                Task { await catalog.refresh() }
            }
            .buttonStyle(.bordered)
            .tint(Theme.primaryText)
        }
        .padding(32)
    }
}

/// One song: cover, title, artist, length. The loaded song also gets a speaker icon,
/// a play/pause button and an orange outline.
private struct TrackRow: View {
    enum Playback { case playing, loading, paused }

    let track: Track
    /// nil for every song except the loaded one.
    let playback: Playback?
    let open: () -> Void
    let togglePlayback: () -> Void

    private var isCurrent: Bool { playback != nil }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: open) {
                HStack(spacing: 12) {
                    cover
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .foregroundStyle(Theme.primaryText)
                        Text(track.artist)
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(track.durationSeconds.minuteSecond)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.secondaryText)
                }
                // The whole area is the tap target, empty space included, not only the text.
                .contentShape(Rectangle())
            }
            .accessibilityValue(isCurrent ? "Now playing" : "")

            if let playback {
                Image(systemName: playback == .paused ? "speaker.fill" : "speaker.wave.2.fill")
                    .foregroundStyle(Theme.primaryText)
                    .padding(.leading, 8)
                    .accessibilityHidden(true) // the row already says "Now playing"
                Button(action: togglePlayback) {
                    Group {
                        if playback == .loading {
                            ProgressView().tint(Theme.primaryText)
                        } else {
                            Image(systemName: playback == .paused ? "play.fill" : "pause.fill")
                                .font(.title3)
                                .foregroundStyle(Theme.primaryText)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(playback == .paused ? "Play \(track.title)" : "Pause \(track.title)")
            }
        }
        // Two buttons in one list row: with the default style the whole row would act as one
        // button and every tap would open Now Playing. The plain style keeps them separate.
        .buttonStyle(.plain)
        // Every row gets the same padding, so the outline below doesn't shift the playing row.
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        // The playing song gets an orange outline as well as the speaker icon, so it stands out
        // at a glance (decided Dec 16, an exception to keeping orange for the learning goal).
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.accent, lineWidth: 1.5)
                .opacity(isCurrent ? 1 : 0)
        }
    }

    private var cover: some View {
        AsyncImage(url: track.artworkURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Theme.card
        }
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

#Preview {
    LibraryView()
        .environment(TrackCatalog())
        .environment(PlayerEngine())
}
