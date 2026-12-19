import Foundation

/// How much of the song to download ahead of the playhead. Rules v1, decided Dec 15;
/// the evidence for every number is in the brief (E1, E6).
/// Plain Swift with no AVFoundation, so it can be read, tested and presented on its own.
/// Mobile data uses the same rules, and Data Saver lowers quality, not the buffer.
struct BufferPolicy {
    enum Target: Equatable {
        /// Early in a song: download a little, because many plays end here.
        case ahead(seconds: Double)
        /// The song will probably be finished, or the network just failed us.
        case restOfSong(Reason)
        /// Adaptive buffer is off in Settings: iOS chooses, as in an app without this feature.
        case systemDecides

        enum Reason { case listened, stalled }
    }

    /// 35% of plays end within 30 s; a play that gets past it is finished 79% of the time (E1).
    static let skipWindow: Double = 30
    /// Most skips are over by about 20 s (E1), and a lower buffer makes stalls likelier (E6).
    /// About 3 of our 6-second segments.
    static let earlyAhead: Double = 20

    static func target(secondsListened: Double, stalls: Int) -> Target {
        // Reasoning, not data: once the network has failed, protection beats saving data.
        // Experiment 3 tests it.
        if stalls > 0 { return .restOfSong(.stalled) }
        if secondsListened >= skipWindow { return .restOfSong(.listened) }
        return .ahead(seconds: earlyAhead)
    }
}

extension BufferPolicy.Target {
    /// The value for AVPlayerItem.preferredForwardBufferDuration.
    func seconds(songDuration: Double) -> Double {
        switch self {
        case .ahead(let seconds):
            return seconds
        case .restOfSong:
            // The song's full length always covers what's left of it. Not 0: that means
            // "the player decides", which on mobile data might be less than the whole song.
            return max(songDuration, BufferPolicy.earlyAhead)
        case .systemDecides:
            // Apple: "If set to 0, the player will choose an appropriate level of buffering" (E6).
            return 0
        }
    }
}
