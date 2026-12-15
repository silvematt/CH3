# Learning log

## 2026-12-15 · Setup

- The app's minimum iOS (deployment target) must be at or below the iPhone's iOS, or Xcode can't install it: the template said 27.2, my phone runs 27.0.1. Set to iOS 17, which also lets testers with older iPhones install from TestFlight.
- First TestFlight build (1.0, build 1) uploaded and in Beta App Review on Dec 15. Every later upload needs a higher build number.

## 2026-12-15 · First HLS encode

- HLS = a master playlist listing quality levels, a playlist per level listing ~6 s segments, and the segments themselves. AVPlayer picks the level per segment based on measured network speed, so adaptive bitrate needs no server code.
- Measured on "September" (2:29), ffmpeg 9.1, 6 s segments: encode took 2.7 s. Sizes: low 1.2 MB, mid 2.3 MB, high 4.5 MB, 7.8 MB in total (about 3.1 MB per minute of music). 25 segments per level.
- First segment: 52 KB at 64 kbps vs 203 KB at 256 kbps. That's the minimum to download before the first sound, which is why the low level is listed first in `master.m3u8`.
- ffmpeg 9.1 writes each level's real peak as `BANDWIDTH` (72,805 / 140,797 / 277,843), not a fixed number, so the quality caps must be checked per track.

## 2026-12-15 · Hosting on GitHub Pages

- Public repo `academy-music-cdn` with Pages on: the first deploy was live about 40 s after enabling it. An empty `.nojekyll` file skips Jekyll processing, so deploys stay fast with thousands of segments.
- Pages sends the right content types by itself: `application/vnd.apple.mpegurl` for `.m3u8`, `video/mp2t` for `.ts`. It also sends `cache-control: max-age=600`, so a re-uploaded file can take up to 10 minutes to show up on a phone that already loaded it.

## 2026-12-15 · First sound on the iPhone

- The stream plays on my iPhone both in Safari (which plays HLS by itself) and in the app through `AVQueuePlayer`; pause and resume continue from the same spot.
- The `.playback` audio session category keeps music playing with the Ring/Silent switch on silent. Without it, iOS treats the app's sound like a game's and mutes it.

## 2026-12-15 · Watching the player (KVO)

- AVPlayer doesn't push updates to SwiftUI: I observe `timeControlStatus`, `reasonForWaitingToPlay`, the item's `status`, `duration` and `loadedTimeRanges` with KVO, and the position with a periodic time observer every 0.25 s. Swift 6 rejects reading a `[weak self]` variable from a Task on another thread, so each closure takes `guard let self` first.
- On Wi-Fi, "Buffered ahead" climbs to the end of the 2:29 song within seconds: with `preferredForwardBufferDuration = 0` the system decides, and on a fast network it downloads everything. Even if I skip after 10 s, the whole song has been downloaded. That's what the forward buffer experiment measures.
- Airplane mode during loading stops playback, and when the network comes back it does not resume by itself; pause then play fixes it. AVPlayer doesn't always retry failed downloads when the connection returns, so a good player has to notice and restart loading itself.
