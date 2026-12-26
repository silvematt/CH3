//
//  MyCH3AppApp.swift
//  MyCH3App
//
//  Created by Mattia Silvestro on 15/12/2026.
//

import SwiftUI
import UIKit

@main
struct MyCH3AppApp: App {
    // The switches in Settings, read by the screens and the services alike.
    @State private var settings: AppSettings
    // Created once here and shared through the environment, so every screen
    // (Library, mini-player, Now Playing, Lab) talks to the same player.
    @State private var engine: PlayerEngine
    // Downloads the start of the songs on screen; the engine plays what it downloaded.
    @State private var prefetcher: Prefetcher
    // Connection, Low Data Mode, mobile data: decides whether prefetching may run.
    @State private var network: NetworkMonitor
    // Created with the app, so the song list starts downloading before any screen appears.
    @State private var catalog = TrackCatalog()
    // One cover cache for every screen, so each cover is downloaded and decoded once.
    @State private var artwork: ArtworkCache
    // The Lock Screen and Control Center player, and headphone buttons.
    @State private var nowPlaying = NowPlayingController()
    // Phone calls and Siri, and headphones coming out.
    @State private var audioSession = AudioSessionController()
    @Environment(\.scenePhase) private var scenePhase
    // App state lives as long as the app's process, so the intro plays on a cold launch
    // and not when the app comes back from the background.
    @State private var showsIntro = true
    // Not one of AppSettings' switches, so "Reset all settings" doesn't bring the onboarding back.
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    init() {
        let settings = AppSettings()
        let network = NetworkMonitor()
        let prefetcher = Prefetcher(network: network, settings: settings)
        _settings = State(initialValue: settings)
        _network = State(initialValue: network)
        _prefetcher = State(initialValue: prefetcher)
        _artwork = State(initialValue: ArtworkCache(settings: settings))
        _engine = State(initialValue: PlayerEngine(prefetcher: prefetcher, settings: settings))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                // The Library is the first screen; Now Playing opens from it, full screen.
                LibraryView()
                    .environment(catalog)
                    .environment(engine)
                    .environment(artwork)
                    .environment(prefetcher)
                    .environment(settings)
                    // Saved covers follow the song list: when an album leaves it, or a cover's
                    // picture changes (new fingerprint), the old file is deleted from the phone.
                    .onChange(of: catalog.tracks, initial: true) { _, tracks in
                        guard !tracks.isEmpty else { return } // no list yet: nothing to compare with
                        artwork.removeUnused(keeping: Set(tracks.map(\.artworkURL)))
                    }
                    // While the app is on screen, the screen stays on, so the buffer and the numbers
                    // can be watched without touching the phone. Once it leaves the screen, the phone
                    // sleeps normally and the music goes on in the background.
                    // Chosen on purpose (Dec 16) against Apple's default advice: "Most apps should let
                    // the system turn off the screen when the idle timer elapses. This includes audio apps."
                    // Settings can switch it off.
                    // Switched off explicitly, because Apple doesn't document what happens to the
                    // setting when an app leaves the screen.
                    .onChange(of: scenePhase == .active && settings.keepsScreenOn, initial: true) { _, staysOn in
                        UIApplication.shared.isIdleTimerDisabled = staysOn
                    }
                    // While a song plays the engine re-reads this switch by itself; paused, it doesn't.
                    .onChange(of: settings.adaptiveBuffer) { engine.updateBufferTarget() }
                    .onChange(of: settings.audioQuality) { engine.qualityChanged() }
                    // Before anything can play, so the first song already reaches the Lock Screen.
                    .onAppear {
                        nowPlaying.start(engine: engine, artwork: artwork)
                        audioSession.start(engine: engine)
                    }
                    // Covered by the onboarding: VoiceOver mustn't reach the list behind it.
                    .accessibilityHidden(!hasSeenOnboarding)

                // Once, between the first launch's intro and the Library, which loads underneath.
                if !hasSeenOnboarding {
                    OnboardingView {
                        withAnimation(.easeInOut(duration: 0.4)) { hasSeenOnboarding = true }
                    }
                    .environment(catalog)
                    .environment(artwork)
                    .transition(.opacity)
                }

                // On top of the app, which is already loading underneath while it plays.
                if showsIntro {
                    LaunchIntroView {
                        showsIntro = false
                        catalog.introDidEnd()
                    }
                }
            }
        }
    }
}
