// Usage: swift scripts/build_library.swift [--reencode]
//
// Turns the audio files in audio-source/ into the published library in ../academy-music-cdn/:
//   hls/<id>/...       three quality levels per song, made by make_hls.sh, plus only-low.m3u8,
//                      only-mid.m3u8 and only-high.m3u8 for the app's Audio quality setting
//   artwork/*.jpg      600 x 600 covers: one per album, taken from the songs' own files, or a
//                      generated one (named after the song) for a song that has none
//   tracks.json        the catalog the app downloads. Cover addresses end in ?v=<fingerprint>,
//                      taken from the picture's bytes: a changed cover gets a new address, so the
//                      app can keep covers forever without asking GitHub whether they changed
//
// Song details live in tracks.csv (in CH3, versioned, unlike audio-source/). The script creates it
// and then only adds to it: a new file gets a row guessed from its tags or its name, and rows I've
// edited are never overwritten. A song is published only once its row has a title, an artist and
// a license, so nothing goes out without one. Start a row with # to leave a song out.
// Re-running is cheap: songs already encoded are skipped, so adding tracks means dropping files
// into audio-source/ and running it again. --reencode encodes everything again.
// The script never pushes: check the result, then commit and push academy-music-cdn.

import CoreGraphics
import CoreText
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Settings

let scriptsDir = URL(fileURLWithPath: #filePath).standardizedFileURL.deletingLastPathComponent()
let root = scriptsDir.deletingLastPathComponent()
let sourceDir = root.appending(path: "audio-source")
let sheetURL = root.appending(path: "tracks.csv")
let cdnDir = root.deletingLastPathComponent().appending(path: "academy-music-cdn")
let baseURL = "https://silvematt.github.io/academy-music-cdn"
let audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aif", "aiff", "flac", "aac", "ogg"]
let pagesLimit: Int64 = 1_000_000_000  // GitHub Pages: a published site can be at most 1 GB

struct ScriptError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

// MARK: - The song sheet (tracks.csv)

struct Row {
    var excluded = false
    var file: String       // path inside audio-source/
    var id: String         // folder and file names in the CDN; never change it once published
    var title: String
    var artist: String
    var album: String
    var license: String
    var sourceURL: String  // where the song came from, for the credits

    var isReady: Bool { !title.isEmpty && !artist.isEmpty && !license.isEmpty }
    var credit: String { sourceURL.isEmpty ? artist : "\(artist), \(sourceURL)" }
}

let header = ["file", "id", "title", "artist", "album", "license", "source_url"]

/// A small CSV reader: quoted fields may hold commas, quotes and line breaks.
/// Numbers in some regions (Italy among them) exports with semicolons, so the separator
/// is read from the header line.
func parseCSV(_ text: String) -> [[String]] {
    let text = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    let firstLine = text.prefix { $0 != "\n" && $0 != "\r\n" }
    let separator: Character = firstLine.contains(";") && !firstLine.contains(",") ? ";" : ","
    var rows: [[String]] = [], row: [String] = [], field = "", inQuotes = false
    let chars = Array(text)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if inQuotes {
            if c == "\"" {
                if i + 1 < chars.count, chars[i + 1] == "\"" { field.append("\""); i += 1 } else { inQuotes = false }
            } else {
                field.append(c)
            }
        } else if c == "\"" {
            inQuotes = true
        } else if c == separator {
            row.append(field); field = ""
        } else if c == "\n" || c == "\r\n" || c == "\r" {
            row.append(field); field = ""
            rows.append(row); row = []
        } else {
            field.append(c)
        }
        i += 1
    }
    if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row) }
    return rows.filter { $0 != [""] }
}

func csvLine(_ fields: [String]) -> String {
    fields.map { field in
        field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == ";" })
            ? "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            : field
    }.joined(separator: ",")
}

