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
    /// From app start to GitHub's answer: the whole list, or "unchanged".
    private(set) var checkTime: Duration?
    private(set) var introEndTime: Duration?

    private static let url = URL(string: "https://silvematt.github.io/academy-music-cdn/tracks.json")!
    /// The saved list's fingerprint (its HTTP ETag), to ask GitHub "has it changed since this version?".
    private static let etagKey = "tracksETag"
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

    /// Asks GitHub whether the list changed and keeps the new one if it did. Runs at launch and on
    /// pull to refresh.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            // Ask GitHub every time instead of letting iOS reuse its copy for the 10 minutes Pages
            // allows: with that, a removed song stayed in the list after relaunches (Dec 16).
            // The fingerprint keeps it cheap: when nothing changed, GitHub answers "304 Not Modified"
            // with no list attached (0 bytes, measured Dec 16) instead of sending the full ~29 KB.
            var request = URLRequest(url: Self.url)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            // Only with a list on screen: "unchanged" means nothing when there's no list to keep.
            if !tracks.isEmpty, let etag = UserDefaults.standard.string(forKey: Self.etagKey) {
                request.setValue(etag, forHTTPHeaderField: "If-None-Match")
            }
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            switch http.statusCode {
            case 304:
                break // unchanged: the list on screen is current
            case 200:
                let fresh = try JSONDecoder().decode([Track].self, from: data)
                // Only a real change redraws the list and rewrites the saved copy.
                if fresh != tracks {
                    tracks = fresh
                    save(data)
                }
                UserDefaults.standard.set(http.value(forHTTPHeaderField: "ETag"), forKey: Self.etagKey)
            default:
                throw URLError(.badServerResponse)
            }
            if checkTime == nil { checkTime = ContinuousClock.now - createdAt }
            errorMessage = nil
            isOffline = false
        } catch {
            if tracks.isEmpty {
                errorMessage = "Couldn't load the songs. Check the connection and try again."
            } else {
                isOffline = true
            }
        }
    }

    /// Called by the app when the launch intro has faded, to compare with the check time.
    func introDidEnd() {
        if introEndTime == nil { introEndTime = ContinuousClock.now - createdAt }
    }

    private func save(_ data: Data) {
        // A failed save only costs the instant list at the next launch, so it isn't reported.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: savedCopy, options: .atomic)
    }
}
