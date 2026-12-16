import SwiftUI

/// The first screen: every song in the catalog. Tapping one plays it and opens Now Playing.
/// The mini-player, next/previous and the artwork cache come in the next steps.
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
        List {
            ForEach(catalog.tracks) { track in
                Button { open(track) } label: {
                    TrackRow(track: track, isCurrent: engine.currentTrack?.id == track.id)
                }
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
    }

    private func open(_ track: Track) {
        // For the song already loaded, play() resumes instead of starting over.
        engine.play(track)
        nowPlaying = track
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
        if catalog.startedWithSavedList { parts.append("Saved list shown at once") }
        parts.append(catalog.downloadTime.map { "list downloaded in \(seconds($0))" } ?? "downloading list…")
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

/// One song: cover, title, artist, length.
private struct TrackRow: View {
    let track: Track
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: track.artworkURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Theme.card
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .foregroundStyle(Theme.primaryText)
                Text(track.artist)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            if isCurrent {
                Image(systemName: "speaker.wave.2.fill")
                    .foregroundStyle(Theme.primaryText)
            }
            Text(track.durationSeconds.minuteSecond)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Theme.secondaryText)
        }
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
        // The whole row is the tap target, not only the text.
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityValue(isCurrent ? "Now playing" : "")
    }
}

#Preview {
    LibraryView()
        .environment(TrackCatalog())
        .environment(PlayerEngine())
}