func readSheet() throws -> [Row] {
    guard FileManager.default.fileExists(atPath: sheetURL.path) else { return [] }
    let lines = parseCSV(try String(contentsOf: sheetURL, encoding: .utf8))
    guard let first = lines.first, first.map({ $0.lowercased() }) == header else {
        throw ScriptError("tracks.csv must start with the header: \(header.joined(separator: ","))")
    }
    return lines.dropFirst().map { fields in
        var f = fields + Array(repeating: "", count: max(0, header.count - fields.count))
        let excluded = f[0].hasPrefix("#")
        if excluded { f[0] = String(f[0].dropFirst()) }
        let t = f.map { $0.trimmingCharacters(in: .whitespaces) }
        return Row(excluded: excluded, file: t[0], id: t[1], title: t[2], artist: t[3],
                   album: t[4], license: t[5], sourceURL: t[6])
    }
}

func writeSheet(_ rows: [Row]) throws {
    let lines = [csvLine(header)] + rows.map {
        csvLine([($0.excluded ? "#" : "") + $0.file, $0.id, $0.title, $0.artist, $0.album, $0.license, $0.sourceURL])
    }
    try (lines.joined(separator: "\n") + "\n").write(to: sheetURL, atomically: true, encoding: .utf8)
}

// MARK: - Tools

@discardableResult
func run(_ tool: String, _ arguments: [String]) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [tool] + arguments
    let output = Pipe(), errors = Pipe()
    process.standardOutput = output
    process.standardError = errors
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    let errorData = errors.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw ScriptError("\(tool) failed: \(String(decoding: errorData, as: UTF8.self))")
    }
    return String(decoding: data, as: UTF8.self)
}

/// Tags (lowercased keys) and duration in seconds, from ffprobe.
func probe(_ file: URL) throws -> (tags: [String: String], duration: Double) {
    let json = try run("ffprobe", ["-v", "error", "-show_entries", "format=duration:format_tags",
                                   "-of", "json", file.path])
    let format = (try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])?["format"] as? [String: Any]
    let rawTags = format?["tags"] as? [String: String] ?? [:]
    let tags = Dictionary(rawTags.map { ($0.key.lowercased(), $0.value.trimmingCharacters(in: .whitespaces)) },
                          uniquingKeysWith: { first, _ in first })
    let duration = Double(format?["duration"] as? String ?? "") ?? 0
    return (tags.filter { !$0.value.isEmpty }, duration)
}

// MARK: - Names

/// "Artist - Title.mp3" gives both; otherwise the name becomes the title.
/// Pixabay-style names end in "-<number>", which is dropped.
func guessFromName(_ file: String) -> (title: String, artist: String) {
    var name = (file as NSString).lastPathComponent
    name = (name as NSString).deletingPathExtension
    name = name.replacingOccurrences(of: #"[-_ ]\d{3,}$"#, with: "", options: .regularExpression)
    let parts = name.components(separatedBy: " - ")
    if parts.count >= 2 {
        return (parts.dropFirst().joined(separator: " - "), parts[0])
    }
    let words = name.replacingOccurrences(of: "[-_]+", with: " ", options: .regularExpression)
    return (words.capitalized, "")
}

/// A web-safe id: lowercase ASCII letters, digits and dashes.
func slug(_ text: String) -> String {
    let latin = text.applyingTransform(.toLatin, reverse: false) ?? text
    let plain = latin.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    var out = ""
    for scalar in plain.lowercased().unicodeScalars {
        if scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) {
            out.unicodeScalars.append(scalar)
        } else if !out.isEmpty, !out.hasSuffix("-") {
            out += "-"
        }
    }
    let trimmed = String(out.prefix(60)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    return trimmed.isEmpty ? "track" : trimmed
}

// MARK: - Covers

/// FNV-1a: a hash that's the same on every run (Swift's own hashValue isn't),
/// so a song always gets the same colours.
func stableHash(_ text: String) -> UInt64 {
    text.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
}

func color(hue: Double, saturation s: Double, brightness v: Double) -> CGColor {
    let h = (hue.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) * 6
    let c = v * s, x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = v - c
    let (r, g, b): (Double, Double, Double) = switch Int(h) {
    case 0: (c, x, 0)
    case 1: (x, c, 0)
    case 2: (0, c, x)
    case 3: (0, x, c)
    case 4: (x, 0, c)
    default: (c, 0, x)
    }
    return CGColor(srgbRed: r + m, green: g + m, blue: b + m, alpha: 1)
}

func drawText(_ text: String, size: CGFloat, bold: Bool, alpha: CGFloat, in rect: CGRect, context: CGContext) {
    // The system font is SF Pro, the same as the app's.
    guard let font = CTFontCreateUIFontForLanguage(bold ? .emphasizedSystem : .system, size, nil) else { return }
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: alpha),
    ]
    let framesetter = CTFramesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    // Core Text fills the rectangle from its top edge down; lines that don't fit are left out.
    let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), nil)
    CTFrameDraw(frame, context)
}

