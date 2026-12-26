import Foundation

/// Settings › Audio quality (Dec 26). Auto gives AVPlayer the playlist with all three qualities, and
/// it switches between them as the network changes. Every other choice gives it a playlist with one
/// quality in it, so there's nothing to switch to.
///
/// Not `preferredPeakBitRate`, Apple's own control: it's a maximum, so a slow network still brings
/// the quality down (tested Dec 26: with a maximum of 128 kbps, a 100 kbps network played 64).
enum AudioQuality: String, CaseIterable, Identifiable {
    case auto, low, normal, high

    var id: Self { self }

    var name: String {
        switch self {
        case .auto: "Auto"
        case .low: "Low"
        case .normal: "Normal"
        case .high: "High"
        }
    }

    /// nil for Auto, whose bitrate changes.
    var kbps: Int? {
        switch self {
        case .auto: nil
        case .low: 64
        case .normal: 128
        case .high: 256
        }
    }

    /// The files build_library.swift writes in each song's folder.
    fileprivate var playlist: String {
        switch self {
        case .auto: "master.m3u8"
        case .low: "only-low.m3u8"
        case .normal: "only-mid.m3u8"
        case .high: "only-high.m3u8"
        }
    }
}

extension Track {
    /// The playlist to open for this quality; they all sit in the song's folder.
    func streamURL(for quality: AudioQuality) -> URL {
        quality == .auto ? streamURL : streamURL.deletingLastPathComponent().appending(path: quality.playlist)
    }
}
