import SwiftUI

/// The first screen: every song in the catalog. Tapping a song plays it; tapping the loaded song
/// again, or the mini-player at the bottom, opens Now Playing.
struct LibraryView: View {
    @Environment(TrackCatalog.self) private var catalog
    @Environment(PlayerEngine.self) private var engine
    @Environment(ArtworkCache.self) private var artwork
    @Environment(Prefetcher.self) private var prefetcher
    @Environment(AppSettings.self) private var settings
    @Environment(\.displayScale) private var displayScale
    /// The song whose Now Playing screen is open; nil while it's closed.
    @State private var nowPlaying: Track?
    @State private var showsPrefetchNote = false
    @State private var showsSettings = false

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
            // My design (Dec 18): when the network keeps prefetching off, a yellow icon says so, and a
            // tap says why. Yellow, not the orange accent: it's a warning, not a measurement. Since
            // Dec 19 it stands left of the gear, which keeps its place in the corner.
            .toolbar {
                if settings.showsNetworkWarning, prefetcher.pauseReason != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showsPrefetchNote = true } label: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.yellow)
                        }
                        .accessibilityLabel("Prefetching off")
                        .accessibilityHint("Shows why")
                    }
                    // From iOS 26 neighbouring buttons share one glass background, which made the
                    // warning look like part of Settings. The spacer gives each its own.
                    if #available(iOS 26.0, *) {
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(Theme.primaryText)
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .alert("Prefetching off", isPresented: $showsPrefetchNote, presenting: prefetcher.pauseReason) { _ in
                Button("OK", role: .cancel) {}
            } message: { reason in
                Text(prefetchNote(reason))
            }
            // In the safe-area inset, not on top: the list then stops above the bar, so the last
            // songs and the footer can still scroll into view instead of hiding behind it.
            .safeAreaInset(edge: .bottom) {
                if let track = engine.currentTrack {
                    MiniPlayerView(track: track) { nowPlaying = track }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        // Solid down to the screen's bottom edge, so songs don't show through
                        // around the bar and under the home indicator.
                        .background(Theme.background)
                }
            }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(item: $nowPlaying) { track in
            NowPlayingView(track: track)
                .environment(engine)
                .environment(artwork)
                .environment(settings)
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView()
                .environment(settings)
                .environment(artwork)
                .environment(catalog)
        }
    }

    private var songList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(Array(catalog.tracks.enumerated()), id: \.element.id) { index, track in
                    TrackRow(
                        track: track,
                        playback: playback(of: track),
                        prefetched: settings.showsPrefetchBars ? prefetcher.seconds[track.id] : nil,
                        select: { select(track) }
                    )
                    // Narrower insets than the default, because each row now has its own inner
                    // padding: that keeps the playing song's outline clear of its cover and text.
                    .listRowInsets(EdgeInsets(top: 2, leading: 12, bottom: 2, trailing: 12))
                    .listRowBackground(Theme.background)
                    .listRowSeparator(.hidden)
                    // The list builds rows as they come on screen, so these tell the prefetcher
                    // which songs are visible.
                    .onAppear {
                        prefetchCovers(after: index)
                        prefetcher.rowAppeared(track, at: index)
                    }
                    .onDisappear { prefetcher.rowDisappeared(track.id) }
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

    private func select(_ track: Track) {
        // A new song only plays, so picking songs stays in the list. A second tap on the loaded
        // song opens Now Playing, playing or paused, and leaves playback alone (decided Dec 16);
        // play/pause lives in the mini-player and Now Playing (decided Dec 17).
        if engine.currentTrack?.id == track.id {
            nowPlaying = track
        } else {
            // The list as shown becomes the queue for next and previous.
            engine.play(track, in: catalog.tracks)
        }
    }

    /// When a row appears, the covers of the next rows start loading, so they're ready before they
    /// scroll into view. 10 rows is about one screen ahead: our choice, not a measured number.
    private func prefetchCovers(after index: Int) {
        let next = catalog.tracks.dropFirst(index + 1).prefix(10).map(\.artworkURL)
        artwork.prefetch(next, pixelSize: Int((TrackRow.coverSize * displayScale).rounded(.up)))
    }

    /// Only the loaded song has a playback state; every other row has none.
    private func playback(of track: Track) -> TrackRow.Playback? {
        guard engine.currentTrack?.id == track.id else { return nil }
        if engine.isBuffering { return .loading }
        return engine.wantsToPlay ? .playing : .paused
    }

    // Orange: launch timing is part of the learning goal. It moves to the Lab once that exists.
    // The numbers are optional (Settings › On screen).
    private var footer: some View {
        VStack(spacing: 4) {
            Text("\(catalog.tracks.count) songs")
                .foregroundStyle(Theme.secondaryText)
            if settings.showsLibraryNumbers {
                Group {
                    if catalog.startedWithSavedList { Text("Saved list shown at once") }
                    Text(timingLine)
                    Text(coversLine)
                    Text(prefetchLine)
                    if let prefetchTimes { Text(prefetchTimes) }
                }
                .foregroundStyle(Theme.accent)
            }
            if catalog.isOffline {
                Text("Offline: showing the saved list")
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .font(.footnote.monospacedDigit())
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    /// First launch: every cover downloaded once. Later launches: all read from the phone.
    private var coversLine: String {
        let kb = (Double(artwork.bytesDownloaded) / 1000).rounded()
        return "Covers: \(artwork.downloads) downloaded (\(Int(kb)) KB) · \(artwork.readsFromDisk) from the phone"
    }

    private func prefetchNote(_ reason: Prefetcher.PauseReason) -> String {
        switch reason {
        case .noConnection:
            "Prefetching was not performed because there's no internet connection. It starts again when you're back online."
        case .lowDataMode:
            "Prefetching was not performed because Low Data Mode is on. It starts again when the network changes."
        case .mobileData:
            "Prefetching was not performed because you're on mobile data or a hotspot, to save your data. You can allow it in Settings."
        }
    }

    /// Smart prefetching since launch: songs ready and the data they took, how many were then
    /// played (the hit rate), and the waiting players holding songs right now.
    private var prefetchLine: String {
        let kb = Int((Double(prefetcher.bytes) / 1000).rounded())
        return "Prefetched \(prefetcher.songsReady) (\(kb) KB) · \(prefetcher.hits) played · \(prefetcher.waitingCount) waiting"
    }

    /// How long a song takes to have its first 6 s: the first one alone (the network measurement),
    /// then the middle value of all of them.
    private var prefetchTimes: String? {
        guard let first = prefetcher.firstReadyTime else { return nil }
        let sorted = prefetcher.readyTimes.sorted()
        let median = sorted[sorted.count / 2]
        return "First song ready in \(milliseconds(first)) ms alone · typical \(milliseconds(median)) ms"
    }

    private func milliseconds(_ duration: Duration) -> Int {
        Int((duration / .milliseconds(1)).rounded())
    }

    private var timingLine: String {
        var parts: [String] = []
        // With a saved list, GitHub usually answers "unchanged"; without one, it sends the whole list.
        if catalog.startedWithSavedList {
            parts.append(catalog.checkTime.map { "Checked GitHub in \(milliseconds($0)) ms" } ?? "Checking GitHub…")
        } else {
            parts.append(catalog.checkTime.map { "List downloaded in \(milliseconds($0)) ms" } ?? "Downloading list…")
        }
        if let intro = catalog.introEndTime { parts.append("intro ended at \(milliseconds(intro)) ms") }
        return parts.joined(separator: " · ")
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

/// One song: cover, title, artist, length. The loaded song also gets an animated orange waveform,
/// an orange title and an orange outline.
private struct TrackRow: View {
    enum Playback { case playing, loading, paused }

    let track: Track
    /// nil for every song except the loaded one.
    let playback: Playback?
    /// Seconds of the song's start already prefetched, 0 to 6; nil if it isn't being prefetched.
    let prefetched: Double?
    let select: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isCurrent: Bool { playback != nil }

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                cover
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        // Orange like the outline, so the playing song reads at a glance (Dec 17).
                        .foregroundStyle(isCurrent ? Theme.accent : Theme.primaryText)
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondaryText)
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                // Left of the length, so the lengths of all rows stay in one column.
                if isCurrent {
                    nowPlayingIcon
                } else if let prefetched {
                    prefetchBar(prefetched)
                }
                Text(track.durationSeconds.minuteSecond)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.secondaryText)
            }
            // The whole area is the tap target, empty space included, not only the text.
            .contentShape(Rectangle())
        }
        // Plain: the default list style would tint the row and flash it grey on every tap.
        .buttonStyle(.plain)
        .accessibilityValue(accessibilityState)
        // Every row gets the same padding, so the outline below doesn't shift the playing row.
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        // The playing song gets an orange outline as well as the icon, so it stands out at a glance
        // (decided Dec 16, an exception to keeping orange for the learning goal).
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.accent, lineWidth: 1.5)
                .opacity(isCurrent ? 1 : 0)
        }
    }

    /// Orange bars that light up in turn while the song plays, and hold still while it's paused or
    /// loading. It replaced a speaker, which could be read as a mute button (decided Dec 17).
    /// With Reduce Motion on it stays still, and playing or paused is read out by VoiceOver instead.
    private var nowPlayingIcon: some View {
        let animates = playback == .playing && !reduceMotion
        return ZStack {
            // The still icon is always there underneath; only its opacity changes. On pause it fades
            // in (0.25 s, a feel choice) instead of popping up fully orange; when playing starts it
            // hides at once. Swapping two icons with a transition didn't fade (measured Dec 17).
            Image(systemName: "waveform")
                .opacity(animates ? 0 : 1)
                .animation(animates ? nil : .easeOut(duration: 0.25), value: animates)
            // The moving bars only exist while playing, so pausing removes them on the spot: a symbol
            // animation that's merely switched off finishes its current round first (Dec 17).
            if animates {
                Image(systemName: "waveform")
                    .symbolEffect(.variableColor.iterative.reversing)
            }
        }
        .foregroundStyle(Theme.accent)
        .accessibilityHidden(true) // the row's value already says playing or paused
    }

    /// Prefetching made visible (decided Dec 18): how much of the song's first 6 s is already on the
    /// phone, filling live as it downloads. Grey like the buffered part of the scrubber, because it's
    /// the same thing: audio downloaded ahead.
    private func prefetchBar(_ seconds: Double) -> some View {
        let fraction = min(1, max(0, seconds / Prefetcher.target))
        return Capsule()
            .fill(Theme.notLoaded)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(Theme.buffered)
                    .frame(width: Self.barWidth * fraction)
            }
            .frame(width: Self.barWidth, height: 4)
            .animation(.linear(duration: 0.2), value: fraction)
            .accessibilityHidden(true) // the row's value says "Prefetched" instead
    }

    private static let barWidth: CGFloat = 28

    private var accessibilityState: String {
        switch playback {
        case .playing: "Playing"
        case .loading: "Loading"
        case .paused: "Paused"
        case nil: (prefetched ?? 0) >= Prefetcher.target ? "Prefetched" : ""
        }
    }

    static let coverSize: CGFloat = 48

    private var cover: some View {
        CoverImage(url: track.artworkURL, pointSize: Self.coverSize) { Theme.card }
            .frame(width: Self.coverSize, height: Self.coverSize)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

#Preview {
    LibraryView()
        .environment(TrackCatalog())
        .environment(PlayerEngine())
        .environment(ArtworkCache())
        .environment(Prefetcher(network: NetworkMonitor(), settings: AppSettings()))
        .environment(AppSettings())
}
