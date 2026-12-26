import AVFoundation
import Observation

/// The only place in the app that talks to AVPlayer. Views call play/pause and read
/// simple values, so everything about playback lives here and can be measured here.
@MainActor
@Observable
final class PlayerEngine {
    // MARK: State the views read (all times in seconds)

    private(set) var currentTrack: Track?
    private(set) var elapsed: Double = 0
    private(set) var duration: Double = 0                     // 0 until the playlist is loaded
    private(set) var loadedRanges: [ClosedRange<Double>] = [] // parts of the song already downloaded
    private(set) var waitingReason: String?
    private(set) var errorMessage: String?
    private var timeControlStatus: AVPlayer.TimeControlStatus = .paused

    // From the access log, for the current song.
    private(set) var indicatedBitrate: Double?   // bits/s of the quality level playing now
    private(set) var bytesDownloaded: Int64 = 0  // everything downloaded for this song so far

    /// The quality level being heard, snapped to our encoding ladder (64/128/256 kbps,
    /// as in make_hls.sh). The playlist advertises measured values like 63,646 bits/s,
    /// which would read oddly on a badge.
    var qualityKbps: Int? {
        guard let indicatedBitrate else { return nil }
        let kbps = indicatedBitrate / 1000
        return [64, 128, 256].min { abs(Double($0) - kbps) < abs(Double($1) - kbps) }
    }

    var isPlaying: Bool { timeControlStatus == .playing }
    var isBuffering: Bool { timeControlStatus == .waitingToPlayAtSpecifiedRate }
    /// True from the tap on, including while waiting for the network,
    /// so the button switches to "pause" immediately instead of after the download.
    var wantsToPlay: Bool { timeControlStatus != .paused }

    /// The end of the downloaded stretch that contains the playhead. Other loaded ranges
    /// (for example before a seek) don't help: playback can't jump over a gap.
    var bufferedUntil: Double {
        loadedRanges.first { $0.contains(elapsed) }?.upperBound ?? elapsed
    }
    var bufferedAhead: Double { max(0, bufferedUntil - elapsed) }

    // Adaptive buffer: what BufferPolicy asks for right now, and its inputs for this song.
    private(set) var bufferTarget = BufferPolicy.target(secondsListened: 0, stalls: 0)
    private(set) var stallsThisSong = 0
    /// Time actually played, not the position: a seek to 2:00 isn't 2 minutes of listening,
    /// and the skip data (E1) is about how long people listened.
    @ObservationIgnored private var secondsListened: Double = 0
    @ObservationIgnored private var lastTickPosition: Double?

    // MARK: Queue: the list a song was started from, so next and previous follow its order

    /// A copy of the list taken at the tap: if the Library refreshes mid-song, the order
    /// being listened through doesn't change underneath.
    private(set) var queue: [Track] = []
    private(set) var queueIndex: Int?
    var hasNext: Bool { queueIndex.map { $0 + 1 < queue.count } ?? false }

    // MARK: Tap-to-sound: the number smart prefetching has to bring down

    /// From the tap that asked for a new song (a song in the Library, next or previous) to the
    /// moment the player reports it's playing (decided Dec 18). Nil until measured.
    private(set) var tapToSound: Duration?
    @ObservationIgnored private var tapAt: ContinuousClock.Instant?
    /// How much of the current song was prefetched when it was asked for, so its tap-to-sound time
    /// can be compared with songs that had less, or nothing.
    private(set) var headStart = Prefetcher.HeadStart.none
    /// Hands over the waiting players of songs prefetched in the Library. nil in previews.
    @ObservationIgnored private let prefetcher: Prefetcher?
    @ObservationIgnored private let settings: AppSettings

    // MARK: Quality

    /// The quality the current song was opened with. Anything but Auto puts the lock on the badge.
    private(set) var loadedQuality = AudioQuality.auto
    /// Listening already done when the song was loaded again at another quality; 0 for a new song.
    @ObservationIgnored private var listenedBeforeReload: Double = 0

    // MARK: Interruptions

    /// What the listener last asked for: music (a song, next, previous, play) or silence (pause).
    /// A phone call pauses the player without changing this, so afterwards the app knows
    /// whether the music should come back.
    @ObservationIgnored private var listenerWantsMusic = false

    // MARK: Player and observations

