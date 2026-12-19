import SwiftUI

/// A short intro on every cold launch (decided Dec 16; it may move to onboarding later): the icon's
/// buffer bar fills, then the intro fades and the app shows.
///
/// Its first frame is exactly the launch image iOS shows before any app code runs
/// (Info.plist › UILaunchScreen), so the hand-over from iOS to the app can't be seen.
/// Apple's guidelines ask for that: a launch screen "nearly identical" to the first screen,
/// or people see "an unpleasant flash" (E8).
struct LaunchIntroView: View {
    /// Called once the intro has faded out, so the app can remove it.
    var onFinished: () -> Void

    // Total 1.2 s. The first version took 0.7 s; on the device it felt too quick, so it's slower on
    // purpose (Dec 16), now past the 1-second limit for "the user's flow of thought to stay
    // uninterrupted" (E9). The split is taste, not evidence: tune it on the device.
    private static let bufferDuration = 0.45  // the grey buffered part fills the whole bar
    private static let playDuration = 0.45    // then the played part and the knob follow, as in playback
    private static let hold = 0.1             // a beat with the bar full
    private static let fadeDuration = 0.2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var started = false
    @State private var bufferedEnd = IconMark.startEnd
    @State private var playedEnd = IconMark.startEnd
    @State private var opacity = 1.0

    var body: some View {
        ZStack {
            Color(hex: IconMark.background)
            IconMarkView(bufferedEnd: bufferedEnd, playedEnd: playedEnd)
                .frame(width: IconMark.pointSize, height: IconMark.pointSize)
        }
        // iOS centres the launch image on the whole screen, not inside the safe area, so the
        // intro must too, or the mark would jump by the height of the status bar.
        .ignoresSafeArea()
        .opacity(opacity)
        // Decoration only: VoiceOver shouldn't stop on it.
        .accessibilityHidden(true)
        // Wait until the app is active. The view exists earlier, while iOS still shows its launch
        // picture, and an intro started then played out unseen behind it (simulator recording, Dec 16).
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active, !started else { return }
            started = true
            Task { await play() }
        }
    }

    private func play() async {
        // With Reduce Motion on, nothing slides: the intro only fades.
        if !reduceMotion {
            withAnimation(.easeInOut(duration: Self.bufferDuration)) { bufferedEnd = IconMark.fullBufferedEnd }
            try? await Task.sleep(for: .seconds(Self.bufferDuration))
            withAnimation(.easeInOut(duration: Self.playDuration)) { playedEnd = IconMark.fullPlayedEnd }
            try? await Task.sleep(for: .seconds(Self.playDuration + Self.hold))
        }
        withAnimation(.easeIn(duration: Self.fadeDuration)) { opacity = 0 }
        try? await Task.sleep(for: .seconds(Self.fadeDuration))
        onFinished()
    }
}

/// The icon's mark with its bar filled up to the two given places. Also on the first onboarding screen.
struct IconMarkView: View {
    var bufferedEnd: CGFloat
    var playedEnd: CGFloat

    var body: some View {
        ZStack {
            MarkPart(kind: .triangle).fill(Color(hex: IconMark.orange))
            MarkPart(kind: .track).fill(Color(hex: IconMark.track))
            MarkPart(kind: .bar, position: bufferedEnd).fill(Color(hex: IconMark.buffered))
            MarkPart(kind: .bar, position: playedEnd).fill(Color(hex: IconMark.played))
            MarkPart(kind: .knob, position: playedEnd).fill(Color(hex: IconMark.played))
        }
    }
}

/// One piece of the icon's mark, scaled from the icon's 1024 grid to the view's size.
/// `position` is where a bar ends or where the knob stands; because it's the shape's
/// `animatableData`, SwiftUI slides it smoothly instead of jumping.
private nonisolated struct MarkPart: Shape {
    enum Kind { case triangle, track, bar, knob }
    var kind: Kind
    var position: CGFloat = 0

    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let shape = switch kind {
        case .triangle: IconMark.triangle()
        case .track: IconMark.fullTrack()
        case .bar: IconMark.bar(to: position)
        case .knob: IconMark.knob(at: position)
        }
        let scale = CGAffineTransform(scaleX: rect.width / IconMark.grid, y: rect.height / IconMark.grid)
        return Path(shape).applying(scale)
    }
}

#Preview {
    LaunchIntroView {}
}
