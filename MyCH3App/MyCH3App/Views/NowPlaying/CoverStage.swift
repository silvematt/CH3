import SwiftUI

/// The cover's place on Now Playing: the flat cover, which a double tap turns into the hidden 3D
/// sleeve (decided Dec 18), and the ✕ turns back. The swap is staged so it reads as "this became
/// an object": the cover lifts towards you while a glow in its own colours flares behind it, it
/// settles to the sleeve's size, and the sleeve takes over with one spin. Timings are taste.
///
/// RealityKit takes a few hundred milliseconds to start (measured in the simulator), so the sleeve
/// is built hidden under the lifted cover, which holds still meanwhile: a hitch can't show when
/// nothing moves.
struct CoverStage<Cover: View>: View {
    let track: Track
    @ViewBuilder let cover: Cover

    @Environment(PlayerEngine.self) private var engine
    @Environment(ArtworkCache.self) private var artworkCache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The sleeve exists, built under the cover, but may still be hidden.
    @State private var buildsSleeve = false
    /// The sleeve shows and the flat cover is gone.
    @State private var showsSleeve = false
    /// The flat cover's size: above 1 while it lifts, then the sleeve's resting size.
    @State private var coverScale: CGFloat = 1
    /// The glow's strength, from 0 (none) to 1 (the flare).
    @State private var glow: Double = 0
    @State private var sleeveImages: SleeveImages?
    /// The opening's waiting part, kept so a close can cancel it before it builds the sleeve.
    @State private var opening: Task<Void, Never>?

    private struct SleeveImages {
        let key: URL // the album's cover address: a new album means new pictures
        let front: CGImage
        let back: CGImage
    }

    /// How much of the square the sleeve fills when it faces you: room for its corners as it turns.
    private static var restSize: CGFloat { 0.88 }

    var body: some View {
        ZStack {
            if buildsSleeve {
                if #available(iOS 18, *) {
                    sleeve
                        .opacity(showsSleeve ? 1 : 0)
                        .accessibilityHidden(!showsSleeve)
                }
            }
            if !showsSleeve {
                flatCover
            }
        }
        .background { glowLayer }
        // Felt as well as seen (Dec 20): a light tap as the cover lifts, which also answers the double
        // tap while a slow first start keeps the sleeve waiting, and a firm one as it turns 3D.
        // Closing stays silent.
        .sensoryFeedback(.impact(weight: .light), trigger: opening != nil) { _, isOpening in isOpening }
        .sensoryFeedback(.impact(weight: .heavy), trigger: showsSleeve) { _, isShown in isShown }
        // A new song, by skip, previous or the last one ending, puts its flat cover back (decided Dec 18).
        .onChange(of: track.id) { close() }
    }

    private var flatCover: some View {
        cover
            .scaleEffect(coverScale)
            // Coming back, it grows from the sleeve's size; leaving, it only fades, already at that size.
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .scale(scale: Self.restSize).combined(with: .opacity),
                removal: .opacity))
            // A hidden interaction, so it isn't announced; on iOS 17 it does nothing.
            .onTapGesture(count: 2) { open() }
    }

    /// A blurred copy of the cover behind it: a glow in the album's own colours.
    private var glowLayer: some View {
        // The same size as the cover's, so it comes from the same decoded picture in memory.
        CoverImage(url: track.artworkURL, pointSize: 400) { Color.clear }
            .aspectRatio(1, contentMode: .fit)
            .scaleEffect(coverScale)
            .saturation(1.6)
            .blur(radius: 40)
            .opacity(glow)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func open() {
        guard #available(iOS 18, *), !buildsSleeve else { return }
        if !reduceMotion {
            // 1. The cover lifts towards you and the glow flares.
            withAnimation(.easeOut(duration: 0.2)) {
                coverScale = 1.08
                glow = 1
            }
        }
        opening = Task {
            // Both pictures take about 45 ms, well inside the lift. Without a cover to print
            // (not downloaded yet, offline), it sinks back.
            guard await loadSleeveImages() else { return close() }
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(200)) }
            // A song change meanwhile closed it: don't build the sleeve after all.
            guard !Task.isCancelled else { return }
            // 2. Build the sleeve under the cover, which holds still, lifted and glowing.
            buildsSleeve = true
        }
    }

    /// 3. The sleeve is built: the cover settles to exactly its size and hands over, the sleeve
    /// spins once, and the glow calms to a soft halo.
    private func sleeveIsReady() {
        guard buildsSleeve, !showsSleeve else { return }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.3)) { coverScale = Self.restSize; glow = 0.35; showsSleeve = true }
            return
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            coverScale = Self.restSize
        } completion: {
            withAnimation(.easeInOut(duration: 0.2)) { showsSleeve = true }
            withAnimation(.easeOut(duration: 1.2)) { glow = 0.35 }
        }
    }

    private func close() {
        opening?.cancel()
        opening = nil
        withAnimation(.easeInOut(duration: 0.3)) {
            showsSleeve = false
            buildsSleeve = false
            coverScale = 1
            glow = 0
        }
    }

    @available(iOS 18, *)
    private var sleeve: some View {
        // The same square the cover had, so the sleeve takes its place exactly.
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let images = sleeveImages, images.key == track.artworkURL {
                    VinylSleeveView(front: images.front, back: images.back, name: images.key.absoluteString,
                                    restSize: Float(Self.restSize), spinsIn: showsSleeve, onReady: sleeveIsReady)
                } else {
                    ProgressView().tint(Theme.primaryText)
                }
            }
            .overlay(alignment: .topTrailing) { closeButton }
            .transition(.opacity)
    }

    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.primaryText)
                .frame(width: 32, height: 32)
                .background(Theme.card, in: Circle())
                // The visible circle is 32 pt; the touch target is the brief's 44 pt.
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Close 3D sleeve")
    }

    /// The front is the cover the app already has; the back is drawn from the album's songs.
    /// False when there's no cover to print.
    @discardableResult
    private func loadSleeveImages() async -> Bool {
        let track = track
        guard sleeveImages?.key != track.artworkURL else { return true }
        // 600 px: the covers' own size; the cache never scales them up.
        guard let front = await artworkCache.image(for: track.artworkURL, pixelSize: 600)?.cgImage,
              let back = SleeveBack.render(for: track, from: engine.queue) else { return false }
        sleeveImages = SleeveImages(key: track.artworkURL, front: front, back: back)
        return true
    }
}
