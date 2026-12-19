import SwiftUI

/// Three screens shown once, after the first launch's intro (Dec 19): what the app is, what it
/// shows while streaming, and where the algorithms are configured. Short and skippable, as Apple asks:
/// "fast, fun, and optional" (E17). About can show it again.
struct OnboardingView: View {
    /// Called by Skip and by the last screen's button.
    var onFinished: () -> Void

    @Environment(TrackCatalog.self) private var catalog
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0

    private static let pageCount = 3
    private var isLast: Bool { page == Self.pageCount - 1 }

    var body: some View {
        ZStack {
            GlowBackground()
            mark
            VStack(spacing: 0) {
                skipButton
                TabView(selection: $page) {
                    OnboardingPage(
                        title: "Stream Lab",
                        text: "A music player for developing and measuring audio streaming algorithms."
                    ) { Color.clear } // the mark stands behind this page
                    .tag(0)
                    OnboardingPage(
                        title: "Stream and measure",
                        text: "While a song plays, see how it streams: time from tap to sound, seconds buffered, data and quality."
                    ) { PlayerDemo(track: demoTrack, isActive: page == 1) }
                    .tag(1)
                    OnboardingPage(
                        title: "Configure the algorithms",
                        text: "Develop streaming algorithms, then test them and measure the results here. Turn each one on or off in Settings."
                    ) { SettingsDemo(isActive: page == 2) }
                    .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                dots
                continueButton
            }
        }
    }

    /// Long enough for the buffer to be seen growing; the sample before the first list has arrived.
    private var demoTrack: Track {
        catalog.tracks.first { $0.durationSeconds > 150 } ?? .sample
    }

    /// The icon's mark, in the very place and state the intro leaves it, so the intro fades and the
    /// mark stays. It belongs to the first page only.
    private var mark: some View {
        IconMarkView(bufferedEnd: IconMark.fullBufferedEnd, playedEnd: IconMark.fullPlayedEnd)
            .frame(width: IconMark.pointSize, height: IconMark.pointSize)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .opacity(page == 0 ? 1 : 0)
            .scaleEffect(page == 0 || reduceMotion ? 1 : 0.8)
            .animation(.easeInOut(duration: 0.35), value: page)
            .accessibilityHidden(true)
    }

    private var skipButton: some View {
        Button("Skip", action: onFinished)
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.primaryText.opacity(0.7))
            .frame(minWidth: 44, minHeight: 44)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // Hidden, not removed, so nothing moves on the last screen.
            .opacity(isLast ? 0 : 1)
            .disabled(isLast)
            .accessibilityHidden(isLast)
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0..<Self.pageCount, id: \.self) { index in
                Capsule()
                    .fill(index == page ? Theme.primaryText : Theme.primaryText.opacity(0.3))
                    .frame(width: index == page ? 20 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: page)
        .padding(.vertical, 20)
        .accessibilityElement()
        .accessibilityLabel("Page \(page + 1) of \(Self.pageCount)")
    }

    // White with black text, like the app's play button: it stands out on the orange glow.
    private var continueButton: some View {
        Button {
            if isLast { onFinished() } else { withAnimation { page += 1 } }
        } label: {
            Text(isLast ? "Get started" : "Continue")
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Capsule().fill(Theme.primaryText))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

/// One screen: a picture above, a title and a sentence below.
private struct OnboardingPage<Picture: View>: View {
    let title: String
    let text: String
    @ViewBuilder let picture: Picture

    var body: some View {
        VStack(spacing: 24) {
            picture
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // The pictures show what the sentence below says, so VoiceOver reads the sentence.
                .accessibilityHidden(true)
                .allowsHitTesting(false)
            VStack(spacing: 10) {
                Text(title)
                    .font(.title.bold())
                    .foregroundStyle(Theme.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Text(text)
                    .font(.body)
                    .foregroundStyle(Theme.primaryText.opacity(0.8))
            }
            .multilineTextAlignment(.center)
            // The picture gives way first when the text is set large.
            .fixedSize(horizontal: false, vertical: true)
            .layoutPriority(1)
        }
        .padding(.horizontal, 28)
    }
}

#Preview {
    OnboardingView {}
        .environment(TrackCatalog())
        .environment(ArtworkCache())
        .preferredColorScheme(.dark)
}
