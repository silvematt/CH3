# Learning log

## 2026-12-15 · Setup

- The app's minimum iOS (deployment target) must be at or below the iPhone's iOS, or Xcode can't install it: the template said 27.2, my phone runs 27.0.1. Set to iOS 17, which also lets testers with older iPhones install from TestFlight.
- First TestFlight build (1.0, build 1) uploaded and in Beta App Review on day one. Every later upload needs a higher build number.

## 2026-12-15 · First HLS encode

- HLS = a master playlist listing quality levels, a playlist per level listing ~6 s segments, and the segments themselves. AVPlayer picks the level per segment based on measured network speed, so adaptive bitrate needs no server code.
- Measured on "September" (2:29), ffmpeg 9.1, 6 s segments: encode took 2.7 s. Sizes: low 1.2 MB, mid 2.3 MB, high 4.5 MB, 7.8 MB in total (about 3.1 MB per minute of music). 25 segments per level.
- First segment: 52 KB at 64 kbps vs 203 KB at 256 kbps. That's the minimum to download before the first sound, which is why the low level is listed first in `master.m3u8`.
- ffmpeg 9.1 writes each level's real peak as `BANDWIDTH` (72,805 / 140,797 / 277,843), not a fixed number, so the quality caps must be checked per track.