/// A colour gradient with the title at the top and the artist at the bottom,
/// for songs whose files carry no cover of their own.
func makeCover(title: String, artist: String, seed: String, to url: URL) throws {
    let side = 600
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { throw ScriptError("could not create a drawing context") }

    // No greens (90°-170°) anywhere in the gradient: the brief keeps Spotify's brand green out
    // of the app. The second colour sits 36° further on, so the first stays below 54° or above 170°.
    let degrees = Double(stableHash(seed) % 244)
    let hue = (degrees < 54 ? degrees : degrees + 117) / 360
    let colors = [color(hue: hue, saturation: 0.5, brightness: 0.65),
                  color(hue: hue + 0.1, saturation: 0.75, brightness: 0.28)] as CFArray
    guard let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) else {
        throw ScriptError("could not create a gradient")
    }
    // Core Graphics puts (0, 0) at the bottom left: this runs from the top left to the bottom right.
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: side), end: CGPoint(x: side, y: 0), options: [])
    drawText(title, size: 58, bold: true, alpha: 1, in: CGRect(x: 44, y: 140, width: 512, height: 416), context: context)
    drawText(artist, size: 30, bold: false, alpha: 0.8, in: CGRect(x: 44, y: 36, width: 512, height: 76), context: context)

    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
    else { throw ScriptError("could not create \(url.lastPathComponent)") }
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw ScriptError("could not write \(url.lastPathComponent)") }
}

/// The cover embedded in an audio file, as a 600 x 600 JPEG. False when the file has none.
func extractCover(from file: URL, to url: URL) throws -> Bool {
    let pictures = try run("ffprobe", ["-v", "error", "-select_streams", "v", "-show_entries", "stream=index",
                                       "-of", "csv=p=0", file.path])
    guard !pictures.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
    _ = try run("ffmpeg", ["-v", "error", "-y", "-i", file.path, "-an", "-frames:v", "1",
                           "-vf", "scale=600:600:force_original_aspect_ratio=increase,crop=600:600",
                           "-q:v", "3", url.path])
    return true
}

// MARK: - One playlist per quality

/// Writes only-low.m3u8, only-mid.m3u8 and only-high.m3u8 next to master.m3u8: the same playlist
/// with a single quality in it, so AVPlayer has nothing to switch to (Settings › Audio quality).
/// They point to the same audio files, so they add no audio. Each keeps its quality's
/// EXT-X-STREAM-INF line, because the app's quality badge reads the bitrate from there.
func writeSingleQualityPlaylists(in folder: URL) throws {
    let lines = try String(contentsOf: folder.appending(path: "master.m3u8"), encoding: .utf8)
        .components(separatedBy: .newlines)
    let version = lines.first { $0.hasPrefix("#EXT-X-VERSION") }
    for quality in ["low", "mid", "high"] {
        guard let index = lines.firstIndex(of: "\(quality)/index.m3u8"), index > 0,
              lines[index - 1].hasPrefix("#EXT-X-STREAM-INF:") else {
            throw ScriptError("no \(quality) quality in \(folder.path)/master.m3u8")
        }
        let playlist = ["#EXTM3U", version, lines[index - 1], lines[index]].compactMap { $0 }
        try Data((playlist.joined(separator: "\n") + "\n").utf8)
            .write(to: folder.appending(path: "only-\(quality).m3u8"))
    }
}