    // One player at a time for the whole app, so two songs can never play at once. It changes
    // when a prefetched song is tapped: that song's waiting player takes over (Prefetcher).
    // AVQueuePlayer, not AVPlayer, so the next track can wait in the queue and preload.
    private var player = AVQueuePlayer()
    // KVO stops as soon as a token is released, so the tokens are kept here.
    // The engine lives as long as the app, so we never need to remove them.
    private var playerObservations: [NSKeyValueObservation] = []
    private var itemObservations: [NSKeyValueObservation] = []
    private var timeObserver: Any?
    // True between a seek request and its completion. The time observer may still report
    // the old position in that window, which would make the scrubber jump back.
    @ObservationIgnored private var isSeeking = false
    // Bookkeeping that no view reads; ignored so changing it never triggers a redraw.
    @ObservationIgnored private var itemNotificationObservers: [any NSObjectProtocol] = []
    @ObservationIgnored private var lastAccessLogRead = ContinuousClock.now
    @ObservationIgnored private var playTask: Task<Void, Never>?

    init(prefetcher: Prefetcher? = nil, settings: AppSettings? = nil) {
        self.prefetcher = prefetcher
        self.settings = settings ?? AppSettings() // previews pass none
        // By default a queue player drops a finished song and is left with nothing to play.
        // Pausing on it instead lets the end notification pick the next song from our list.
        // Next-track preloading (Milestone 4) will hand the player its next song in advance.
        player.actionAtItemEnd = .pause
        observePlayer()
    }

    /// Starts a song from a list; next and previous then move through that list.
    func play(_ track: Track, in list: [Track]) {
        queue = list
        queueIndex = list.firstIndex { $0.id == track.id }
        play(track)
    }

    func next() {
        guard let index = queueIndex, index + 1 < queue.count else { return }
        queueIndex = index + 1
        play(queue[index + 1])
    }

    /// As in most players, past the first seconds "previous" restarts the song, and only a
    /// press near the start goes back a song. The 3 s threshold is our choice, not a measurement.
    func previous() {
        guard let index = queueIndex, index > 0, elapsed < 3 else {
            seek(to: 0)
            return
        }
        queueIndex = index - 1
        play(queue[index - 1])
    }

    func play(_ track: Track) {
        listenerWantsMusic = true
        // A new item for a different song, or to retry after an error;
        // otherwise play resumes where it paused.
        if track.id != currentTrack?.id || player.currentItem?.status == .failed || errorMessage != nil {
            // The stopwatch starts here, inside the tap's own call, before any of our work.
            tapAt = .now
            tapToSound = nil
            // A retry builds everything fresh, in the engine's own player.
            let isRetry = track.id == currentTrack?.id
            currentTrack = track
            // The new song starts at 0 with its length unknown, from this same moment: otherwise the
            // old song's position shows for up to 0.25 s, on the scrubber and on the Lock Screen.
            elapsed = 0
            duration = 0
            // A seek still running belongs to the old song; its end mustn't hold up the new one's clock.
            isSeeking = false
            // Left at 0, the player would decide, and on Wi-Fi it downloads the whole song in the
            // first seconds.
            let firstTarget = target(secondsListened: 0, stalls: 0)
            listenedBeforeReload = 0
            if !isRetry, let waiting = prefetcher?.handOver(track) {
                // Prefetched in the Library: its audio is inside its waiting player and can't move to
                // another one, so that player becomes the app's player.
                headStart = waiting.headStart
                switchPlayer(to: waiting.player)
                player.currentItem?.preferredForwardBufferDuration = firstTarget.seconds(songDuration: track.durationSeconds)
                // The Prefetcher loads again when the setting changes, so this is always its quality.
                loadedQuality = settings.audioQuality
            } else {
                headStart = .none
                player.replaceCurrentItem(with: newItem(for: track, target: firstTarget))
            }
        } else if duration > 0, elapsed >= duration - 0.5 {
            // At the end, play() alone would do nothing; start the song again.
            seek(to: 0)
        }
        // The item already starts loading while the audio session activates;
        // sound starts once the session is ready, so it plays with our category.
        playTask?.cancel()
        playTask = Task {
            await activateAudioSession()
            guard !Task.isCancelled else { return }
            player.play()
        }
    }

    func pause() {
        listenerWantsMusic = false
        // A play still waiting for the audio session must not start after this pause.
        playTask?.cancel()
        // Paused before any sound: there's nothing to time, and resuming later isn't a tap.
        tapAt = nil
        player.pause()
    }

