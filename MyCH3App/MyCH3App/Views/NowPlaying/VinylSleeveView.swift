import RealityKit
import SwiftUI

/// The hidden 3D record sleeve (decided Dec 18): a double tap on Now Playing's cover turns it into a
/// sleeve you can spin with a finger. RealityKit, Apple's current 3D framework, draws it: Apple marks
/// SceneKit, the older one, deprecated since iOS 26. RealityView needs iOS 18; the app supports 17,
/// so on iOS 17 the taps do nothing.
@available(iOS 18, *)
struct VinylSleeveView: View {
    let front: CGImage
    let back: CGImage
    /// Unique per album: RealityKit tells textures apart by name.
    let name: String
    /// How much of the view's width the sleeve fills when it faces you. Now Playing shrinks the
    /// flat cover to the same size before handing over, so the swap can't be seen.
    let restSize: Float
    /// Becomes true when the sleeve comes into view, which starts its one spin.
    let spinsIn: Bool
    /// Called once the sleeve is built and drawn.
    let onReady: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = SleeveSpin()

    // A 12-inch record sleeve is about 31 cm square and a few millimetres thick. Meters, as in RealityKit.
    private static let side: Float = 0.314
    private static let thickness: Float = 0.004
    /// The camera's lens: Apple's default, written out because the distance below depends on it.
    private static let fieldOfView: Float = 60

    var body: some View {
        let spin = spin
        // RealityView keeps this closure, so holding `spin` here is safe; the frame call below holds
        // it weakly, because `spin` keeps that call alive in turn.
        RealityView { [spin] content in
            guard let sleeve = try? await Self.makeSleeve(front: front, back: back, name: name) else { return }
            content.add(sleeve)
            spin.sleeve = sleeve
            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = Self.fieldOfView
            camera.position = [0, 0, Self.cameraDistance(restSize: restSize)]
            content.add(camera)
            let light = DirectionalLight()
            light.light.intensity = 3000
            light.look(at: .zero, from: [0.2, 0.4, 1], relativeTo: nil)
            content.add(light)
            // RealityKit calls this before every frame it draws: that's what keeps the sleeve
            // turning after the finger lifts.
            spin.frameUpdates = content.subscribe(to: SceneEvents.Update.self) { [weak spin] event in
                spin?.advance(by: Float(event.deltaTime))
            }
            onReady()
        }
        .gesture(turn)
        .task(id: spinsIn) {
            guard spinsIn, !reduceMotion else { return }
            // Let the flat cover finish fading, then flick the sleeve once: exactly one turn,
            // stopped by the same friction as a finger's flick, ending face front.
            try? await Task.sleep(for: .milliseconds(200))
            spin.flick(turns: 1)
        }
        .accessibilityElement()
        .accessibilityLabel("3D record sleeve")
        .accessibilityHint("Drag to turn it")
    }

    private var turn: some Gesture {
        // No minimum distance: a finger that lands on a spinning sleeve catches it at once.
        DragGesture(minimumDistance: 0)
            .onChanged { spin.drag(from: $0.startLocation, by: $0.translation) }
            .onEnded { spin.release(velocity: $0.velocity) }
    }

    /// How far the camera stands so the sleeve's front fills `restSize` of the view: half the
    /// sleeve, over how wide half the lens sees one metre away.
    private static func cameraDistance(restSize: Float) -> Float {
        thickness / 2 + (side / 2) / (restSize * tan(fieldOfView / 2 * .pi / 180))
    }

    private static func makeSleeve(front: CGImage, back: CGImage, name: String) async throws -> ModelEntity {
        let frontTexture = try await TextureResource(image: front, withName: "\(name)-front", options: .init(semantic: .color))
        let backTexture = try await TextureResource(image: back, withName: "\(name)-back", options: .init(semantic: .color))
        func printed(_ texture: TextureResource) -> PhysicallyBasedMaterial {
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(texture: .init(texture))
            material.roughness = 0.7 // matte card, not glossy
            return material
        }
        var edge = PhysicallyBasedMaterial()
        edge.baseColor = .init(tint: UIColor(white: 0.85, alpha: 1))
        edge.roughness = 0.9
        let mesh = MeshResource.generateBox(width: side, height: side, depth: thickness,
                                            cornerRadius: 0.0005, splitFaces: true)
        // With split faces, Apple's material order is: front (+Z), top, back (−Z), bottom, right, left.
        let sleeve = ModelEntity(mesh: mesh, materials: [printed(frontTexture), edge, printed(backTexture), edge, edge, edge])
        sleeve.name = "sleeve"
        return sleeve
    }
}
