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
                if engine.isPlaying {
                    engine.pause()
                } else {
                    engine.play(url: testStream)
                }
            } label: {
                Image(systemName: engine.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 72))
            }
            // Icon-only button: VoiceOver needs words, not "play.circle.fill".
            .accessibilityLabel(engine.isPlaying ? "Pause" : "Play")
        }
        .padding()
    }
}

#Preview {
    ContentView()
        .environment(PlayerEngine())
}
