import SwiftUI

/// The second screen's picture: Now Playing in small, with a song streaming by the app's own rules
/// (BufferPolicy), six times faster than real so the change at 0:30 is seen. Nothing is downloaded or
/// played: the numbers are an example.
struct PlayerDemo: View {
    let track: Track
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the song started, while the page is in view; nil before that and while it's away.
    @State private var startedAt: Date?
    /// Seconds already shown when the page went away: it picks up from there, because a restart
    /// halfway through a swipe would be seen as a jump.
    @State private var shown = 0.0

    private static let speed = 6.0
    /// How much of the song plays before it starts again.
    private var length: Double { min(90, track.durationSeconds) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !isActive || reduceMotion)) { context in
            let clock = (shown + (startedAt.map { max(0, context.date.timeIntervalSince($0)) } ?? 0)) * Self.speed
            player(at: reduceMotion ? 45 : clock.truncatingRemainder(dividingBy: length))
        }
        .onChange(of: isActive, initial: true) { _, active in
            if active {
                startedAt = .now
            } else if let start = startedAt {
                shown += max(0, Date.now.timeIntervalSince(start))
                startedAt = nil
            }
        }
    }

    private func player(at elapsed: Double) -> some View {
        let duration = track.durationSeconds
        let target = BufferPolicy.target(secondsListened: elapsed, stalls: 0)
        let buffered = bufferedEnd(at: elapsed, duration: duration)
        return VStack(spacing: 14) {
            CoverImage(url: track.artworkURL, pointSize: 400) {
                ZStack {
                    Theme.card
                    Image(systemName: "music.note").font(.largeTitle).foregroundStyle(Theme.secondaryText)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title).font(.headline).foregroundStyle(Theme.primaryText)
                    Text(track.artist).font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                Text("256 kbps")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
            }
            BufferedScrubber(elapsed: elapsed, duration: duration, loadedRanges: [0...buffered], onSeek: { _ in })
                .padding(.top, -12) // its 44 pt touch area isn't needed in a picture
            VStack(spacing: 3) {
                Text("Buffered \(Int(buffered - elapsed)) s ahead")
                Text("Target \(target == .ahead(seconds: BufferPolicy.earlyAhead) ? "20 s ahead" : "whole song") · \(Int64(buffered * 32_000).formatted(.byteCount(style: .file))) downloaded")
                Text(verbatim: "Tap to sound \(SettingsDemo.prefetchedTime) ms · prefetched")
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(Theme.accent)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 28).fill(Theme.nowPlayingBackground.opacity(0.85)))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(Theme.primaryText.opacity(0.12), lineWidth: 1))
        .dynamicTypeSize(.large) // a picture of the app, not text to read: it keeps its proportions
        .frame(maxWidth: 300)
    }

    /// 20 s ahead at first; from 0:30 on, the rest of the song comes in quickly.
    private func bufferedEnd(at elapsed: Double, duration: Double) -> Double {
        let early = elapsed + BufferPolicy.earlyAhead
        guard elapsed > BufferPolicy.skipWindow else { return min(duration, early) }
        return min(duration, early + (elapsed - BufferPolicy.skipWindow) * 8)
    }
}

/// The third screen's picture: the two switches, and what switching prefetching does to the
/// measurement.
struct SettingsDemo: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var prefetching = true

    // Medians of 10 songs each on my iPhone 17 over Wi-Fi, Dec 20 (LEARNING_LOG.md, Experiment 1).
    static let prefetchedTime = 85
    private static let plainTime = 509

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 0) {
                row("Prefetching", icon: "bolt.fill", isOn: prefetching)
                Divider().padding(.leading, 52)
                row("Adaptive buffer", icon: "waveform.path.ecg", isOn: true)
            }
            .background(card)
            VStack(spacing: 4) {
                Text("Tap to sound").font(.subheadline).foregroundStyle(Theme.secondaryText)
                Text(verbatim: "\(prefetching ? Self.prefetchedTime : Self.plainTime) ms")
                    .font(.system(size: 44, weight: .bold).monospacedDigit())
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText())
                Text(prefetching ? "prefetched" : "not prefetched")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(card)
        }
        .dynamicTypeSize(.large)
        .frame(maxWidth: 320)
        // Flips only while the page is in view, and stays as it is when it leaves, so nothing jumps
        // during a swipe. With Reduce Motion nothing flips.
        .task(id: isActive) {
            guard isActive, !reduceMotion else { return }
            while true {
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
                withAnimation(.easeInOut(duration: 0.4)) { prefetching.toggle() }
            }
        }
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(Theme.card.opacity(0.9))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Theme.primaryText.opacity(0.1), lineWidth: 1))
    }

    private func row(_ title: String, icon: String, isOn: Bool) -> some View {
        Toggle(isOn: .constant(isOn)) {
            HStack(spacing: 14) {
                Image(systemName: icon).foregroundStyle(Theme.secondaryText).frame(width: 22)
                Text(title).foregroundStyle(Theme.primaryText)
            }
        }
        .tint(Theme.accent)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}
