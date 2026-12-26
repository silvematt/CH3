import SwiftUI

/// Opened from the gear in the Library. One row per feature, laid out like iOS's own Settings, so it
/// works the way people already know. Nothing iOS controls itself (dark mode, text size, Reduce
/// Motion) is repeated here, as Apple asks (E16).
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var asksToReset = false

    var body: some View {
        NavigationStack {
            SettingsPage(title: "Settings") {
                // What changes how songs stream, with its state readable at a glance.
                Section {
                    row("Prefetching", icon: "bolt.fill", state: settings.prefetching ? "On" : "Off") { PrefetchingSettings() }
                    row("Adaptive buffer", icon: "waveform.path.ecg", state: settings.adaptiveBuffer ? "On" : "Off") { BufferSettings() }
                    row("Audio quality", icon: "hifispeaker.fill", state: settings.audioQuality.name) { QualitySettings() }
                }
                Section {
                    row("General", icon: "gearshape.fill") { GeneralSettings() }
                    row("On screen", icon: "eye.fill") { OnScreenSettings() }
                    row("Storage", icon: "internaldrive.fill") { StorageSettings() }
                }
                Section {
                    row("About", icon: "info.circle.fill") { AboutView() }
                }
                Section {
                    Button("Reset all settings", role: .destructive) { asksToReset = true }
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Reset all settings?", isPresented: $asksToReset) {
                Button("Reset", role: .destructive) { settings.resetAll() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every setting goes back to its default. Your songs and cached covers stay.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(
        _ title: String, icon: String, state: String? = nil,
        @ViewBuilder destination: () -> some View
    ) -> some View {
        NavigationLink(destination: destination) {
            LabeledContent {
                if let state { Text(state) }
            } label: {
                Label {
                    Text(title)
                } icon: {
                    Image(systemName: icon).foregroundStyle(Theme.secondaryText)
                }
            }
        }
    }
}

/// The look every Settings page shares: the app's own background and cards, orange switches.
struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        List {
            Group { content }
                .listRowBackground(Theme.card)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // iOS's default switch is green, too close to another music app's colour on a dark screen.
        .tint(Theme.accent)
    }
}

#Preview {
    SettingsView()
        .environment(AppSettings())
        .environment(ArtworkCache())
        .environment(TrackCatalog())
}
