[![Stream Lab: an open-source music player for developing audio streaming algorithms. Smart prefetching starts songs 5 times faster, 107 ms instead of 509 ms. The adaptive buffer uses 71% less data per skipped song, 1.3 MB instead of 4.5 MB.](docs/stream-lab.png)](docs/stream-lab.png)

# Stream Lab

**An open-source iPhone music player for building audio streaming algorithms and measuring them on real networks.**

A streaming app has to guess two things: which song you'll tap next, and how much of it to download before you skip it. Stream Lab makes both guesses in code you can read, switch off, replace and measure while the music plays.

**[Try it on TestFlight](https://testflight.apple.com/join/FV7NtGCT)** · [Results](#results) · [Write your own algorithm](#write-your-own-algorithm) · [Build it](#build-it)

## The two algorithms

**Smart prefetching: songs start almost instantly.** Every song on screen gets its own silent, paused player that downloads the first seconds. When you tap a song, its player is already loaded and simply starts. It stays off on mobile data unless you allow it, and always off in Low Data Mode.

**Adaptive buffer: skipping wastes less data.** A song starts with only 20 seconds loaded ahead, because [about a third of plays are skipped in the first 30 seconds](https://musicmachinery.com/2014/05/02/the-skip/). Once you've listened for 30 seconds you'll probably finish it, so the rest is downloaded. If the network stalls, the rest is downloaded right away.

## Results

| | Off | On | Change |
| --- | --- | --- | --- |
| **Prefetching:** tap to sound | 509 ms | 107 ms | 5× faster |
| **Adaptive buffer:** data per skipped song | 4.5 MB | 1.3 MB | 71% less |

Measured on an iPhone 17 on good Wi-Fi, with 10 songs per setup. For the second test, each song was skipped after 5 seconds. The details are in the [learning log](LEARNING_LOG.md).

What these numbers don't show:

- **Prefetching costs data.** Getting a screen of 12 songs ready took about 5 MB on fast Wi-Fi, which is why it's off on mobile data.
- **Slow networks aren't measured yet.** These results come from one iPhone on one good Wi-Fi network.

## Things to try

Now Playing shows the numbers live: tap-to-sound time, seconds buffered, data downloaded and streaming quality.

1. **Feel the difference.** Tap a song that's on screen and read "Tap to sound". Then turn prefetching off in Settings and tap another one.
2. **Watch the buffer decide.** Play a song for 30 seconds. The target changes from "20 s ahead" to "whole song".
3. **Break it.** On a slow network, tap the quality badge and force 256 kbps. The song takes long to start, or never does. Go back to Auto and it recovers.

To slow down an iPhone, turn on Developer Mode, then use Settings › Developer › Network Link Conditioner.

Four settings change how songs load, so you can test one thing at a time:

| Setting | What it does |
| --- | --- |
| Prefetching | On, or off to measure a normal start |
| Adaptive buffer | On, or off to let iOS decide how much to load |
| Audio quality | Auto, or always 64, 128 or 256 kbps |
| Cache covers | On, or off so that covers download alongside the music |

## Write your own algorithm

The buffer's rule is one function in [`BufferPolicy.swift`](MyCH3App/MyCH3App/Services/BufferPolicy.swift). It's plain Swift: it gets the seconds listened and the number of stalls, and answers how far ahead to load. To try a fixed 30-second buffer, replace it with:

```swift
static func target(secondsListened: Double, stalls: Int) -> Target {
    .ahead(seconds: 30)
}
```

Run the app, skip some songs and compare the data used.

To change which songs load before a tap, or how much of them, start in [`Prefetcher.swift`](MyCH3App/MyCH3App/Services/Prefetcher.swift).

```mermaid
flowchart LR
    Library -->|songs on screen| Prefetcher
    NetworkMonitor -->|is downloading OK?| Prefetcher
    Prefetcher -->|loaded player, on tap| PlayerEngine
    BufferPolicy -->|seconds to load ahead| PlayerEngine
    PlayerEngine -->|live numbers| NowPlaying[Now Playing]
```

## Build it

You need a Mac with Xcode (the project was made with 27.2) and, ideally, an iPhone with iOS 17 or later. There are no packages to install: the app uses only Apple frameworks.

1. Clone this repository and open `MyCH3App/MyCH3App.xcodeproj`.
2. Under Signing & Capabilities, choose your team and change the bundle identifier.
3. Run it. The simulator works, but only a real iPhone shows real network behaviour.

The songs stream from [academy-music-cdn](https://github.com/silvematt/academy-music-cdn), so there's no server to set up. To stream your own music, [`scripts/build_library.swift`](scripts/build_library.swift) encodes songs in three qualities (it needs ffmpeg) and writes the song list. Then put your address in that script and in [`TrackCatalog.swift`](MyCH3App/MyCH3App/Services/TrackCatalog.swift).

## The research behind it

The main rules start from published findings:

| Finding | Source |
| --- | --- |
| 24% of plays are skipped in the first 5 seconds | [Lamere, *The Skip*, 2014](https://musicmachinery.com/2014/05/02/the-skip/) |
| Only about half of songs are played to the end | [Montecchio et al., PLOS ONE, 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7526936/) |
| Buffering too eagerly wasted 35–48% of the data on mobile (YouTube) | [Finamore et al., ACM IMC, 2011](https://engineering.purdue.edu/~isl/imc11.pdf) |
| TikTok always preloads the start of the next five videos | [Li et al., *Dashlet*, USENIX NSDI, 2023](https://www.cs.princeton.edu/~ravian/publications/dashlet_nsdi23.pdf) |
| 0.1 s is about the limit for something to feel instant | [Nielsen, 1993](https://www.nngroup.com/articles/response-times-3-important-limits/) |

[`CLAUDE.md`](CLAUDE.md), the project brief, has the full list, with what I concluded from each source, how strong the evidence is, and which numbers are my own choice.

## Credits

Made by Mattia Silvestro at the Apple Developer Academy. Inspired by Spotify and Apple Music, and not affiliated with either.

The music is by [HoliznaCC0](https://freemusicarchive.org/music/holiznacc0), released under CC0 1.0. The code is under the [MIT licence](LICENSE).
