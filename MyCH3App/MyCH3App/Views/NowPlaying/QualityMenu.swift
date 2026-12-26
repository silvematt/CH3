import SwiftUI

/// The quality badge, and since Dec 26 also the quickest way to change the quality: a tap opens the
/// same choices as Settings › Audio quality, and changes the same setting. Either way the song
/// carries on from where it was, at the new quality (PlayerEngine.qualityChanged).
///
/// The number stays what the player reports, never the setting: on Auto it changes by itself.
/// A view of its own, so it's redrawn only when the quality changes. Inside NowPlayingView it would
/// be redrawn four times a second with the clock, also while the menu is open.
struct QualityMenu: View {
    @Environment(PlayerEngine.self) private var engine
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Menu {
            // Toggles, not a Picker: in a menu, an inline picker hides the section's title (seen Dec 26).
            Section("Audio quality") {
                ForEach(AudioQuality.allCases) { quality in
                    Toggle(quality.label, isOn: Binding {
                        settings.audioQuality == quality
                    } set: { _ in
                        settings.audioQuality = quality
                    })
                }
            }
        } label: {
            badge
        }
        .menuOrder(.fixed)
        .accessibilityLabel(spokenQuality)
        .accessibilityHint("Changes the audio quality")
    }

    // Orange: the live bitrate is part of the learning goal. It changes on its own
    // when AVPlayer switches quality level, so the number rolls instead of jumping.
    private var badge: some View {
        HStack(spacing: 4) {
            // A lock when the quality can't change by itself: without it, 256 chosen by the player on
            // Auto and 256 forced look the same.
            if isFixed {
                Image(systemName: "lock.fill")
                    .imageScale(.small)
            }
            // A dash until the player reports a quality. The badge never disappears: with a quality
            // too heavy for the network, it's the way back to Auto.
            Text("\(engine.qualityKbps.map(String.init) ?? "–") kbps")
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.default, value: engine.qualityKbps)
            Image(systemName: "chevron.down")
                .imageScale(.small)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(Theme.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .overlay(Capsule().stroke(Theme.accent, lineWidth: 1))
        // A long title gives way, not the badge.
        .fixedSize()
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }

    private var isFixed: Bool { engine.loadedQuality != .auto }

    private var spokenQuality: String {
        let quality = engine.qualityKbps.map { "\($0) kilobits per second" } ?? "not known yet"
        return "Streaming quality, \(quality)" + (isFixed ? ", fixed" : "")
    }
}