    /// A call or Siri has finished and iOS says resuming is fine: the music comes back only if
    /// the listener hadn't paused it before.
    func resumeAfterInterruption() {
        guard listenerWantsMusic, let currentTrack else { return }
        play(currentTrack)
    }

    func seek(to seconds: Double) {
        guard player.currentItem != nil else { return }
        // Show the new position at once; the real seek finishes a moment later.
        elapsed = seconds
        isSeeking = true
        let target = CMTime(seconds: seconds, preferredTimescale: 600)
        Task {
            // Zero tolerance lands exactly where the finger stopped. For audio this is cheap:
            // every ~23 ms AAC frame decodes on its own (tolerance matters for video keyframes).
            let finished = await player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
            // A seek interrupted by a newer one returns false; only the last one clears the flag.
            if finished { isSeeking = false }
        }
    }

    /// Makes a waiting player from the Prefetcher the app's player. Everything the engine watches
    /// moves over to it, and the old player is emptied, so two songs still can't play at once.
    private func switchPlayer(to newPlayer: AVQueuePlayer) {
        let old = player
        // Stop listening first, so nothing the old player reports later is taken for the new song.
        playerObservations = []
        if let timeObserver { old.removeTimeObserver(timeObserver) }
        timeObserver = nil
        old.pause()
        // Emptying it stops its downloads and frees the audio it holds.
        old.replaceCurrentItem(with: nil)
        newPlayer.isMuted = false
        newPlayer.actionAtItemEnd = .pause
        player = newPlayer
        observePlayer()
    }

