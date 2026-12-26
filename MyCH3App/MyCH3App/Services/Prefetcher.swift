import AVFoundation
import Observation

/// Smart prefetching, second version (decided Dec 18): every song on the Library's screen gets a
/// paused, muted "waiting player" that downloads the song's start. When that song is tapped, the
/// engine takes the waiting player itself and plays it.
///
/// Why a whole player per song: downloaded audio stays inside the player that downloaded it.
/// Tested Dec 18 in the simulator with the server switched off: a waiting player played its own
/// song after 37 ms, up to the 12 s it had; a new player on a song another player had loaded (the
/// first attempt's way) never played. Apple's engineer says the same: "As long as the
/// AVPlayerItem remains as the active item on the AVPlayer, it should retain its buffers."
///
/// Not on every network (decided Dec 18): never without a connection, in Low Data Mode or on mobile
/// data. The Library then shows a yellow icon with the reason (`pauseReason`). A rule for networks
/// that are too slow waits for measurements on the iPhone.
///
/// Settings can turn it off or allow mobile data (Dec 19), and choose the quality it loads (Dec 26).
@MainActor
@Observable
final class Prefetcher {
    /// The song's first 6-second piece: enough to start, and what the Library's bars count up to.
    /// The player always takes two pieces, 12 s, whatever it's asked for (seen Dec 18 in the
    /// server's log), so 6 s is both what we ask for and what counts as ready.
    static let target: Double = 6
    /// The most waiting players at once: every song on screen (about 12), plus songs that scrolled
    /// away, the one that left first released first. Our choice: 24 worked in the simulator
    /// (Dec 18: about 20 MB, none failed, twice). Apple's engineer advises 4 to 6, but for video.
    /// To check on the iPhone.
    static let maxWaiting = 24

    /// Why the network keeps prefetching off right now.
    enum PauseReason: Equatable {
        case noConnection
        case lowDataMode
        case mobileData
    }

    /// How much of a song's first 6 s was on the phone when it was tapped (Dec 19). A half-loaded song
    /// had a head start, so counting it as not prefetched would make that group look faster.
    enum HeadStart {
        case full, partial, none
    }

    // MARK: What the Library shows

    /// The network's reason for no prefetching, behind the yellow icon; nil when there's none, and
    /// when it's switched off in Settings: that's a choice, not something to warn about.
    private(set) var pauseReason: PauseReason?
    /// Seconds of each song's start already downloaded, 0 to 6: the bars in the rows.
    private(set) var seconds: [Track.ID: Double] = [:]
    /// Songs whose first 6 s arrived, since launch.
    private(set) var songsReady = 0
    /// Ready songs that were then played: hit rate = hits ÷ songsReady.
    private(set) var hits = 0
    /// Everything the waiting players downloaded, since launch, from their access logs.
    private(set) var bytes: Int64 = 0
    private(set) var waitingCount = 0
    /// How long the first song, prefetched alone, took to have its 6 s: the network's speed, as
    /// prefetching itself feels it (decided Dec 18). A speed in Mbps would mislead: downloads this
    /// small read far below what the connection can do (2–4 Mbps on the Mac's fast Wi-Fi, Dec 18).
    private(set) var firstReadyTime: Duration?
    /// Every song's time to ready this launch; after the first, up to 3 load at once.
    private(set) var readyTimes: [Duration] = []

    // MARK: Bookkeeping

    @ObservationIgnored private let network: NetworkMonitor
    @ObservationIgnored private let settings: AppSettings
    /// The network and the switches as last seen, so only a real change starts or stops anything.
    @ObservationIgnored private var lastRules: Rules?
    /// Rows on screen, with their place in the list, so songs are prefetched from the top down.
    @ObservationIgnored private var visible: [Track.ID: (track: Track, index: Int)] = [:]
    @ObservationIgnored private var waiting: [Track.ID: Waiting] = [:] {
        didSet { waitingCount = waiting.count }
    }
    /// The song the engine has: it's already playing, so it isn't prefetched.
    @ObservationIgnored private var current: Track.ID?
    /// Songs whose prefetch failed: not tried again during this launch.
    @ObservationIgnored private var failed: Set<Track.ID> = []
    @ObservationIgnored private var songBytes: [Track.ID: Int64] = [:]
    @ObservationIgnored private var releasedBytes: Int64 = 0
    @ObservationIgnored private var settleTask: Task<Void, Never>?

