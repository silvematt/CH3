//
//  ContentView.swift
//  MyCH3App
//
//  Created by Mattia Silvestro on 15/12/2026.
//

import SwiftUI

struct ContentView: View {
    @Environment(PlayerEngine.self) private var engine

    // Temporary: one hard-coded song until TrackCatalog reads tracks.json.
    private let testStream = URL(string: "https://silvematt.github.io/academy-music-cdn/hls/oceanking-september/master.m3u8")!

    var body: some View {
        VStack(spacing: 24) {
            Text("September")
                .font(.title.bold())
            Text("OceanKing")
                .foregroundStyle(.secondary)

            Button {
                if engine.wantsToPlay {
                    engine.pause()
                } else {
                    engine.play(url: testStream)
                }
            } label: {
                Image(systemName: engine.wantsToPlay ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 72))
            }
            // Icon-only button: VoiceOver needs words, not "play.circle.fill".
            .accessibilityLabel(engine.wantsToPlay ? "Pause" : "Play")

            observationReadout
        }
        .padding()
    }

    // Temporary: shows the raw observations so we can watch them change on the device.
    // The Now Playing screen replaces it with the scrubber and status line.
    private var observationReadout: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            GridRow { Text("Status"); Text(statusText) }
            GridRow { Text("Position"); Text("\(time(engine.elapsed)) / \(time(engine.duration))") }
            GridRow { Text("Buffered until"); Text(time(engine.bufferedUntil)) }
            GridRow { Text("Buffered ahead"); Text("\(Int(engine.bufferedAhead)) s") }
            if let error = engine.errorMessage {
                GridRow { Text("Error"); Text("\(error) · tap play to retry").foregroundStyle(.red) }
            }
        }
        .font(.callout.monospacedDigit())
    }

    private var statusText: String {
        if engine.isPlaying { return "Playing" }
        if engine.isBuffering { return "Waiting · \(engine.waitingReason ?? "…")" }
        return "Paused"
    }

    private func time(_ seconds: Double) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}

#Preview {
    ContentView()
        .environment(PlayerEngine())
}
