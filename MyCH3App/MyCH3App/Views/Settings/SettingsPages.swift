import SwiftUI

// One small page per feature. `@Bindable` turns the shared settings into the two-way bindings a
// switch needs: it shows the value and changes it.

struct PrefetchingSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingsPage(title: "Prefetching") {
            Section {
                Toggle("Enable prefetching", isOn: $settings.prefetching)
            } footer: {
                Text("Loads the first seconds of the songs visible on screen, so that playback starts sooner after a tap.")
            }
            Section {
                Toggle("Show prefetching bars", isOn: $settings.showsPrefetchBars)
                Toggle("Show network warning", isOn: $settings.showsNetworkWarning)
            } footer: {
                Text("The warning is the yellow icon in the Library. It appears when the network keeps prefetching off.")
            }
            .disabled(!settings.prefetching)
            Section {
                Toggle("Prefetch on mobile data", isOn: $settings.prefetchesOnMobileData)
            } footer: {
                Text("Uses mobile data for songs you may never play. Includes personal hotspots. Low Data Mode always keeps prefetching off.")
            }
            .disabled(!settings.prefetching)
        }
    }
}

struct BufferSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingsPage(title: "Adaptive buffer") {
            Section {
                Toggle("Enable adaptive buffer", isOn: $settings.adaptiveBuffer)
            } footer: {
                Text("""
                On: loads \(Int(BufferPolicy.earlyAhead)) seconds ahead at first, so that less data is wasted when a song is skipped. \
                The rest loads after \(Int(BufferPolicy.skipWindow)) seconds of listening, or earlier if playback stalls.

                Off: iOS decides how much to load.
                """)
            }
        }
    }
}

struct OnScreenSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingsPage(title: "On screen") {
            Section("Now Playing") {
                Toggle("Live measurements", isOn: $settings.showsPlaybackStats)
                Toggle("Quality badge", isOn: $settings.showsQualityBadge)
            }
            Section {
                Toggle("Loading numbers", isOn: $settings.showsLibraryNumbers)
            } header: {
                Text("Library")
            } footer: {
                Text("Loading measurements for the song list, covers and prefetching, shown below the last song.")
            }
        }
    }
}

struct StorageSettings: View {
    @Environment(ArtworkCache.self) private var artwork
    /// nil until the folder has been measured.
    @State private var size: Int?
    @State private var asksToClear = false

    var body: some View {
        SettingsPage(title: "Storage") {
            Section {
                LabeledContent("Saved covers", value: size.map { $0.formatted(.byteCount(style: .file)) } ?? "…")
                Button("Clear saved covers", role: .destructive) { asksToClear = true }
                .disabled(size == 0)
            } footer: {
                Text("Covers stay on this iPhone, up to 50 MB, so they don't download twice. Cleared covers download again when you next see them.")
            }
        }
        .task { size = await artwork.savedSize() }
        .alert("Clear saved covers?", isPresented: $asksToClear) {
            Button("Clear", role: .destructive) {
                Task {
                    await artwork.clearSaved()
                    size = await artwork.savedSize()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They download again when you next see them, which uses some data.")
        }
    }
}

struct GeneralSettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingsPage(title: "General") {
            Section {
                Toggle("Keep screen on", isOn: $settings.keepsScreenOn)
            } footer: {
                Text("While the app is open. When you leave it, the screen turns off as usual and the music goes on.")
            }
        }
    }
}
