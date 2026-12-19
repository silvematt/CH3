import SwiftUI

/// The onboarding's background: one soft light in the icon's orange, coming up from the bottom of the
/// screen and breathing slowly. It stays in its place on purpose (Dec 19): drifting lights, and then
/// a light that rose with each swipe, were both tried and distracted from the text.
struct GlowBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Half a breath, in or out. Taste, not evidence: tune it on the device.
    private static let halfBreath = 3.5

    var body: some View {
        GeometryReader { geo in
            let diameter = geo.size.width * 2.8
            ZStack {
                Theme.background
                Circle()
                    .fill(RadialGradient(stops: Self.falloff, center: .center, startRadius: 0, endRadius: diameter / 2))
                    .frame(width: diameter, height: diameter)
                    // 0 is breathed out, 1 breathed in. With Reduce Motion on it stays breathed in.
                    .phaseAnimator(reduceMotion ? [1.0] : [0.0, 1.0]) { light, breath in
                        light
                            .opacity(0.78 + 0.22 * breath)
                            .scaleEffect(1 + 0.05 * breath)
                    } animation: { _ in .easeInOut(duration: Self.halfBreath) }
                    // The centre stays below the screen, so the brightest part is never behind the text.
                    .position(x: geo.size.width / 2, y: geo.size.height * 1.12)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    /// Bright at the centre, then gently to nothing, so no edge shows. The colour turns a deeper
    /// orange on the way out: the accent itself, dimmed on dark grey, reads as brown.
    private static let falloff: [Gradient.Stop] = stride(from: 0.0, through: 1.0, by: 0.1).map { distance in
        let towardsEdge = min(1, distance * 1.6)
        let color = Color(red: 1, green: 0.635 - 0.3 * towardsEdge, blue: 0.298 * (1 - towardsEdge))
        return .init(color: color.opacity(pow(1 - distance, 1.8)), location: distance)
    }
}

#Preview {
    GlowBackground()
}
