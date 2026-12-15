//
//  MyCH3AppApp.swift
//  MyCH3App
//
//  Created by Mattia Silvestro on 15/12/2026.
//

import SwiftUI

@main
struct MyCH3AppApp: App {
    // Created once here and shared through the environment, so every screen
    // (Library, mini-player, Now Playing, Lab) talks to the same player.
    @State private var engine = PlayerEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(engine)
        }
    }
}
