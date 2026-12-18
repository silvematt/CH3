import MediaPlayer
import UIKit

/// The system's Now Playing panel (Dec 18): the Lock Screen player, Control Center, and the buttons
/// on headphones and other accessories. Two MediaPlayer objects do it all:
/// MPNowPlayingInfoCenter shows what's playing, MPRemoteCommandCenter sends the buttons back to us.
@MainActor
final class NowPlayingController {
    private var engine: PlayerEngine?
    private var artwork: ArtworkCache?

    /// What the system was last told. The system moves the Lock Screen clock on by itself from
    /// the rate, so it only needs telling again when something really changes.
    private struct Published: Equatable {
        var trackID: String
        var rate: Double
        var duration: Double
        var elapsed: Double
        var at: ContinuousClock.Instant
    }
    private var published: Published?

    func start(engine: PlayerEngine, artwork: ArtworkCache) {
        guard self.engine == nil else { return }
        self.engine = engine
        self.artwork = artwork
        connectButtons()
        watchEngine()
    }

    // MARK: Buttons: Lock Screen, Control Center, headphones

    private func connectButtons() {
        let center = MPRemoteCommandCenter.shared()
        // Each button does what the app's own button does, through the same engine methods.
        center.playCommand.addTarget(handler: Self.action { [weak self] in self?.resume() })
        center.pauseCommand.addTarget(handler: Self.action { [weak self] in self?.engine?.pause() })
        // Headphone and AirPods presses arrive as one toggle.
        center.togglePlayPauseCommand.addTarget(handler: Self.action { [weak self] in
            guard let self, let engine else { return }
            if engine.wantsToPlay { engine.pause() } else { resume() }
        })
        center.nextTrackCommand.addTarget(handler: Self.action { [weak self] in self?.engine?.next() })
        center.previousTrackCommand.addTarget(handler: Self.action { [weak self] in self?.engine?.previous() })
        // Dragging the Lock Screen scrubber.
        center.changePlaybackPositionCommand.addTarget(handler: Self.seekAction { [weak self] seconds in
            self?.engine?.seek(to: seconds)
        })
    }

    private func resume() {
        guard let engine, let track = engine.currentTrack else { return }
        engine.play(track)
    }

    /// A button's code, safe on any thread: Apple doesn't say which thread calls it, and Swift
    /// stops the app if code tied to the main thread runs on another. So it only hops to the
    /// main thread and does the work there.
    private nonisolated static func action(
        _ work: @escaping @MainActor @Sendable () -> Void
    ) -> (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
        { _ in
            Task { @MainActor in work() }
            return .success
        }
    }

    /// The same for the scrubber, which also says where it was dropped.
    private nonisolated static func seekAction(
        _ work: @escaping @MainActor @Sendable (Double) -> Void
    ) -> (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus {
        { event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = event.positionTime
            Task { @MainActor in work(seconds) }
            return .success
        }
    }

    // MARK: What's playing

    /// Re-reads the engine whenever a value the panel shows changes (Observation, as the views do).
    private func watchEngine() {
        guard let engine else { return }
        withObservationTracking {
            _ = engine.currentTrack
            _ = engine.isPlaying
            _ = engine.duration
            _ = engine.elapsed
            _ = engine.hasNext
        } onChange: { [weak self] in
            // One fixed reference for the hop to the main thread, as in PlayerEngine.
            guard let self else { return }
            // Called just before the change: read the new values once it's done, then watch again.
            Task { @MainActor in
                self.update()
                self.watchEngine()
            }
        }
        update()
    }

    private func update() {
        guard let engine else { return }
        let center = MPRemoteCommandCenter.shared()
        center.nextTrackCommand.isEnabled = engine.hasNext
        center.previousTrackCommand.isEnabled = engine.currentTrack != nil

        guard let track = engine.currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            published = nil
            return
        }
        // Only while sound is coming out: during buffering the Lock Screen clock stops too.
        let rate: Double = engine.isPlaying ? 1 : 0
        let duration = engine.duration > 0 ? engine.duration : track.durationSeconds
        let now = ContinuousClock.now
        if let published, published.trackID == track.id, published.rate == rate, published.duration == duration {
            // Where the system thinks the song is by now, from the last time and rate it was told.
            let secondsSince = (now - published.at) / .seconds(1)
            let expected = published.elapsed + published.rate * secondsSince
            // Within a second: the system's own clock is right, nothing to send. More: a seek.
            if abs(engine.elapsed - expected) < 1 { return }
        }
        let isNewSong = published?.trackID != track.id
        publish(track: track, rate: rate, duration: duration, elapsed: engine.elapsed, at: now)
        if isNewSong { addArtwork(for: track) }
    }

    private func publish(track: Track, rate: Double, duration: Double, elapsed: Double, at now: ContinuousClock.Instant) {
        let infoCenter = MPNowPlayingInfoCenter.default()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if let album = track.album { info[MPMediaItemPropertyAlbumTitle] = album }
        // Same song: keep the cover already sent.
        if published?.trackID == track.id, let cover = infoCenter.nowPlayingInfo?[MPMediaItemPropertyArtwork] {
            info[MPMediaItemPropertyArtwork] = cover
        }
        infoCenter.nowPlayingInfo = info
        published = Published(trackID: track.id, rate: rate, duration: duration, elapsed: elapsed, at: now)
    }

    /// The cover the app already has (600 px, the covers' own size), added once it's ready.
    private func addArtwork(for track: Track) {
        Task {
            guard let image = await artwork?.image(for: track.artworkURL, pixelSize: 600),
                  published?.trackID == track.id else { return } // the song changed meanwhile
            let infoCenter = MPNowPlayingInfoCenter.default()
            var info = infoCenter.nowPlayingInfo ?? [:]
            info[MPMediaItemPropertyArtwork] = Self.artwork(image)
            infoCenter.nowPlayingInfo = info
        }
    }

    /// The system asks for the picture from a background thread; built outside the main actor
    /// so Swift doesn't stop the app when it does.
    private nonisolated static func artwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
