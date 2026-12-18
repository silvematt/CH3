import RealityKit
import UIKit

/// How the 3D sleeve turns (Dec 18). The finger turns it directly, as if rolling it under the
/// finger; let go and it keeps the finger's speed, then slows down with the friction of an iOS
/// scroll view, so a flick goes as far as people already expect from scrolling (E12).
///
/// A plain class, not @Observable: it moves the model on every frame RealityKit draws, and SwiftUI
/// doesn't need to redraw the screen for that. iOS 18, like the sleeve itself.
@available(iOS 18, *)
@MainActor
final class SleeveSpin {
    weak var sleeve: Entity?
    /// RealityKit's call before each frame, kept for as long as the sleeve is on screen.
    var frameUpdates: EventSubscription?

    /// Turning speed in radians per second, around the screen's axes: x turns it up or down,
    /// y sideways.
    private var velocity: SIMD3<Float> = .zero
    private var dragStart: CGPoint?
    private var lastTranslation: CGSize = .zero

    /// Half a turn per 200 points of drag: taste, tuned on the device.
    private static let radiansPerPoint = Float.pi / 200
    /// A scroll view keeps 0.998 of its speed every millisecond (E12). Over a second that's
    /// e^-2: one second after the finger lifts, the sleeve turns at 13.5% of the speed it had.
    private static let friction = -log(Float(UIScrollView.DecelerationRate.normal.rawValue)) * 1000
    /// At most 3 turns a second, so a hard flick never blurs into a strobe: taste.
    private static let topSpeed = 3 * 2 * Float.pi
    /// Slower than about 1° a second can't be seen: that counts as stopped.
    private static let restSpeed: Float = 0.02

    /// A finger is on the sleeve: it holds it, so any spin stops, and it turns with the finger.
    func drag(from start: CGPoint, by translation: CGSize) {
        velocity = .zero
        // A new start point means a new touch, even if the last one was cancelled without ending.
        let last = start == dragStart ? lastTranslation : .zero
        dragStart = start
        lastTranslation = translation
        // Right turns it around the vertical axis, down around the horizontal one: the face under
        // the finger moves with the finger.
        let moved = SIMD3(Float(translation.height - last.height), Float(translation.width - last.width), 0)
        turn(by: moved * Self.radiansPerPoint)
    }

    /// The finger lifted: the sleeve keeps the speed the finger had.
    func release(velocity finger: CGSize) {
        dragStart = nil
        var spin = SIMD3(Float(finger.height), Float(finger.width), 0) * Self.radiansPerPoint
        let speed = simd_length(spin)
        if speed > Self.topSpeed { spin *= Self.topSpeed / speed }
        velocity = spin
    }

    /// Spins it sideways just fast enough for friction to stop it after `turns` full turns: with
    /// this friction a spin travels its speed ÷ friction before it stops.
    func flick(turns: Float) {
        velocity = [0, turns * 2 * .pi * Self.friction, 0]
    }

    /// Called by RealityKit before each frame.
    func advance(by seconds: Float) {
        guard velocity != .zero else { return }
        let kept = exp(-Self.friction * seconds)
        // Exactly the angle friction allows in this time, so a 60 Hz and a 120 Hz screen turn it the same.
        turn(by: velocity * (1 - kept) / Self.friction)
        velocity *= kept
        if simd_length(velocity) < Self.restSpeed {
            // The last fraction of a degree at once, so a flick of whole turns ends face front.
            turn(by: velocity / Self.friction)
            velocity = .zero
        }
    }

    /// Turns the sleeve around the screen's axes, whichever way it faces now.
    private func turn(by rotation: SIMD3<Float>) {
        let angle = simd_length(rotation)
        guard let sleeve, angle > 0 else { return }
        sleeve.orientation = simd_normalize(simd_quatf(angle: angle, axis: rotation / angle) * sleeve.orientation)
    }
}
