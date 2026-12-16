import Foundation
import Observation

/// The song list. tracks.json comes from GitHub Pages, and the last good copy is kept on the phone,
/// so every launch after the first shows the list at once, even offline, while a fresh copy loads.
@MainActor
@Observable
final class TrackCatalog {
    private(set) var tracks: [Track] = []
    /// Set only when there's no list at all to show: a first launch without a connection.
    private(set) var errorMessage: String?
    /// The latest check couldn't reach GitHub, so the saved list is what's on screen.
    private(set) var isOffline = false

    // Launch timing, measured from the catalog's creation, which happens as the app starts.
    // On a first launch the intro should hide the download (decided Dec 16); later launches
    // don't wait at all, because the saved list is shown at once.
    private(set) var startedWithSavedList = false
    private(set) var downloadTime: Duration?
    private(set) var introEndTime: Duration?

    private static let url = URL(string: "https://silvematt.github.io/academy-music-cdn/tracks.json")!
    @ObservationIgnored private let createdAt = ContinuousClock.now
    // Application Support, not Caches: iOS may empty Caches when storage runs low,
    // and then an offline launch would have no list.
    @ObservationIgnored private let savedCopy = URL.applicationSupportDirectory.appending(path: "tracks.json")
    @ObservationIgnored private var isRefreshing = false

    init() {
        // One small file (about 30 KB for 61 songs), read before the first frame so the list is already there.
        if let data = try? Data(contentsOf: savedCopy),
           let saved = try? JSONDecoder().decode([Track].self, from: data) {
            tracks = saved
            startedWithSavedList = true
        }
        // Start now rather than when a screen appears: the download then runs during
        // iOS's launch zoom and the intro.
        Task { await refresh() }
    }

    /// Downloads the list and keeps it if anything changed. Also called by pull to refresh.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            // Standard HTTP caching: GitHub Pages lets iOS reuse the file for 10 minutes; after that
            // iOS asks whether it changed and gets a tiny "304 Not Modified" when it hasn't.
            // New songs appear within 10 minutes, for almost no data.
            let (data, response) = try await URLSession.shared.data(from: Self.url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let fresh = try JSONDecoder().decode([Track].self, from: data)
            if downloadTime == nil { downloadTime = ContinuousClock.now - createdAt }
            errorMessage = nil
            isOffline = false
            // Only a real change redraws the list and rewrites the saved copy.
            if fresh != tracks {
                tracks = fresh
                save(data)
            }
        } catch {
            if tracks.isEmpty {
                errorMessage = "Couldn't load the songs. Check the connection and try again."
            } else {
                isOffline = true
            }
        }
    }

    /// Called by the app when the launch intro has faded, to compare with the download time.
    func introDidEnd() {
        if introEndTime == nil { introEndTime = ContinuousClock.now - createdAt }
    }

    private func save(_ data: Data) {
        // A failed save only costs the instant list at the next launch, so it isn't reported.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: savedCopy, options: .atomic)
    }
}
