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
                Text("Loads the first seconds of the songs on screen, so a tap plays almost at once.")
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
                On: the app loads \(Int(BufferPolicy.earlyAhead)) seconds ahead at first, so a skipped song wastes little data. After \
                \(Int(BufferPolicy.skipWindow)) seconds of listening, or if the music stalls, it loads the rest of the song.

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
                Toggle("Playback stats", isOn: $settings.showsPlaybackStats)
                Toggle("Quality badge", isOn: $settings.showsQualityBadge)
            }
            Section {
                Toggle("Loading numbers", isOn: $settings.showsLibraryNumbers)
            } header: {
                Text("Library")
            } footer: {
                Text("The orange lines under the last song: how the list, the covers and the prefetched songs loaded.")
            }
        }
    }
}

struct StorageSettings: View {
    @Environment(ArtworkCache.self) private var artwork
    /// nil until the folder has been measured.
    @State private var size: Int?

    var body: some View {
        SettingsPage(title: "Storage") {
            Section {
                LabeledContent("Saved covers", value: size.map { $0.formatted(.byteCount(style: .file)) } ?? "…")
                Button("Clear saved covers", role: .destructive) {
                    Task {
                        await artwork.clearSaved()
                        size = await artwork.savedSize()
                    }
                }
                .disabled(size == 0)
            } footer: {
                Text("Covers stay on this iPhone, up to 50 MB, so they don't download twice. Cleared covers download again when you next see them.")
            }
        }
        .task { size = await artwork.savedSize() }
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
