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

struct QualitySettings: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        SettingsPage(title: "Audio quality") {
            Section {
                Picker("Audio quality", selection: $settings.audioQuality) {
                    ForEach(AudioQuality.allCases) { quality in
                        Text(quality.kbps.map { "\(quality.name) (\($0) kbps)" } ?? quality.name)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } footer: {
                Text("""
                Auto: the quality follows your connection.

                Low, Normal and High: the quality never changes. On a slow connection, a song can take long to start or not start at all. Useful for testing songs and algorithms at one quality.

                A change applies from the next song.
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
    @Environment(AppSettings.self) private var settings
    @Environment(ArtworkCache.self) private var artwork
    /// nil until the folder has been measured.
    @State private var size: Int?
    @State private var asksToClear = false
    @State private var asksToStopCaching = false

    /// Not a plain `$settings.cachesCovers`: switching off deletes the cached covers, so it may have
    /// to ask first, and the setting only changes after the answer.
    private var cachesCovers: Binding<Bool> {
        Binding {
            settings.cachesCovers
        } set: { isOn in
            if isOn { settings.cachesCovers = true } else { askToStopCaching() }
        }
    }

    var body: some View {
        SettingsPage(title: "Storage") {
            Section {
                Toggle("Cache covers", isOn: cachesCovers)
            } footer: {
                Text("""
                On: covers stay on this iPhone, up to 50 MB, so they don't download twice.

                Off: covers download every time they appear. Useful for testing songs and algorithms without cached covers.
                """)
            }
            Section {
                LabeledContent("Cached covers", value: size.map { $0.formatted(.byteCount(style: .file)) } ?? "…")
                Button("Clear cached covers", role: .destructive) { asksToClear = true }
                .disabled(size == 0)
            } footer: {
                Text("Cleared covers download again when you next see them.")
            }
        }
        .task { size = await artwork.savedSize() }
        .alert("Clear cached covers?", isPresented: $asksToClear) {
            Button("Clear", role: .destructive) {
                Task { await clear() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They download again when you next see them, which uses some data.")
        }
        .alert("Stop caching covers?", isPresented: $asksToStopCaching) {
            Button("Turn off", role: .destructive) {
                Task { await stopCaching() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The covers cached on this iPhone (\((size ?? 0).formatted(.byteCount(style: .file)))) will be deleted. Covers will then download every time they appear, which uses more data.")
        }
    }

    private func askToStopCaching() {
        Task {
            // Measured again: the Library may have cached more covers since this page opened.
            size = await artwork.savedSize()
            if size == 0 { await stopCaching() } else { asksToStopCaching = true }
        }
    }

    private func stopCaching() async {
        // The switch first, so nothing is cached again while the covers are being deleted.
        settings.cachesCovers = false
        await clear()
    }

    private func clear() async {
        await artwork.clearSaved()
        size = await artwork.savedSize()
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
