import CryptoKit
import ImageIO
import Observation
import UIKit

/// Covers for every screen, from the cheapest place that has them: memory, then the phone's disk
/// (CoverDiskStore, at most 50 MB), then the network. Cover addresses carry a fingerprint of the picture (?v=…, written by
/// build_library.swift), so one address always means the same picture: a copy is never out of
/// date, and nothing here ever asks GitHub whether a cover changed.
///
/// Settings › Storage can switch caching off (Dec 26), to test songs and algorithms while covers
/// compete with the audio for the network. Memory goes too, not only the disk: otherwise only the
/// first look at each cover would be a real test.
@MainActor
@Observable
final class ArtworkCache {
    // Counted for the Library's footer: the first launch should download every cover once,
    // and later launches should read them all from the phone.
    private(set) var downloads = 0
    private(set) var bytesDownloaded = 0
    private(set) var readsFromDisk = 0

    /// Covers decoded at the size they're shown. A 600 px cover takes 1.4 MB decoded, a 144 px
    /// row thumbnail 81 KB (measured Dec 17); NSCache also drops entries when memory runs low.
    @ObservationIgnored private let memory = NSCache<NSString, UIImage>()
    // One job per file and per decoded size, so 18 rows asking for the same album cover at the
    // same moment wait for one download and one decode.
    @ObservationIgnored private var fileJobs: [URL: Task<Data?, Never>] = [:]
    @ObservationIgnored private var decodeJobs: [String: Task<UIImage?, Never>] = [:]
    @ObservationIgnored private let disk = CoverDiskStore()
    @ObservationIgnored private let settings: AppSettings

    init(settings: AppSettings? = nil) {
        self.settings = settings ?? AppSettings() // previews pass none
        memory.totalCostLimit = 50_000_000 // bytes of decoded pictures
    }

    /// A cover already decoded at this size, without waiting: a row that scrolls back into view
    /// shows it in its first frame instead of blinking a placeholder.
    func cachedImage(for url: URL, pixelSize: Int) -> UIImage? {
        memory.object(forKey: Self.key(url, pixelSize))
    }

    func image(for url: URL, pixelSize: Int) async -> UIImage? {
        let key = Self.key(url, pixelSize)
        if let image = memory.object(forKey: key) { return image }
        if let job = decodeJobs[key as String] { return await job.value }
        let job = Task<UIImage?, Never> {
            guard let data = await file(for: url) else { return nil }
            // Decoding takes milliseconds per cover: off the main thread, so scrolling never waits.
            return await Task.detached(priority: .userInitiated) {
                Self.decode(data, maxPixelSize: pixelSize)
            }.value
        }
        decodeJobs[key as String] = job
        let image = await job.value
        decodeJobs[key as String] = nil
        // Asked now, not before the download: the switch may have been flipped meanwhile.
        if let image, settings.cachesCovers {
            memory.setObject(image, forKey: key, cost: Int(image.size.width * image.scale * image.size.height * image.scale) * 4)
        }
        return image
    }

    /// Starts on covers that are about to scroll into view; one already in memory costs nothing.
    func prefetch(_ urls: some Sequence<URL>, pixelSize: Int) {
        // With nowhere to keep them, they'd be downloaded now, thrown away, and downloaded again
        // when their rows appear.
        guard settings.cachesCovers else { return }
        for url in Set(urls) where cachedImage(for: url, pixelSize: pixelSize) == nil {
            Task { _ = await image(for: url, pixelSize: pixelSize) }
        }
    }

    /// Deletes saved covers the current song list no longer uses (a removed album, a replaced
    /// picture), as build_library.swift does on GitHub. The 50 MB limit is CoverDiskStore's job.
    /// With caching off it keeps none, in case the app was closed before clearSaved had finished.
    func removeUnused(keeping urls: Set<URL>) {
        let keep = settings.cachesCovers ? Set(urls.map(Self.fileName)) : []
        Task { await disk.removeAll(except: keep) }
    }

    /// Bytes of covers saved on the phone, for Settings › Storage.
    func savedSize() async -> Int {
        await disk.totalSize()
    }

    /// Settings › Clear cached covers, and switching "Cache covers" off. The decoded copies go too, so
    /// every cover really is downloaded again the next time it's shown.
    func clearSaved() async {
        memory.removeAllObjects()
        await disk.removeAll(except: [])
    }

    // MARK: Files

    private func file(for url: URL) async -> Data? {
        if let job = fileJobs[url] { return await job.value }
        let job = Task<Data?, Never> { await loadFile(url) }
        fileJobs[url] = job
        let data = await job.value
        // Not kept: the decoded picture is what's reused, and the file stays on disk.
        fileJobs[url] = nil
        return data
    }

    private func loadFile(_ url: URL) async -> Data? {
        let name = Self.fileName(url)
        if settings.cachesCovers, let data = await disk.read(name) {
            readsFromDisk += 1
            return data
        }
        var request = URLRequest(url: url)
        // The copy on disk is the cache, so skip iOS's own HTTP cache: "downloaded" then always
        // means the network, and the footer's numbers stay honest.
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        downloads += 1
        bytesDownloaded += data.count
        // Saved in the background: the picture can be shown before the file is written.
        Task {
            // A download that ends after the switch went off mustn't leave a file behind.
            guard settings.cachesCovers else { return }
            await disk.write(data, as: name)
        }
        return data
    }

    // MARK: Helpers (no shared state, so they can run on any thread)

    private nonisolated static func key(_ url: URL, _ pixelSize: Int) -> NSString {
        "\(pixelSize)|\(url.absoluteString)" as NSString
    }

    /// The whole address, fingerprint included, hashed: a new picture gets a new file.
    private nonisolated static func fileName(_ url: URL) -> String {
        SHA256.hash(data: Data(url.absoluteString.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined() + ".jpg"
    }

    /// Decodes straight to the size shown, never larger than the picture itself (ImageIO doesn't
    /// upscale: asking 1,200 px of a 600 px cover gives 600 px, checked Dec 17). Apple: decoding
    /// "the full size image creates unnecessary memory overhead" when the view is smaller (E10).
    private nonisolated static func decode(_ data: Data, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  // Decode now, on this background thread, not later on the main thread while drawing.
                  kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary)
        else { return nil }
        return UIImage(cgImage: image)
    }
}
