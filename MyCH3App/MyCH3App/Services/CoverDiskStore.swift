import Foundation

/// The covers saved on the phone, kept under a size limit. An actor, so reads, writes and
/// clean-ups run one at a time: a clean-up can never delete a file that's still being written.
actor CoverDiskStore {
    /// 50 MB holds about 700 of our covers (68 KB on average). Without a limit the folder would keep
    /// every cover ever scrolled past: about 680 MB for 10,000 albums. 50 MB is our choice, not a
    /// measured number (decided Dec 17).
    private let limit: Int
    // Caches, not Application Support: iOS may empty it when storage runs low, and covers can
    // always be downloaded again.
    private let folder = URL.cachesDirectory.appending(path: "Artwork")

    init(limit: Int = 50_000_000) {
        self.limit = limit
    }

    func read(_ name: String) -> Data? {
        let file = folder.appending(path: name)
        guard let data = try? Data(contentsOf: file) else { return nil }
        // Mark it as just used, so the limit deletes the covers not seen for longest first.
        try? FileManager.default.setAttributes([.modificationDate: Date.now], ofItemAtPath: file.path)
        return data
    }

    func write(_ data: Data, as name: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: folder.appending(path: name), options: .atomic)
        trimToLimit()
    }

    /// Deletes covers the current song list no longer uses (a removed album, a replaced picture).
    func removeAll(except keep: Set<String>) {
        for file in savedFiles() where !keep.contains(file.url.lastPathComponent) {
            try? FileManager.default.removeItem(at: file.url)
        }
    }

    /// Bytes of saved covers, for Settings › Storage.
    func totalSize() -> Int {
        savedFiles().reduce(0) { $0 + $1.size }
    }

    /// Over the limit, deletes the least recently used covers until it fits again. The cover
    /// just written is the newest, so it's always the last to go.
    private func trimToLimit() {
        let files = savedFiles()
        var total = files.reduce(0) { $0 + $1.size }
        guard total > limit else { return }
        for file in files.sorted(by: { $0.lastUsed < $1.lastUsed }) {
            guard total > limit else { break }
            try? FileManager.default.removeItem(at: file.url)
            total -= file.size
        }
    }

    private func savedFiles() -> [(url: URL, size: Int, lastUsed: Date)] {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? []
        return urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }
    }
}