    private struct Waiting {
        let player: AVQueuePlayer
        let observations: [NSKeyValueObservation]
        let startedAt: ContinuousClock.Instant
        var isReady = false
        /// When the row scrolled away; nil while it's on screen.
        var leftScreen: ContinuousClock.Instant?
    }

    /// Everything that decides whether prefetching may run.
    private struct Rules: Equatable {
        var isEnabled: Bool
        var allowsMobileData: Bool
        var quality: AudioQuality
        var status: NetworkMonitor.Status?
    }

    init(network: NetworkMonitor, settings: AppSettings) {
        self.network = network
        self.settings = settings
        watchRules()
    }

    // MARK: What the Library tells us

    func rowAppeared(_ track: Track, at index: Int) {
        visible[track.id] = (track, index)
        waiting[track.id]?.leftScreen = nil
        startWhenSettled()
    }

    func rowDisappeared(_ id: Track.ID) {
        visible[id] = nil
        if let song = waiting[id] {
            // Still loading: stop, so scrolling past doesn't download songs nobody saw.
            // Ready: keep it while there's room, in case the list scrolls back.
            if song.isReady { waiting[id]?.leftScreen = .now } else { release(id) }
        }
        startWhenSettled()
    }

    // MARK: What the engine asks

    /// Called for every new song the engine plays. If the song has a waiting player, the engine
    /// gets that player, with what it downloaded.
    func handOver(_ track: Track) -> (player: AVQueuePlayer, headStart: HeadStart)? {
        current = track.id
        // The song played before may now be prefetched again, if its row is on screen.
        defer { startWhenSettled() }
        guard let song = waiting.removeValue(forKey: track.id) else { return nil }
        song.observations.forEach { $0.invalidate() }
        releasedBytes += songBytes.removeValue(forKey: track.id) ?? 0
        let loaded = seconds.removeValue(forKey: track.id) ?? 0
        if song.isReady { hits += 1 }
        return (song.player, song.isReady ? .full : loaded > 0 ? .partial : .none)
    }

    // MARK: The network rule and the switches

    private var rules: Rules {
        Rules(isEnabled: settings.prefetching,
              allowsMobileData: settings.prefetchesOnMobileData,
              quality: settings.audioQuality,
              status: network.status)
    }

    /// Re-reads the rules whenever iOS reports a network change or a switch is flipped in Settings
    /// (Observation, as the views do).
    private func watchRules() {
        withObservationTracking {
            _ = rules
        } onChange: { [weak self] in
            guard let self else { return }
            // Called just before the change: read the new value once it's done, then watch again.
            Task { @MainActor in self.watchRules() }
        }
        rulesChanged()
    }

    private func rulesChanged() {
        let rules = rules
        guard rules != lastRules else { return }
        // A waiting player holds audio of one quality and is the one that plays it, so another
        // choice in Settings means loading again.
        let qualityChanged = lastRules.map { $0.quality != rules.quality } ?? false
        lastRules = rules
        if qualityChanged { releaseAll() }
        guard rules.isEnabled else {
            // Switched off: ready songs go too, so a tap then measures a start without prefetching
            // (Experiment 1's baseline).
            pauseReason = nil
            settleTask?.cancel()
            releaseAll()
            return
        }
        guard let status = rules.status else { return }
        pauseReason = Self.reason(for: status, allowsMobileData: rules.allowsMobileData)
        if pauseReason == nil {
            // Songs that failed on the old network, for example while offline, get another chance.
            failed.removeAll()
            startWhenSettled()
        } else {
            stopLoading()
        }
    }

    /// No connection: nothing can download. Low Data Mode: Apple's advice is to eliminate
    /// prefetching there (E15). Mobile data or a hotspot: data that costs money, spent on songs
    /// that are mostly never played, so only if Settings allows it (off by default).
    private static func reason(for status: NetworkMonitor.Status, allowsMobileData: Bool) -> PauseReason? {
        if !status.isConnected { return .noConnection }
        if status.isConstrained { return .lowDataMode }
        if status.isExpensive && !allowsMobileData { return .mobileData }
        return nil
    }

    /// Stops every download still running. Songs already ready keep their players: their audio is
    /// on the phone, and keeping it costs no more data.
    private func stopLoading() {
        settleTask?.cancel()
        for (id, song) in waiting where !song.isReady { release(id) }
    }

    // MARK: The work

    /// Waits until the list has been still for 0.5 s, so a fast scroll doesn't start a download for
    /// every row it passes (the brief's rule; 0.5 s is our choice, not a measurement).
    private func startWhenSettled() {
        settleTask?.cancel()
        settleTask = Task {
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            startNext()
        }
    }

