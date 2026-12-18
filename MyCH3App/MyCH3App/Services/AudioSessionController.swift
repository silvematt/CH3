import AVFoundation

/// Phone calls, Siri and alarms, and headphones coming out (Dec 18). The engine activates the
/// audio session itself; this only reacts to what happens to it.
@MainActor
final class AudioSessionController {
    private var observers: [any NSObjectProtocol] = []

    func start(engine: PlayerEngine) {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        observers = [
            // A call or Siri takes the audio. AVPlayer pauses by itself when it begins (Apple's
            // "Handling audio interruptions"), so only the end needs us. "Should resume" is
            // Apple's hint that playing on without a tap is fine; the engine also checks that
            // the listener hadn't paused before the call.
            center.addObserver(forName: AVAudioSession.interruptionNotification, object: session, queue: .main) { [weak engine] note in
                let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                    .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
                let options = AVAudioSession.InterruptionOptions(
                    rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
                guard type == .ended, options.contains(.shouldResume) else { return }
                MainActor.assumeIsolated { engine?.resumeAfterInterruption() }
            },
            // Headphones unplugged or AirPods taken out: pause, as Apple's guidelines ask ("when
            // disconnecting headphones, they expect playback to pause immediately"), instead of
            // carrying on through the speaker. Posted on a background thread; queue: .main
            // brings it to the main thread.
            center.addObserver(forName: AVAudioSession.routeChangeNotification, object: session, queue: .main) { [weak engine] note in
                let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt)
                    .flatMap(AVAudioSession.RouteChangeReason.init(rawValue:))
                guard reason == .oldDeviceUnavailable else { return }
                MainActor.assumeIsolated { engine?.pause() }
            },
        ]
    }
}
