import SwiftUI

/// Three screens shown once, after the first launch's intro (Dec 19): what the app is, what it
/// shows while streaming, and how algorithms are developed and tested. Short and skippable, as Apple asks:
/// "fast, fun, and optional" (E17). About can show it again.
struct OnboardingView: View {
    /// Called by Skip and by the last screen's button.
    var onFinished: () -> Void

    @Environment(TrackCatalog.self) private var catalog
    @State private var page = 0

    private static let pageCount = 3
    private var isLast: Bool { page == Self.pageCount - 1 }

    var body: some View {
        GeometryReader { screen in
            ZStack {
                GlowBackground()
                VStack(spacing: 0) {
                    skipButton
                    TabView(selection: $page) {
                        OnboardingPage(
                            title: "Stream Lab",
                            text: "An open-source music player for developing and measuring audio streaming algorithms."
                        ) { mark(on: screen) }
                        .tag(0)
                        OnboardingPage(
                            title: "Stream and measure",
                            text: "While a song plays, see how it streams: time from tap to sound, seconds buffered, data downloaded and quality."
                        ) { PlayerDemo(track: demoTrack, isActive: page == 1) }
                        .tag(1)
                        OnboardingPage(
                            title: "Develop and test",
                            text: "Build your own streaming algorithms, then measure the results here. Turn each one on or off in Settings."
                        ) { SettingsDemo(isActive: page == 2) }
                        .tag(2)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    dots
                    continueButton
                }
            }
        }
    }

    /// Long enough for the buffer to be seen growing; the sample before the first list has arrived.
    private var demoTrack: Track {
        catalog.tracks.first { $0.durationSeconds > 150 } ?? .sample
    }

    /// The icon's mark, in the very place and state the intro leaves it: the middle of the whole screen,
    /// safe areas included. So the intro fades and the mark stays. It's part of the first page and leaves
    /// with it: on a fixed layer behind the pages it overlapped the second one during the swipe (Dec 19).
    private func mark(on screen: GeometryProxy) -> some View {
        let insets = screen.safeAreaInsets
        let middle = screen.frame(in: .global).minY - insets.top
            + (insets.top + screen.size.height + insets.bottom) / 2
        return GeometryReader { area in
            IconMarkView(bufferedEnd: IconMark.fullBufferedEnd, playedEnd: IconMark.fullPlayedEnd)
                .frame(width: IconMark.pointSize, height: IconMark.pointSize)
                .position(x: area.size.width / 2, y: middle - area.frame(in: .global).minY)
        }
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
                // Switches at once: cross-faded, the two texts were readable on top of each other.
                .transaction { $0.animation = nil }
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