    private func startNext() {
        // Nothing before iOS's first report on the network, and nothing while the rules say no.
        guard settings.prefetching, network.status != nil, pauseReason == nil else { return }
        // The first song goes alone, because its time is the measurement. After that up to 3 at
        // once: our choice.
        let limit = firstReadyTime == nil ? 1 : 3
        let loading = waiting.values.filter { !$0.isReady }.count
        let next = visible.values
            .sorted { $0.index < $1.index }
            .map(\.track)
            .filter { waiting[$0.id] == nil && $0.id != current && !failed.contains($0.id) }
        for track in next.prefix(max(0, limit - loading)) {
            guard makeRoom() else { return }
            start(track)
        }
    }

    /// Below the limit there's room; at the limit, the song that scrolled away first lets go.
    private func makeRoom() -> Bool {
        guard waiting.count >= Self.maxWaiting else { return true }
        let gone = waiting.compactMap { id, song in song.leftScreen.map { (id, $0) } }
        guard let oldest = gone.min(by: { $0.1 < $1.1 }) else { return false }
        release(oldest.0)
        return true
    }

    private func start(_ track: Track) {
        let item = AVPlayerItem(url: track.streamURL(for: settings.audioQuality))
        item.preferredForwardBufferDuration = Self.target
        // Never told to play: a paused player still downloads (measured Dec 18). Muted all the
        // same, until the engine takes it.
        let player = AVQueuePlayer(playerItem: item)
        player.isMuted = true
        let id = track.id
        seconds[id] = 0
        waiting[id] = Waiting(player: player, observations: [
            // As in PlayerEngine: copy the value here, then hop to the main actor.
            item.observe(\.loadedTimeRanges, options: [.new]) { [weak self] item, _ in
                guard let self else { return }
                let loaded = Self.secondsFromStart(item)
                Task { @MainActor in self.progress(loaded, for: id) }
            },
            item.observe(\.status, options: [.new]) { [weak self] item, _ in
                guard let self, item.status == .failed else { return }
                Task { @MainActor in self.fail(id) }
            },
        ], startedAt: .now)
    }

    private func progress(_ loaded: Double, for id: Track.ID) {
        guard var song = waiting[id] else { return } // released or handed over meanwhile
        seconds[id] = min(loaded, Self.target)
        readBytes(for: id)
        guard !song.isReady, loaded >= Self.target else { return }
        song.isReady = true
        waiting[id] = song
        let time = ContinuousClock.now - song.startedAt
        if firstReadyTime == nil { firstReadyTime = time }
        readyTimes.append(time)
        songsReady += 1
        startNext()
    }

    private func fail(_ id: Track.ID) {
        guard waiting[id] != nil else { return }
        release(id)
        failed.insert(id)
        startNext()
    }

    private func releaseAll() {
        for id in Array(waiting.keys) { release(id) }
    }

    private func release(_ id: Track.ID) {
        guard let song = waiting.removeValue(forKey: id) else { return }
        song.observations.forEach { $0.invalidate() }
        // Emptying the player stops its downloads and frees the audio it holds.
        song.player.replaceCurrentItem(with: nil)
        releasedBytes += songBytes.removeValue(forKey: id) ?? 0
        seconds[id] = nil
    }

    /// Re-reads the song's access log after each new piece, since its byte count has no
    /// notification of its own.
    private func readBytes(for id: Track.ID) {
        guard let item = waiting[id]?.player.currentItem else { return }
        Task {
            // As in PlayerEngine: reading the log can block, so never on the main thread.
            let log: AVPlayerItemAccessLog?
            if #available(iOS 27, *) {
                log = await item.accessLog
            } else {
                log = await Task.detached { item.accessLog() }.value
            }
            guard waiting[id]?.player.currentItem === item, let events = log?.events else { return }
            songBytes[id] = events.reduce(0) { $0 + max(0, $1.numberOfBytesTransferred) }
            bytes = releasedBytes + songBytes.values.reduce(0, +)
        }
    }

    /// The end of the downloaded stretch that starts the song (ranges elsewhere don't help a start).
    nonisolated private static func secondsFromStart(_ item: AVPlayerItem) -> Double {
        item.loadedTimeRanges
            .map(\.timeRangeValue)
            .first { $0.start.seconds.isFinite && $0.start.seconds < 1 }
            .map { $0.end.seconds.isFinite ? $0.end.seconds : 0 } ?? 0
    }
}
