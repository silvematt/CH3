import AVFoundation
import Observation

/// The only place in the app that talks to AVPlayer. Views call play/pause and read
/// simple values, so everything about playback lives here and can be measured here.
@MainActor
@Observable
final class PlayerEngine {
    // For now this is what the user asked for, not what the player is really doing.
    // Next it becomes an observation of player.timeControlStatus, which also knows
    // about "waiting for the network".
    private(set) var isPlaying = false

    // One player for the whole app, so two songs can never play at the same time.
    // AVQueuePlayer, not AVPlayer, so the next track can wait in the queue and preload.
    private let player = AVQueuePlayer()

    func play(url: URL) {
        activateAudioSession()
        // Only build a new item for a different song; otherwise play resumes where it paused.
        if (player.currentItem?.asset as? AVURLAsset)?.url != url {
            player.replaceCurrentItem(with: AVPlayerItem(url: url))
        }
        player.play()
        isPlaying = true
    }

    func pause() {
        player.pause()
        isPlaying = false
    }

    private func activateAudioSession() {
        // .playback: this is a music app. Without it, the Ring/Silent switch mutes us.
        // .longFormAudio tells iOS we play music or podcasts, which matters for AirPlay
        // and for how the system routes audio.
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
            try session.setActive(true)
        } catch {
            print("Audio session error: \(error)")
        }
    }
}
