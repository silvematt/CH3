import SwiftUI

/// What the app is for (the first sentence of the TestFlight description), its version and the music
/// credits. The credits come from the song list, so a new album gets its own without touching this
/// screen. CC0 asks for no credit; the artist gets one anyway.
struct AboutView: View {
    @Environment(TrackCatalog.self) private var catalog
    @State private var showsOnboarding = false

    private struct Album: Identifiable {
        let name: String
        let artist: String
        let license: String
        let page: URL?
        var songs: Int
        var id: String { name + artist }
    }

    private static let sourceCode = URL(string: "https://github.com/silvematt/StreamLab")!

    var body: some View {
        SettingsPage(title: "About") {
            Section {
                Text("Stream Lab is an open-source music player for developing and measuring audio streaming algorithms.")
                LabeledContent("Version", value: version)
                // A quiet row like the version above it: the introduction stays the page's only button.
                Link(destination: Self.sourceCode) {
                    LabeledContent {
                        Text("GitHub \(Image(systemName: "arrow.up.right"))")
                            .foregroundStyle(Theme.secondaryText)
                    } label: {
                        Text("Source code").foregroundStyle(Theme.primaryText) // a link would turn it orange
                    }
                }
                .accessibilityLabel("Source code on GitHub")
                .accessibilityHint("Opens the project's page in the browser")
            }
            // In its own box and in colour: in white, among the rows of text, it didn't read as a button.
            Section {
                Button { showsOnboarding = true } label: {
                    Label("Show introduction", systemImage: "play.circle.fill")
                        .foregroundStyle(Theme.accent)
                }
            }
            Section {
                ForEach(albums) { album in
                    if let page = album.page {
                        Link(destination: page) { credit(album) }
                            .accessibilityHint("Opens the album's page in the browser")
                    } else {
                        credit(album)
                    }
                }
            } header: {
                Text("Music")
            } footer: {
                Text("Thank you to the artists for sharing their music.\nTap an album to open its page.")
            }
        }
        .fullScreenCover(isPresented: $showsOnboarding) {
            OnboardingView { showsOnboarding = false }
        }
    }

    private func credit(_ album: Album) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(album.name)
                .foregroundStyle(Theme.primaryText) // a link would turn it orange
            Text("\(album.artist) · \(album.songs) \(album.songs == 1 ? "song" : "songs") · \(album.license)")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    /// The albums in the song list's order, each once.
    private var albums: [Album] {
        var found: [Album] = []
        for track in catalog.tracks {
            let name = track.album ?? track.title
            if let index = found.firstIndex(where: { $0.name == name && $0.artist == track.artist }) {
                found[index].songs += 1
            } else {
                // The credit reads "Artist, page address" (build_library.swift).
                let address = track.credit.components(separatedBy: ", ").last ?? ""
                let page = address.hasPrefix("https://") ? URL(string: address) : nil
                found.append(Album(name: name, artist: track.artist, license: track.license, page: page, songs: 1))
            }
        }
        return found
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