    private func observePlayer() {
        // .initial: also call once right away, so our copy starts in sync.
        // Each closure copies the value, then hands it to the main actor, because
        // AVFoundation doesn't promise to call KVO closures on the main thread.
        // "guard let self" takes one fixed reference for that Task: the weak variable could turn
        // nil while the Task reads it on another thread, which Swift 6 rejects as a data race.
        playerObservations = [
            player.observe(\.timeControlStatus, options: [.initial, .new]) { [weak self] player, _ in
                guard let self else { return }
                let status = player.timeControlStatus
                let source = ObjectIdentifier(player)
                // Timestamped here, as the player reports the change, so the hop to the main actor
                // isn't counted in the tap-to-sound time.
                let changedAt = ContinuousClock.now
                Task { @MainActor in
                    // A report already on its way from a player that was just replaced is ignored.
                    guard source == ObjectIdentifier(self.player) else { return }
                    // When a new song replaces one that's playing, the player first reports "playing"
                    // again, unchanged, and only then waits and starts the new song (simulator, Dec 18):
                    // only a change from another state into playing means the new song's sound started.
                    // Compared with the last state we stored, because KVO's old value arrives empty
                    // for this property.
                    let startedPlaying = status == .playing && self.timeControlStatus != .playing
                    self.timeControlStatus = status
                    if startedPlaying { self.stopTapTimer(at: changedAt) }
                }
            },
            player.observe(\.reasonForWaitingToPlay, options: [.initial, .new]) { [weak self] player, _ in
                guard let self else { return }
                let reason = player.reasonForWaitingToPlay
                let source = ObjectIdentifier(player)
                Task { @MainActor in
                    guard source == ObjectIdentifier(self.player) else { return }
                    self.waitingReason = PlayerEngine.describe(reason)
                }
            },
            // The item changes when we pick a song, and later when the queue advances
            // by itself; either way its own properties need new observations.
            player.observe(\.currentItem, options: [.initial, .new]) { [weak self] _, _ in
                guard let self else { return }
                Task { @MainActor in self.observeCurrentItem() }
            },
        ]

        // Position has no KVO: it changes continuously. 0.25 s keeps the scrubber smooth
        // without waking the app more often than the eye can see.
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            // We asked for the main queue, so we're already on the main actor.
            MainActor.assumeIsolated {
                guard let self, !self.isSeeking else { return }
                let position = time.seconds.isFinite ? time.seconds : 0
                self.elapsed = position
                self.countListening(at: position)
                // The loaded part is re-read on every tick too, not only when the player reports a
                // change: on the iPhone, a prefetched song played offline went past the grey part,
                // which stayed where it was at the tap (Dec 18; the simulator didn't show it).
                self.refreshLoadedRanges()
                // The current access log event keeps growing without any notification,
                // so re-read it about once a second while playing.
                if ContinuousClock.now - self.lastAccessLogRead > .seconds(1) {
                    self.refreshAccessLog()
                }
            }
        }
    }

    private func observeCurrentItem() {
        itemObservations = []
        loadedRanges = []
        duration = 0
        errorMessage = nil
        indicatedBitrate = nil
        bytesDownloaded = 0
        // Every song starts again with the small early buffer; the same song at another quality doesn't.
        secondsListened = listenedBeforeReload
        lastTickPosition = nil
        stallsThisSong = 0
        bufferTarget = target(secondsListened: secondsListened, stalls: 0)
        itemNotificationObservers.forEach(NotificationCenter.default.removeObserver)
        itemNotificationObservers = []
        guard let item = player.currentItem else { return }

        itemNotificationObservers = [
            // A new log event means a new quality level (or a seek): update the badge right away.
            NotificationCenter.default.addObserver(
                forName: AVPlayerItem.newAccessLogEntryNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.refreshAccessLog() }
            },
            // The buffer ran out mid-song: the network can't keep up, so the policy
            // switches to the rest of the song right away.
            NotificationCenter.default.addObserver(
                forName: AVPlayerItem.playbackStalledNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.stallsThisSong += 1
                    self.updateBufferTarget()
                }
            },
            // The song finished: carry on down the list, like any music app.
            NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    // The last song of the list ended: the music is over, so a call ending later
                    // mustn't start it again.
                    if !self.hasNext { self.listenerWantsMusic = false }
                    self.next()
                    // The next song started by itself, without a tap: nothing to time.
                    self.tapAt = nil
                }
            },
            // The song broke off midway, for example because its files left the CDN:
            // show the retry message instead of a silent, frozen screen.
            NotificationCenter.default.addObserver(
                forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] notification in
                let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
                let message = error?.localizedDescription ?? "Playback stopped"
                MainActor.assumeIsolated { self?.errorMessage = message }
            },
        ]

        itemObservations = [
            item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
                guard let self else { return }
                let message = item.status == .failed
                    ? (item.error?.localizedDescription ?? "Playback failed")
                    : nil
                Task { @MainActor in self.errorMessage = message }
            },
            // For HLS the duration is unknown (NaN) until the playlist has been read.
            item.observe(\.duration, options: [.initial, .new]) { [weak self] item, _ in
                guard let self else { return }
                let seconds = item.duration.seconds
                Task { @MainActor in self.duration = seconds.isFinite ? seconds : 0 }
            },
            item.observe(\.loadedTimeRanges, options: [.initial, .new]) { [weak self] item, _ in
                guard let self else { return }
                let ranges = PlayerEngine.ranges(of: item)
                let source = ObjectIdentifier(item)
                Task { @MainActor in
                    // A report on its way from the song before (or the player before) is ignored.
                    guard source == self.player.currentItem.map(ObjectIdentifier.init) else { return }
                    self.setLoadedRanges(ranges)
                }
            },
        ]
    }

    private func refreshLoadedRanges() {
        guard let item = player.currentItem else { return }
        setLoadedRanges(Self.ranges(of: item))
    }

    /// Only a real change is stored, so the four re-reads a second don't redraw the screen.
    private func setLoadedRanges(_ ranges: [ClosedRange<Double>]) {
        guard ranges != loadedRanges else { return }
        loadedRanges = ranges
    }

    /// The parts of the song already downloaded, in seconds.
    nonisolated private static func ranges(of item: AVPlayerItem) -> [ClosedRange<Double>] {
        item.loadedTimeRanges.compactMap { value -> ClosedRange<Double>? in
            let range = value.timeRangeValue
            let start = range.start.seconds, end = range.end.seconds
            // A malformed range would crash ClosedRange, so skip it.
            guard start.isFinite, end.isFinite, start <= end else { return nil }
            return start...end
        }
    }

    private func stopTapTimer(at instant: ContinuousClock.Instant) {
        // Only a change after the tap counts.
        guard let tapAt, instant > tapAt else { return }
        tapToSound = instant - tapAt
        self.tapAt = nil
    }

    /// Adds the time played since the last tick. Ticks come every 0.25 s while playing;
    /// a bigger jump forward is a seek, and a jump back is a seek or a restart: not listening.
    private func countListening(at position: Double) {
        if isPlaying, let last = lastTickPosition {
            let step = position - last
            if step > 0, step < 1 { secondsListened += step }
        }
        lastTickPosition = position
        updateBufferTarget()
    }

    /// The policy's answer, or iOS's own choice when Adaptive buffer is off in Settings.
    private func target(secondsListened: Double, stalls: Int) -> BufferPolicy.Target {
        guard settings.adaptiveBuffer else { return .systemDecides }
        return BufferPolicy.target(secondsListened: secondsListened, stalls: stalls)
    }

    /// Asks the policy again; only a changed answer goes to the player. Also called when the
    /// switch in Settings is flipped, so a paused song follows it too.
    func updateBufferTarget() {
        let target = target(secondsListened: secondsListened, stalls: stallsThisSong)
        guard target != bufferTarget else { return }
        bufferTarget = target
        player.currentItem?.preferredForwardBufferDuration = target.seconds(songDuration: duration)
    }

    /// Audio quality was changed, in Settings or in the badge's menu. Like the other settings it works
    /// at once, on the song that's loaded too (Dec 26). That also rescues a song stuck at a quality too
    /// heavy for the network, which might never start.
    func qualityChanged() {
        if loadedQuality != settings.audioQuality { reload() }
    }

    /// Loads the current song again at the quality now chosen, from where it was. What was already
    /// downloaded is another quality, inside the old item, so it can't be kept.
    private func reload() {
        guard let track = currentTrack else { return }
        let position = elapsed
        let wantedToPlay = wantsToPlay
        if tapAt != nil {
            // The wait so far belongs to the other quality, so this start isn't timed.
            tapAt = nil
            headStart = .none
        }
        // The same song goes on: after 30 s of listening it's still likely to be finished (E1).
        listenedBeforeReload = secondsListened
        let item = newItem(for: track, target: target(secondsListened: secondsListened, stalls: 0))
        player.replaceCurrentItem(with: item)
        if position > 0 { seek(to: position) }
        if wantedToPlay { player.play() }
    }

    /// The song at the quality chosen now, with its buffer target set before it starts loading.
    private func newItem(for track: Track, target: BufferPolicy.Target) -> AVPlayerItem {
        loadedQuality = settings.audioQuality
        let item = AVPlayerItem(url: track.streamURL(for: settings.audioQuality))
        item.preferredForwardBufferDuration = target.seconds(songDuration: track.durationSeconds)
        return item
    }

    private func refreshAccessLog() {
        lastAccessLogRead = .now
        guard let item = player.currentItem else { return }
        Task {
            // Apple's header: reading the log "may temporarily block the calling thread",
            // so keep it off the main thread, where it would freeze the UI.
            let log: AVPlayerItemAccessLog?
            if #available(iOS 27, *) {
                log = await item.accessLog   // iOS 27+: asynchronous, never blocks
            } else {
                log = await Task.detached { item.accessLog() }.value
            }
            // The song may have changed while we waited for the log.
            guard item === player.currentItem, let events = log?.events, let latest = events.last else { return }
            // AVERAGE-BANDWIDTH when the playlist has it (ours does), else the peak BANDWIDTH.
            // Negative means "unknown" in the access log.
            if latest.indicatedAverageBitrate > 0 {
                indicatedBitrate = latest.indicatedAverageBitrate
            } else if latest.indicatedBitrate > 0 {
                indicatedBitrate = latest.indicatedBitrate
            }
            // Each event covers one stretch of playback, so the song's total is the sum of all.
            bytesDownloaded = events.reduce(0) { $0 + max(0, $1.numberOfBytesTransferred) }
        }
    }

    private static func describe(_ reason: AVPlayer.WaitingReason?) -> String? {
        guard let reason else { return nil }
        switch reason {
        case .toMinimizeStalls: return "Buffering"
        case .evaluatingBufferingRate: return "Measuring network speed"
        case .noItemToPlay: return "Nothing to play"
        default: return reason.rawValue
        }
    }

    private func activateAudioSession() async {
        // .playback: this is a music app. Without it, the Ring/Silent switch mutes us.
        // .longFormAudio tells iOS we play music or podcasts, which matters for AirPlay
        // and for how the system routes audio.
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
            // Apple's header: activating "is a synchronous (blocking) operation", so not on
            // the main thread, where it would freeze the UI.
            if #available(iOS 27, *) {
                _ = try await session.activate(options: [])  // iOS 27+: asynchronous, never blocks
            } else {
                try await Task.detached { try AVAudioSession.sharedInstance().setActive(true) }.value
            }
        } catch {
            print("Audio session error: \(error)")
        }
    }
}
