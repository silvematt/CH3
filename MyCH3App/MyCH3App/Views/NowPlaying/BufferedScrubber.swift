import SwiftUI

/// Three layers, back to front: not loaded, buffered, played.
/// Every downloaded range is drawn, not only the one ahead of the playhead,
/// so after a seek you can see the gap the player still has to fill.
struct BufferedScrubber: View {
    let elapsed: Double
    let duration: Double
    let loadedRanges: [ClosedRange<Double>]
    let onSeek: (Double) -> Void

    // While the finger is down, show the finger's position and ignore the player's time;
    // otherwise the knob would jump back every 0.25 s.
    @State private var dragPosition: Double?

    private var position: Double { dragPosition ?? elapsed }
    private var knob: CGFloat { dragPosition == nil ? 12 : 18 }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.notLoaded)
                    ForEach(loadedRanges, id: \.self) { range in
                        Capsule().fill(Theme.buffered)
                            .frame(width: max(0, x(range.upperBound, width) - x(range.lowerBound, width)))
                            .offset(x: x(range.lowerBound, width))
                    }
                    Capsule().fill(Theme.primaryText)
                        .frame(width: x(position, width))
                    Circle().fill(Theme.primaryText)
                        .frame(width: knob, height: knob)
                        .offset(x: x(position, width) - knob / 2)
                }
                .frame(height: 4)
                // The bar is 4 pt tall, but the whole 44 pt row reacts to the finger.
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { dragPosition = seconds(at: $0.location.x, width) }
                        .onEnded {
                            onSeek(seconds(at: $0.location.x, width))
                            dragPosition = nil
                        }
                )
                .disabled(duration <= 0)
            }
            .frame(height: 44)
            .animation(.easeOut(duration: 0.15), value: dragPosition == nil)

            HStack {
                Text(position.minuteSecond)
                Spacer()
                Text("-" + max(0, duration - position).minuteSecond)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(Theme.secondaryText)
        }
        // VoiceOver: one element that reads the position and moves 10 s per swipe up or down.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Position")
        .accessibilityValue("\(position.minuteSecond) of \(duration.minuteSecond)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onSeek(min(duration, position + 10))
            case .decrement: onSeek(max(0, position - 10))
            @unknown default: break
            }
        }
    }

    private func x(_ seconds: Double, _ width: CGFloat) -> CGFloat {
        guard duration > 0 else { return 0 }
        return width * CGFloat(min(max(seconds / duration, 0), 1))
    }

    private func seconds(at x: CGFloat, _ width: CGFloat) -> Double {
        guard width > 0 else { return 0 }
        return duration * Double(min(max(x / width, 0), 1))
    }
}

#Preview {
    BufferedScrubber(elapsed: 40, duration: 149, loadedRanges: [0...70, 100...118], onSeek: { _ in })
        .padding()
        .background(.black)
}
