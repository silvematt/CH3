import Foundation
// Expected audio downloaded but never played, per play, for three buffer strategies.
// Skip-time distribution: Lamere 2014 (Spotify): 24.14% by 5 s, 28.97% by 10 s,
// 35.05% by 30 s, 48.6% before the end. Assumptions: 210 s song, skips after 30 s
// spread evenly, the buffer fills instantly (fast network).
let song = 210.0
let bins: [(p: Double, ts: [Double])] = [
    (0.2414, [2.5]), (0.0483, [7.5]), (0.0608, [20]),
    (0.1355, Array(stride(from: 30.5, to: song, by: 1.0))),   // uniform 30–210 s
]
let finish = 1 - 0.486
func expected(_ waste: (Double) -> Double) -> Double {
    bins.reduce(0) { sum, bin in sum + bin.p * bin.ts.map(waste).reduce(0, +) / Double(bin.ts.count) }
}
let played = expected { $0 } + finish * song
let policies: [(String, (Double) -> Double)] = [
    ("Whole song (what 0 did on Wi-Fi)", { song - $0 }),
    ("Fixed 30 s ahead", { min(30, song - $0) }),
    ("Adaptive: 20 s, whole song after 30 s", { $0 < 30 ? min(20, song - $0) : song - $0 }),
]
print("Average audio played per play: \(Int(played.rounded())) s; finish rate after surviving 30 s: \(Int(((1 - 0.486) / (1 - 0.3505) * 100).rounded()))%")
for (name, waste) in policies {
    let w = expected(waste)
    let mb = w * 16 / 1000   // 128 kbps = 16 KB per second
    print("\(name): \(Int(w.rounded())) s wasted per play, \(Int((w / (played + w) * 100).rounded()))% of downloaded data, \(String(format: "%.2f", mb)) MB at 128 kbps")
}