// MARK: - The catalog (same fields as the app's Track)

struct CatalogTrack: Encodable {
    let id, title, artist: String
    /// For the back of the 3D sleeve (Dec 18); left out of tracks.json when the sheet has no album.
    let album: String?
    let durationSeconds: Double
    let artworkURL, streamURL, license, credit: String
}

func folderSize(_ url: URL) -> Int64 {
    let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
    guard let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys) else { return 0 }
    var total: Int64 = 0
    for case let file as URL in files where !file.path.contains("/.git/") {
        let values = try? file.resourceValues(forKeys: Set(keys))
        if values?.isRegularFile == true { total += Int64(values?.fileSize ?? 0) }
    }
    return total
}

// MARK: - Main

func main() throws {
    let reencode = CommandLine.arguments.contains("--reencode")
    let fm = FileManager.default
    guard fm.fileExists(atPath: cdnDir.appending(path: ".git").path) else {
        throw ScriptError("academy-music-cdn not found at \(cdnDir.path)")
    }

    // 1. Every audio file in audio-source/, as paths inside it.
    let enumerator = fm.enumerator(at: sourceDir, includingPropertiesForKeys: nil)
    let files = (enumerator?.allObjects as? [URL] ?? [])
        .filter { audioExtensions.contains($0.pathExtension.lowercased()) }
        .map { String($0.standardizedFileURL.path.dropFirst(sourceDir.standardizedFileURL.path.count + 1)) }
        .sorted()

    // 2. New files get a guessed row; existing rows stay exactly as they are.
    var rows = try readSheet()
    let known = Set(rows.map(\.file))
    var usedIDs = Set(rows.map(\.id))
    var added = 0
    for file in files where !known.contains(file) {
        let tags = try probe(sourceDir.appending(path: file)).tags
        let guess = guessFromName(file)
        let title = tags["title"] ?? guess.title
        let artist = tags["artist"] ?? tags["album_artist"] ?? guess.artist
        let folder = (file as NSString).deletingLastPathComponent
        var id = slug(artist.isEmpty ? title : "\(artist) \(title)")
        if usedIDs.contains(id) {
            var n = 2
            while usedIDs.contains("\(id)-\(n)") { n += 1 }
            id = "\(id)-\(n)"
        }
        usedIDs.insert(id)
        rows.append(Row(file: file, id: id, title: title, artist: artist,
                        album: tags["album"] ?? folder, license: "", sourceURL: ""))
        added += 1
    }
    let duplicates = Dictionary(grouping: rows.filter { !$0.excluded }, by: \.id).filter { $0.value.count > 1 }.keys
    guard duplicates.isEmpty else { throw ScriptError("two rows share an id: \(duplicates.sorted())") }
    try writeSheet(rows)

    // 3. Encode, cover and catalog every ready row.
    let artworkDir = cdnDir.appending(path: "artwork")
    try fm.createDirectory(at: artworkDir, withIntermediateDirectories: true)
    var catalog: [CatalogTrack] = [], waiting: [Row] = [], missing: [Row] = []
    var encoded = 0
    // One cover file per album: its songs share it, so the app downloads it once, not once per song.
    var albumCovers: [String: String] = [:]   // album key -> cover file name
    var fingerprints: [String: String] = [:]  // cover file name -> fingerprint, hashed once per file
    for row in rows where !row.excluded {
        let source = sourceDir.appending(path: row.file)
        guard fm.fileExists(atPath: source.path) else { missing.append(row); continue }
        guard row.isReady else { waiting.append(row); continue }

        let out = cdnDir.appending(path: "hls/\(row.id)")
        if reencode || !fm.fileExists(atPath: out.appending(path: "master.m3u8").path) {
            print("Encoding \(row.title)…")
            try run("bash", [scriptsDir.appending(path: "make_hls.sh").path, source.path, out.path])
            encoded += 1
        }
        // Every run, not only after encoding: songs encoded before Dec 26 don't have them yet.
        try writeSingleQualityPlaylists(in: out)
        // Covers are cheap, so they're made fresh every run: an edited title shows up at once.
        let albumKey = row.album.isEmpty ? nil : slug("\(row.artist) \(row.album)")
        let cover: String
        if let albumKey, let shared = albumCovers[albumKey] {
            cover = shared
        } else if let albumKey, try extractCover(from: source, to: artworkDir.appending(path: "\(albumKey).jpg")) {
            cover = "\(albumKey).jpg"
            albumCovers[albumKey] = cover
        } else {
            cover = "\(row.id).jpg"
            try makeCover(title: row.title, artist: row.artist, seed: row.id, to: artworkDir.appending(path: cover))
        }
        // The first 8 hex digits of the picture's SHA-256. Covers come out byte-identical on every
        // run, so the fingerprint only changes when the picture does. GitHub Pages ignores the
        // ?v= part and serves the file as usual.
        if fingerprints[cover] == nil {
            let bytes = try Data(contentsOf: artworkDir.appending(path: cover))
            fingerprints[cover] = SHA256.hash(data: bytes).prefix(4).map { String(format: "%02x", $0) }.joined()
        }
        let duration = try probe(source).duration
        catalog.append(CatalogTrack(
            id: row.id, title: row.title, artist: row.artist,
            album: row.album.isEmpty ? nil : row.album,
            durationSeconds: (duration * 10).rounded() / 10,
            artworkURL: "\(baseURL)/artwork/\(cover)?v=\(fingerprints[cover]!)",
            streamURL: "\(baseURL)/hls/\(row.id)/master.m3u8",
            license: row.license, credit: row.credit))
    }

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(catalog).write(to: cdnDir.appending(path: "tracks.json"))

    // Every cover in use was just written, so any other file in artwork/ is left over (a renamed
    // song, a song that now uses its album's cover): remove it, so it never gets published.
    // File names, not addresses: an address ends in ?v=…, which no file on disk has.
    let usedCovers = Set(fingerprints.keys)
    var removedCovers = 0
    for name in (try? fm.contentsOfDirectory(atPath: artworkDir.path)) ?? [] where !usedCovers.contains(name) && name.hasSuffix(".jpg") {
        try fm.removeItem(at: artworkDir.appending(path: name))
        removedCovers += 1
    }

    // 4. Report.
    let published = Set(catalog.map(\.id))
    let folders = (try? fm.contentsOfDirectory(atPath: cdnDir.appending(path: "hls").path)) ?? []
    let orphans = folders.filter { !$0.hasPrefix(".") && !published.contains($0) }.sorted()
    let size = folderSize(cdnDir)

    print("""

    Files in audio-source/: \(files.count) (\(added) new rows in tracks.csv)
    Published in tracks.json: \(catalog.count) (\(encoded) encoded this run)
    Covers: \(usedCovers.count) files, \(albumCovers.count) of them taken from the albums' own artwork\(removedCovers > 0 ? " (\(removedCovers) left-over removed)" : "")
    Site size: \(ByteCountFormatter.string(fromByteCount: size, countStyle: .decimal)) of the 1 GB GitHub Pages limit
    """)
    if !waiting.isEmpty {
        print("\nWaiting for a title, an artist or a license in tracks.csv (\(waiting.count)):")
        waiting.forEach { print("  \($0.file)") }
    }
    if !missing.isEmpty {
        print("\nIn tracks.csv but not in audio-source/ (\(missing.count)):")
        missing.forEach { print("  \($0.file)") }
    }
    if !orphans.isEmpty {
        print("\nIn the CDN but not published (delete them if they're no longer wanted):")
        orphans.forEach { print("  hls/\($0)") }
    }
    if size > pagesLimit { throw ScriptError("the site is over GitHub Pages' 1 GB limit") }
    if size > pagesLimit * 9 / 10 { print("\nWarning: the site is over 90% of the 1 GB limit.") }
}

do {
    try main()
} catch {
    print("Error: \(error)")
    exit(1)
}
