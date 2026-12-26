# Project brief: music streaming player

Dec 15, 2026 · @Mattia Silvestro

## How to use this brief

Give this brief to Claude Code at the start of every session: export it as Markdown and save it as `CLAUDE.md` in the project root, so each session reads it automatically. In this brief, "I" is the student developer and "you" is Claude Code.

First prompt for a new session:

```text
Read CLAUDE.md. Don't write code yet. Summarise the plan in 10 lines, list anything unclear, and propose the next steps from the plan. Wait for my OK before creating or changing files.
```

## Context and goal

I'm building an iPhone music streaming player for Challenge 3 at the Apple Developer Academy, which runs from Dec 9 to Dec 22. It's an individual challenge: build at least one screen or feature inspired by existing App Store apps, and learn a specific skill by building it.

**Learning goal:** learn how to stream audio efficiently and optimize playback for real network conditions.

**Challenge Response, submitted Dec 14:** I will create a music streaming player taking inspiration from Spotify and Apple Music to learn how to stream audio efficiently and optimize playback for real network conditions.

Hard requirements from the challenge:

- At least one working feature or screen.
- The app runs on a physical iPhone, not only the simulator.
- It's released on **External** TestFlight, not only internal.
- Inspiration comes only from App Store apps, here Spotify and Apple Music.

| Date | What happens |
| --- | --- |
| Dec 15, 2026 to Dec 21, 2026 | Act phase: build, test, release |
| Dec 21, 2026 | Final deliverable due: Bento slide and TestFlight link |
| Dec 22, 2026 | Presentation and Challenge Evaluation |

## How to work with me

This project is for learning, so explain things as you build. I need to understand and be able to present every part.

- Work in small steps: one feature at a time, and each step builds and runs on my iPhone before you start the next.
- Before code for a new concept (HLS, key-value observation, the audio session, Now Playing), explain it in 3 to 5 sentences and say which Apple API does what.
- In comments, explain why the code does something, not what it does. Keep files small.
- Use Apple frameworks only, no third-party packages: SwiftUI, Observation, AVFoundation, MediaPlayer, Network, Swift Charts, and RealityKit for the hidden 3D sleeve (Dec 18).
- Ask me before you refactor working code or change the architecture.
- After each step, tell me what to test on the device and what I should see.
- When I ask "why", answer before you continue.
- Back design decisions with evidence: before proposing a rule or a number, find real sources, check what they say, and add them to the "Evidence" section as source, what it says, what I concluded, and how strong it is. Never present a guess as a fact.
- Keep `LEARNING_LOG.md` up to date: after each step, add 2 or 3 lines on what I learned and any measurements.
- Spotify and Apple Music are inspiration only. Don't use Spotify's name, logo, brand green or any of its assets in the app.

## What we're building

The app has three main screens, matching the Challenge Response collage, plus Settings and an onboarding. The collage shows a Tiziano Ferro song only as a visual example. The real app streams royalty-free tracks that I host myself.

| Screen | What it shows | Inspired by |
| --- | --- | --- |
| Library + mini-player | Track list with artwork, title, artist. A mini-player stays above the tab bar on every screen: artwork, title, play/pause, and a thin line under it showing played and buffered audio. Tapping it opens Now Playing; tapping a new song only plays it, without leaving the list, and tapping the loaded song again opens Now Playing (decided Dec 16). The loaded song's row has no play/pause button and shows an orange `waveform` symbol whose bars light up in turn while it plays, instead of a speaker, which could be read as a mute button (decided Dec 17). | Spotify library and player bar, Apple Music mini-player |
| Now Playing | Large artwork, title, artist, a quality badge with the live bitrate, which is also a menu to change the quality (Dec 26: the song carries on from where it was, at the new quality) and has a small lock when the song's quality is forced, a scrubber with three layers (played, buffered, not loaded), playback controls, a status line such as "Buffered 24 s ahead · Wi-Fi". Hidden (decided Dec 18): a double tap on the cover (five taps at first, two since Dec 18) turns it into a 3D record sleeve you can spin with a finger, the album's cover on the front and a back drawn by the app (album, track list, licence, credit); it opens with a lift, a glow in the cover's colours and one spin, with a light haptic tap at the lift and a firm one as it turns 3D (Dec 20), a flick keeps it spinning until a scroll view's friction stops it (E12); a ✕ closes it, and so does a new song (skip, previous or the song ending), which puts the flat cover back | Spotify controls and progress bar, Apple Music quality badge |
| Playback Lab | Live metrics: tap-to-sound time, stalls, current bitrate, buffered seconds, buffer target, data used, MB prefetched and prefetch hit rate. A bitrate-over-time chart only if there's time | New: my learning goal |
| Onboarding (decided Dec 19) | Three screens, shown once after the first launch's intro, with Skip; Settings › About › "Show introduction" opens them again (E17, E18). 1: what the app is, with the icon's mark exactly where the intro leaves it. 2: streaming and its measurements, with a small Now Playing following `BufferPolicy`'s own rules, six times faster. 3: building your own algorithms and measuring them ("Develop and test"), with the two switches and tap-to-sound going from 107 to 509 ms (Experiment 1's result, as on the Bento slide). Background: one orange glow from the bottom, breathing slowly (7 s) and never moving; drifting lights and a glow that rose with each swipe were tried and dropped as distracting | Apple's onboarding guidelines |
| Settings (decided Dec 19) | Opened by a gear in the Library's top-right corner; the yellow network warning stands to its left. One page per feature: **Prefetching** (enable, show bars, show network warning, prefetch on mobile data), **Adaptive buffer** (on/off; off means iOS decides), **Audio quality** (Auto, or always Low, Medium or High: 64, 128 or 256 kbps, for testing songs and algorithms at one quality; also in the quality badge's menu; decided Dec 26, E19), **General** (keep screen on; the intro always plays, so it has no switch), **On screen** (live measurements, quality badge, the Library's loading numbers), **Storage** (cache covers on/off, for testing songs and algorithms while covers download too; off keeps no cover, on disk or in memory, and asks first if cached covers would be deleted, decided Dec 26; size of cached covers, clear them after a confirmation), **About** (what the app is for, in one sentence, version, a link to the source code on GitHub, "Show introduction", music credits), and "Reset all settings". Everything is on by default except the prefetching bars and "Prefetch on mobile data" (E16) | iOS's own Settings |

**Must have by Dec 21**

- Stream HLS audio from my hosted files with `AVPlayer`, with adaptive bitrate across 3 quality levels.
- **Adaptive buffer:** the app decides how many seconds to download ahead from how long I've listened, the network and recent stalls, to avoid both stalls and wasted data (see "Adaptive buffer"). It's one of the main reasons I'm building the app.
- Now Playing with the buffered scrubber, play/pause, seek, next and previous.
- Library list of 50 to 70 tracks, and the mini-player.
- Background playback, plus Lock Screen and Control Center controls.
- **Smart prefetching** (decided Dec 16: the main focus): warm the start of the tracks I'm likely to tap, so tapping one plays almost instantly (see "Smart prefetching").
- A small Playback Lab: tap-to-sound time, stalls, bitrate, buffered seconds, buffer target, MB prefetched and hit rate.
- Runs on my iPhone and ships on External TestFlight.

**Should have**

- Preloading the next track so skipping is instant.
- Artwork caching: load covers just before their rows scroll into view and keep them in memory, so scrolling 50+ tracks stays smooth.
- Handling phone-call interruptions and headphones being disconnected.
- VoiceOver labels and Dynamic Type.

**Could have**

- Downloading one track for offline playback.
- Exporting a Lab session as CSV.
- Shuffle and repeat.
- Search (decided Dec 15: not now; the tabs are Library and Lab).

**Dropped** (decided Dec 16, to focus on smart prefetching): the quality picker (back since Dec 26 as Settings › Audio quality, mainly for testing), Data Saver, automatic quality chosen by our own rule, and the experiments on fixed versus adaptive quality, segment length and Data Saver. On Auto, the default, `AVPlayer` still picks the quality on its own, and the badge shows its choice.

## Design direction

Use a dark, music-app look with your own branding, and keep orange for the parts tied to my learning goal. I can attach `Challenge Response collage.png` as a visual reference.

| Token | Value | Use |
| --- | --- | --- |
| Background | `#121212` | Library and Lab screens |
| Now Playing background | `#000000` | Now Playing |
| Card | `#242424` | Metric cards, settings rows |
| Primary text | `#FFFFFF` | Titles, played part of the scrubber |
| Secondary text | `#B3B3B3` | Artists, labels |
| Buffered | `#9A9A9A` | Buffered part of the scrubber and mini-player line |
| Accent | `#FFA24C` | Learning-goal parts: quality badge, buffer label, Lab numbers. One exception (decided Dec 16): the outline around the playing song in the Library, its title and its waveform icon (Dec 17). Also the switches in Settings (Dec 19), because iOS's default green looks like another music app's on a dark screen, and the onboarding's glow (Dec 19), which is the icon's colour |

- Use the system font (SF Pro) and SF Symbols for every icon.
- Borrow these patterns: a bottom mini-player that persists across tabs, a full-screen Now Playing with large artwork and a chevron to dismiss, pill-shaped filter chips, and big round play/pause.
- Don't copy: Spotify's logo, brand green, app icon or typeface.
- Make touch targets at least 44 pt, and give every icon-only button an accessibility label.

## Audio content and hosting

The app streams a library of 50 to 70 royalty-free tracks that I host as static HLS files on GitHub Pages. There's no server code: HLS is just a playlist file plus small audio segments, and the player does the clever work. A library this size is what makes smart prefetching worth doing: only some rows are on screen, so the app has to guess what I'll tap.

**Size budget:** a published GitHub Pages site can be at most 1 GB (soft bandwidth limit: 100 GB a month). Measured on the first track: all 3 qualities together take about 3.1 MB per minute of music, so 1 GB holds about 300 minutes, which is about 85 tracks of 3.5 minutes. 50 to 70 tracks fit with room left for the experiment encodes. Measured on the whole library (Dec 16): 60 songs, 145 minutes, 531 MB, about 3.7 MB per minute with playlists and covers, so 53% of the limit.

1. **Choose tracks I'm allowed to use:** CC0, CC BY (with credit), or a royalty-free license. Take them from one source with one license where possible (for example one CC BY artist), so one license check and one credit format cover the whole library. Store each license and credit in `tracks.json`, and show the credits on an About screen. I'm choosing the tracks myself; I put the original files in `audio-source/` in this project, which git ignores. **The library (Dec 16):** 60 songs from nine HoliznaCC0 albums on Free Music Archive, each album page saying "The songs in this album are licensed under: CC0 1.0 Universal" (all nine checked Dec 16; no collaborations), September (OceanKing, Pixabay Content License), the first test song, was removed the same day, so the whole library is one artist under one licence. **Covers:** the albums' own artwork, embedded in the files (decided Dec 16). The album pages license the songs; the covers aren't mentioned explicitly, but the artist ships them inside the CC0 downloads and each album's description says "completely Public Domain, so use it how you want!". Credit the artist on the About screen anyway.
2. **Encode each track into 3 quality levels** with `scripts/make_hls.sh`:

```bash
#!/usr/bin/env bash
# Usage: ./make_hls.sh input.mp3 out_dir
# Makes a master playlist with 3 AAC variants: 64, 128, 256 kbps, 6-second segments.
set -euo pipefail
in="$1"; out="$2"
mkdir -p "$out"/{low,mid,high}
ffmpeg -y -i "$in" -vn \
  -map 0:a -map 0:a -map 0:a \
  -c:a aac -ar 44100 -ac 2 \
  -b:a:0 64k -b:a:1 128k -b:a:2 256k \
  -f hls -hls_time 6 -hls_playlist_type vod \
  -hls_segment_filename "$out/%v/seg_%03d.ts" \
  -master_pl_name master.m3u8 \
  -var_stream_map "a:0,name:low a:1,name:mid a:2,name:high" \
  "$out/%v/index.m3u8"
```

- `-vn` drops embedded album art, which the player would otherwise treat as video.
- After running it, open `master.m3u8` and check that it lists 3 variants, each with `BANDWIDTH` and `CODECS`. If my ffmpeg version behaves differently, fix the script before encoding everything.
- For the segment-length experiment, also encode one track with `-hls_time 2` and one with `-hls_time 10`.
- Each track needs 600 × 600 JPEG artwork. Royalty-free tracks often have none, so the library script generates a simple cover (a color plus the title) when there isn't one.
- **Scale with `scripts/build_library.swift`** (run `swift scripts/build_library.swift`): it runs `make_hls.sh` on every file in `audio-source/`, takes each album's own cover from its files (one file per album, shared by its songs, so the app downloads it once), generates one only for a song without artwork (a colour gradient with the title and artist in SF Pro, never green), removes covers no song uses any more, and writes `tracks.json`. Each cover address ends in `?v=` plus the first 8 hex digits of the picture's SHA-256 (decided Dec 17, E11): a changed picture gets a new address, so the app keeps covers without ever asking GitHub whether they changed. Covers come out byte-identical on every run, so the fingerprint only changes with the picture. Song details live in `tracks.csv` in the project root, which is versioned: the script adds a row for each new file, guessed from its tags or its name, and never overwrites rows I edit. A song is published only once its row has a title, an artist and a license. Adding tracks means dropping files in the folder and running it again; songs already encoded are skipped. It reports the site size against the 1 GB limit and never pushes.

3. **Publish to a separate public GitHub repo with Pages enabled: `academy-music-cdn`** (GitHub account `silvematt`; local copy at `~/Desktop/Academy/academy-music-cdn/`). It must be public, because Pages on a free account only serves public repos. Add an empty `.nojekyll` file so Pages skips Jekyll processing; with thousands of segment files this keeps each deploy under Pages' 10-minute limit.

```text
academy-music-cdn/
  .nojekyll
  tracks.json
  artwork/<id>.jpg
  hls/<id>/master.m3u8
  hls/<id>/only-low.m3u8, only-mid.m3u8, only-high.m3u8   // one quality each, same audio (Dec 26)
  hls/<id>/low/index.m3u8   + seg_000.ts, seg_001.ts …
  hls/<id>/mid/index.m3u8   + …
  hls/<id>/high/index.m3u8  + …
```

4. **Describe the catalog in `tracks.json`:**

```json
[
  {
    "id": "track-id",
    "title": "Track title",
    "artist": "Artist name",
    "album": "Album name",
    "durationSeconds": 228,
    "artworkURL": "https://silvematt.github.io/academy-music-cdn/artwork/album-id.jpg?v=e9a89974",
    "streamURL": "https://silvematt.github.io/academy-music-cdn/hls/track-id/master.m3u8",
    "license": "CC BY 4.0",
    "credit": "Artist name, source URL"
  }
]
```

GitHub Pages serves everything over HTTPS, so App Transport Security needs no exceptions. Changes on Pages can take a few minutes to appear. Apple's `mediastreamvalidator` tool can check the streams if playback misbehaves.

## Architecture and project structure

The app has three layers: SwiftUI screens read state from a few `@Observable` services, and those services wrap Apple frameworks. `PlayerEngine` is the hub.

```text
Screens    : Library (+ mini-player) | Now Playing | Playback Lab
Services   : TrackCatalog -> PlayerEngine -> PlaybackMetrics | NetworkMonitor (prefetch rules)
             AudioSessionController (calls, headphones) | NowPlayingController (Lock Screen)
Frameworks : GitHub Pages (tracks.json + HLS) | AVFoundation | MediaPlayer | Network
```

Lines tie each part to the layer above or below it. Arrows show one service handing data to another. `NetworkMonitor` tells `Prefetcher` how much it may prefetch, and `BufferPolicy` gives `PlayerEngine` its buffer target.

| Component | Kind | Responsibility |
| --- | --- | --- |
| `Track` | `struct`, `Codable` | One entry from `tracks.json` |
| `TrackCatalog` | `@Observable` class | Downloads and decodes `tracks.json`; exposes `tracks` |
| `PlayerEngine` | `@MainActor @Observable` class | Owns the `AVQueuePlayer` (on a tap it takes over a prefetched song's waiting player, Dec 18); play, pause, seek, next, previous; publishes current track, isPlaying, elapsed, duration, buffered-until, isBuffering, current bitrate |
| `PlaybackMetrics` | `@Observable` class | Startup time, stalls, bitrate samples, bytes, measured bandwidth |
| `NetworkMonitor` | `@Observable` class | `NWPathMonitor`: interface type, `isExpensive`, `isConstrained` |
| `BufferPolicy` | `struct` | Turns listening time, network and stalls into a forward-buffer target in seconds (see "Adaptive buffer") |
| `AudioQuality` | `enum` | Auto, Low, Medium or High, and which playlist each one opens (Dec 26) |
| `AppSettings` | `@MainActor @Observable` class | Every choice in Settings, saved in `UserDefaults`; screens and services read the same object, so a switch works at once (Dec 19) |
| `NowPlayingController` | class | `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` |
| `AudioSessionController` | class | `.playback` category, interruptions, route changes |
| `Prefetcher` | `@MainActor @Observable` class | A paused, muted waiting player for each song on the Library's screen (at most 24), the first alone, then 3 at a time; hands the tapped song's player to `PlayerEngine`; publishes seconds per song (the rows' bars), KB prefetched, hits and the first song's time to ready (see "Smart prefetching") |
| `ArtworkCache` | `@MainActor @Observable` class | Covers from memory (decoded at the size shown), then the phone's disk, then the network; one download per file; loads the next 10 rows' covers when a row appears; deletes saved covers the song list no longer uses; with "Cache covers" off it keeps nothing and loads nothing ahead (Dec 26); `CoverDiskStore` (an actor) keeps saved covers under 50 MB, deleting the least recently used first (decided Dec 17; our choice, not a measured number) (E10, E11) |

The Xcode project keeps its name, `MyCH3App` (decided Dec 15), so the app's code lives in `MyCH3App/MyCH3App/`:

```text
MyCH3App/MyCH3App/
  MyCH3AppApp.swift                 // creates the services, passes them with .environment
  Models/Track.swift
  Models/AudioQuality.swift
  Services/TrackCatalog.swift
  Services/PlayerEngine.swift
  Services/PlaybackMetrics.swift
  Services/NetworkMonitor.swift
  Services/BufferPolicy.swift
  Services/NowPlayingController.swift
  Services/AudioSessionController.swift
  Services/Prefetcher.swift
  Services/ArtworkCache.swift
  Services/CoverDiskStore.swift
  Services/AppSettings.swift
  Views/CoverImage.swift            // a cover from ArtworkCache, for rows, mini-player and Now Playing
  Views/Library/LibraryView.swift
  Views/Library/MiniPlayerView.swift
  Views/NowPlaying/NowPlayingView.swift
  Views/NowPlaying/QualityMenu.swift       // the quality badge and its menu
  Views/NowPlaying/BufferedScrubber.swift
  Views/NowPlaying/CoverStage.swift        // the cover, or the hidden sleeve, and the swap between them
  Views/NowPlaying/VinylSleeveView.swift   // the hidden 3D sleeve (RealityKit, iOS 18+)
  Views/NowPlaying/SleeveSpin.swift        // how the sleeve turns: finger, momentum, friction
  Views/NowPlaying/SleeveBack.swift        // the sleeve's back, drawn from the song list
  Views/Lab/PlaybackLabView.swift
  Views/Lab/BitrateChart.swift
  Views/Settings/SettingsView.swift    // the list of pages, and the look they share
  Views/Settings/SettingsPages.swift   // one small page per feature
  Views/About/AboutView.swift       // version and music credits, inside Settings
  Views/Launch/IconMark.swift       // the icon's shapes, shared with the launch image script
  Views/Launch/LaunchIntroView.swift
  Views/Onboarding/OnboardingView.swift   // the three screens, Skip, dots and button
  Views/Onboarding/OnboardingDemos.swift  // the small player and the switches they show
  Views/Onboarding/GlowBackground.swift
scripts/make_hls.sh
scripts/make_launch_image.swift
scripts/build_library.swift
tracks.csv
LEARNING_LOG.md
```

- iOS 17 is the minimum, for the Observation framework and Swift Charts (decided Dec 15; my iPhone 17 runs iOS 27.0.1).
- Create the services once in `MyCH3AppApp` and pass them to views with `.environment(...)`. Views read state and call methods; they never touch `AVPlayer` directly.
- `PlayerEngine` runs on the main actor, because its observations drive UI updates.
- If Swift 6 strict-concurrency errors around AVFoundation get in the way, explain the error to me before working around it.

## Playback engine

`PlayerEngine` wraps one `AVQueuePlayer` and turns its state into simple values the views can read. This is the core of the learning goal, so explain each observation as you add it.

**Loading and queueing**

- Create `AVPlayerItem(url: track.streamURL)` from the master playlist. AVPlayer picks and switches quality levels on its own.
- Keep the next track's item in the queue so it starts loading before the user skips. Measure skip-to-sound time with and without this.
- Leave `automaticallyWaitsToMinimizeStalling` at its default (`true`). Turning it off is one of the Lab experiments.

**What to observe**

| Source | What it tells us | Used for |
| --- | --- | --- |
| `player.timeControlStatus` | playing, paused, or waiting to play | Loading spinner, stall detection, startup timer |
| `player.reasonForWaitingToPlay` | Why it's waiting | Status line and Lab |
| `item.status` | Ready to play, or failed | Error and retry state |
| `item.loadedTimeRanges` | Which part of the track is buffered | Grey layer on the scrubber, "buffered ahead" |
| `item.isPlaybackLikelyToKeepUp`, `item.isPlaybackBufferEmpty` | Buffer health | Lab |
| `addPeriodicTimeObserver` every 0.25 s | Current position | Scrubber and elapsed time |
| `AVPlayerItem.newAccessLogEntryNotification` | A new access log entry: bitrate, bandwidth, stalls, bytes | Lab metrics |
| `AVPlayerItem.playbackStalledNotification` | The buffer ran out | Stall count |
| `AVPlayerItem.didPlayToEndTimeNotification`, `failedToPlayToEndTimeNotification` | Track ended or failed | Advance the queue, show an error |

**Rules for the numbers**

- Buffered ahead = the end of the loaded range that contains the current time, minus the current time.
- Startup time = from the tap (`ContinuousClock.now`) to the first switch to `.playing`. Also record the access log's `startupTime` and compare the two. Decided Dec 18: shown as "Tap to sound" in milliseconds on Now Playing only, without `startupTime`. Timed: a tap on a new song, next and previous; not a resume or a song that starts by itself. When a new song replaces one that's playing, the player first reports "playing" again, unchanged: only a change from another state into `.playing` counts.
- Current quality comes from the access log's `indicatedBitrate`. Measured network speed is `observedBitrate`.

**Tuning controls**

- `item.preferredForwardBufferDuration`: how many seconds to buffer ahead. Apple calls it the "preferred" duration: `0` lets the player choose (on Wi-Fi that downloaded the whole song), a low value makes stalls more likely, a high value uses more system resources (Evidence E6). Whether a change in the middle of a song takes effect right away is still to be measured. `BufferPolicy` sets it (see "Adaptive buffer").
- `item.preferredPeakBitRate`: caps quality. Not used: it's a maximum, so it can't force a quality; Settings › Audio quality opens a playlist with one quality instead (Dec 26, E19); kept here because it's how a cap would work. Set each cap just above the matching variant's `BANDWIDTH` value in `master.m3u8`. ffmpeg 9.1 (installed Dec 15) measures each track's real peak instead of a fixed value: the first track came out at 72,805, 140,797 and 277,843, so Low = 80,000 and Normal = 160,000 still sit just above. Checked after encoding the library (Dec 16): peaks reach 84,217 (low), 153,913 (mid) and 299,115 (high), on Moon Stone 3, so a low cap of 80,000 would now need raising to about 90,000 if caps ever come back. Auto and High mean no cap (`0`).
- `item.preferredPeakBitRateForExpensiveNetworks`: applies only on mobile data or a hotspot. Not used since Dec 16 (no Data Saver).

**Seeking and errors**

- Seek with `seek(to:toleranceBefore:toleranceAfter:)`. While the user drags the scrubber, ignore updates from the time observer.
- When `item.status` is `.failed`, or the item fails to play to the end, show a retry button instead of a frozen screen.

## Adaptive buffer

It's one of the main reasons I'm building the app. Every rule below rests on a source in the "Evidence" section (E1, E2, …), so I can explain why each number is what it is.

**The trade-off.** A big buffer survives signal loss and saves battery on mobile data, but wastes data when I skip. A small buffer wastes little, but stalls when the signal is gone for longer than the buffer, and keeps the radio awake. A big buffer costs no extra data on songs I finish, only on skips: wasted data ≈ skip rate × seconds buffered ahead at the moment of the skip × bitrate.

**What the evidence says, in short**

- **Skips happen early.** 35% of Spotify plays end in the first 30 s. A play that gets past 30 s is finished 79% of the time, against 51% of all plays (E1). Spotify's own researchers found the same pattern in later data (E2).
- **Buffering everything up front wastes a lot in practice.** YouTube's aggressive buffering threw away 25–39% of the data it downloaded, because people stopped watching early (E3). Our model, built on Spotify's skip data, predicts 40% for "whole song at once" (Model).
- **On mobile data, many small downloads cost more battery than one big one.** The radio stays in a high-power state for about 12.5 s after each download, and that "tail" was nearly 60% of the energy of a typical download on 3G (E4). A real music app lost close to half its radio energy to tiny repeated transfers (E5).
- **A low buffer makes stalls more likely**, according to Apple (E6).

**The design.** The buffer target changes during playback:

- `BufferPolicy` is a plain struct with one function and no AVFoundation, so it's easy to reason about, test and present.
- **Inputs:** seconds listened in this song, the song's duration, the network (Wi-Fi, expensive, constrained) and stalls so far in this song.
- **Output:** the target for `preferredForwardBufferDuration`, in seconds.
- `PlayerEngine` asks the policy again when an input changes (every few seconds of listening, a network change, a stall) and sets the answer on the current item.

**Rules, version 1.** Proposed by Claude from the evidence; I decided to keep all four numbers on Dec 15. Experiment 3 checks them on the device.

| Situation | Target | Why (evidence) |
| --- | --- | --- |
| First 30 s of a song | 20 s ahead | 35% of plays end here (E1), so download little. 30 s is the latest point in the skip data, and most skips are over by about 20 s (E1). Not lower than 20 s: a low buffer makes stalls more likely (E6); 20 s is about 3 segments. Experiment 3 checks that it doesn't stall more than a fixed 30 s |
| Listened 30 s or more | The rest of the song | 79% of these plays are finished (E1), so the download is rarely wasted. One big download lets the radio sleep (E4, E5). Once downloaded, no signal loss can stop the song |
| A stall happened in this song | The rest of the song, right away | The network can't keep up, so protection matters more than waste. This one is reasoning, not data: Experiment 3 tests it |
| Mobile data | Same rules | Phone listeners skip more than desktop listeners (51% vs 40% of plays, E1), which makes the small start even more worthwhile. Spotify handles mobile data cost with a separate quality setting, not the buffer (E7) |
| Low Data Mode | Same rules | A smaller buffer adds stalls (E6), and downloading a little at a time costs battery (E4). (Data Saver, which would have lowered the bitrate instead, was dropped Dec 16) |

**Predicted result** (Model, from E1's skip data, 3.5-minute song, fast network):

| Strategy | Wasted per play | Share of downloaded data |
| --- | --- | --- |
| Whole song at once (the player's default on Wi-Fi) | 84 s of audio | 40% |
| Fixed 30 s ahead | 14 s | 10% |
| Adaptive | 19 s | 13% |

So adaptive should cut waste by about three quarters compared with the default on Wi-Fi. It wastes 5 s more per play than a fixed 30 s buffer, and in exchange the plays most likely to be finished are protected against signal loss of any length. Experiment 3 measures whether the real numbers agree.

**The switch** (Dec 19): Settings › Adaptive buffer. Off sets the target to `0`, so iOS decides, as in an app without this feature; Now Playing then says "Target set by iOS". A change applies to the song already loaded.

**Make it visible:** show the current target on Now Playing's status line and in the Lab, so the demo shows it change from "20 s" to "whole song".

**How we build it.** Before any code, Claude explains the idea and the trade-off of each rule, with its evidence, and I decide the numbers. Claude writes the code. When a rule changes, update its evidence or experiment result in the same commit.

## Smart prefetching

The goal: when I tap a track I'm likely to tap, it plays almost instantly, and the app spends as little data as possible on tracks I don't play. Before sound starts, the player has to connect to the server, download `master.m3u8`, download the variant playlist and download the first segment. Prefetching does some of those steps before the tap. On the 3G profile each round trip waits about 0.2 s, and the first 6-second segment is about 48 KB at 64 kbps (about 0.5 s on 3G).

**Decided Dec 18: a waiting player for every song on screen** (my design; tested in E13):

- Each song on the Library's screen gets a paused, muted player that downloads its start. When I tap that song, its player becomes the app's player (`PlayerEngine` switches to it). Downloaded audio stays inside the player that downloaded it, so this is the only way to use it (E13). Next and previous use it too, when that song was on screen.
- How much: we ask for 6 s (one segment, the bars go from 0 to 6); the player always takes two segments, 12 s. At the lowest quality that's about 106 KB per song, 1.3 MB for a screen of 12 songs (E13); on my iPhone's fast Wi-Fi the player took the highest, 419 KB per song and 5.0 MB for the screen (Experiment 1, Dec 20).
- The first song goes alone, because its time to ready is the network measurement; then 3 at a time (our choice).
- No guessing which row I'll tap: every song on screen. Wait until scrolling has settled for 0.5 s, so a fast scroll doesn't start 20 downloads. A row that scrolls away stops loading; a ready one keeps its player while there's room. At most 24 waiting players (our choice; 24 worked in the simulator, E13), the one that left the screen first lets go first. The song playing isn't prefetched; the one played before it can be again.
- Level 1 (warming only the playlists) dropped: a waiting player loads the playlists first anyway.
- Not doing: our own segment cache with `AVAssetResourceLoaderDelegate` (it can't serve HLS segments), or `AVAssetDownloadTask`, Apple's offline downloads (see E13).
- Switches (Dec 19): Settings › Prefetching. Turning it off also empties the waiting players, so the next tap measures a start without prefetching (Experiment 1's baseline). "Prefetch on mobile data" lifts only the mobile-data rule, never Low Data Mode.
- Visible: a grey bar on each row being prefetched (off by default since Dec 19; turn it on in Settings for demos and experiments); the Library's footer shows songs and KB prefetched, how many were played, the waiting players and the first song's time; Now Playing adds how much was prefetched at the tap to the tap-to-sound time (Dec 19): "· prefetched" (all of the first 6 s), "· partly prefetched" (some audio, so it had a head start) or "· not prefetched" (no audio, or prefetching switched off).
- To decide (found Dec 18): once a song has played on a fast network, `AVPlayer` starts new songs at a higher quality, so a prefetch takes about 415 KB at 256 kbps instead of 106 KB (E13). Capping the waiting players at the lowest quality (`preferredPeakBitRate` about 90,000) and lifting the cap on tap would keep 106 KB, with the first 12 s of a prefetched song at 64 kbps. Audio quality on Low (Dec 26) also gives 64 kbps prefetches, but for the whole song.
- Audio quality (Dec 26): the waiting players load the chosen quality, and a change in Settings empties them and loads again. A change, in Settings or in the quality badge's menu, works at once like the other settings: the loaded song is loaded again from where it was, after a short silence, and keeps the seconds listened, so the buffer target doesn't go back to 20 s. Going back to Auto also rescues a song too heavy for the network.

**Network rule** (decided Dec 18): prefetch only on a good, fast connection. Built Dec 18, the instant checks from `NetworkMonitor` (`NWPathMonitor`): no prefetching without a connection, in Low Data Mode (E15) or on mobile data and hotspots (`isExpensive`); downloads still running stop, songs already ready keep their players, and songs that failed are tried again once the network is fine. A yellow icon top-right then says why when tapped ("Prefetching was not performed because…"). Still to build: "too slow", judged by the first song's time to ready, once I've measured it on my iPhone (a 1 s limit was tried Dec 18 and removed before testing; the simulator's first song took 979 to 1,132 ms on the Mac's Wi-Fi). Prefetching regardless of the network costs data and stalls, most on slow networks (E14). `NWPath.linkQuality` (iOS 26+) is only a first guess: Apple says not to gate on it (E15). The cut-off for "too slow" comes from measurements on my iPhone (Wi-Fi, Lab 400k, Lab 100k). Consequence: on Lab 100k the yellow icon shows, so the instant-play demo and Experiment 1 run on a good network.

**Measure it:** tap-to-sound time, MB prefetched, and hit rate (prefetched tracks that were then played, divided by tracks prefetched). Show them in the Lab.

## Background audio, Lock Screen and interruptions

Music has to keep playing with the screen locked, show up on the Lock Screen, and behave politely when a call comes in.

- **Capability:** turn on Background Modes › "Audio, AirPlay, and Picture in Picture" (`UIBackgroundModes` = `audio`).
- **Audio session:** call `AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio)`, then `setActive(true)` before the first play.
- **Now Playing info:** set title, artist, artwork (`MPMediaItemArtwork`), duration, elapsed time and playback rate on `MPNowPlayingInfoCenter.default()`. Update it when the track changes, on play/pause and after a seek, not on every tick.
- **Remote commands:** handle play, pause, toggle play/pause, next track, previous track and change playback position on `MPRemoteCommandCenter.shared()`.
- **Interruptions:** on `AVAudioSession.interruptionNotification`, pause when it begins. When it ends, resume only if the options include `.shouldResume`. Built Dec 18: `AVPlayer` pauses by itself when a call begins (Apple, "Handling audio interruptions"); after the call the app resumes only if iOS says `.shouldResume` and the listener hadn't pressed pause before the call (the engine remembers the last request, play or pause).
- **Route changes:** on `AVAudioSession.routeChangeNotification` with reason `.oldDeviceUnavailable` (headphones unplugged, AirPods taken out), pause.

Test on the device: lock the phone, use Control Center, trigger Siri or a call, and disconnect AirPods mid-song.

## Playback Lab: metrics and experiments

The Lab turns the learning goal into numbers: I change one thing, measure on a slow network, and record the before and after. Those numbers go on the Bento slide.

| Metric | How to measure it | Shown as |
| --- | --- | --- |
| Time to first sound | Own timer from tap to `.playing`; also the access log's `startupTime` | Milliseconds (decided Dec 18) |
| Stalls | Count of `playbackStalledNotification`; also the access log's `numberOfStalls` | Count |
| Current bitrate | Access log `indicatedBitrate` | kbps |
| Network speed | Access log `observedBitrate` | Mbps |
| Buffered ahead | `loadedTimeRanges` | Seconds |
| Buffer target | `BufferPolicy`'s answer, as set on the item | Seconds, or "whole song" |
| Data used | Sum of `numberOfBytesTransferred` across access log events | MB |
| Bitrate over time | Sample `indicatedBitrate` every 2 s | Swift Charts step line |
| Network | `NWPathMonitor`: interface, `isExpensive`, `isConstrained` | Wi-Fi or mobile, Low Data Mode |

**Simulating bad networks:** on the iPhone, turn on Developer Mode, then go to Settings › Developer › Network Link Conditioner, pick a profile and turn on **Enable**. The built-in profiles (3G, Edge) weren't designed around our bitrates, so use these custom profiles, added in the same menu. They sit between our levels (64, 128, 256 kbps; peaks about 73, 141 and 278 kbps in `master.m3u8`, measured on September, the first test song). Peaks vary by song, so experiments use **Music Box 9** (4:00; peaks 72.8, 140.8 and 281.7 kbps, the closest to September's), with **Toy Box** (2:36; 73.3, 141.0, 279.6) as a second song for cold runs:

| Profile | Download | Upload | Delay (each direction) | Loss | What we should see |
| --- | --- | --- | --- | --- | --- |
| Lab 200k | 200 kbps | 100 kbps | 150 ms | 0% | Too slow for 256: settles at 128 kbps |
| Lab 100k | 100 kbps | 50 kbps | 200 ms | 0% | Too slow for 128: drops to 64 kbps, buffer grows slowly |
| Lab 50k | 50 kbps | 30 kbps | 300 ms | 0% | Too slow even for 64: stalls |
| Lab 300k | 300 kbps | 150 kbps | 100 ms | 0% | Only about 8% above 256's peak: may settle at 256, stay at 128 or switch between them |
| Lab 400k | 400 kbps | 200 kbps | 100 ms | 0% | About 44% above 256's peak: should settle at 256 |

**Start every run cold.** iOS's media system keeps recently played audio outside the app (seen Dec 15: at 100% Loss the app still played while Safari loaded nothing). If a run plays from that copy, its numbers measure the cache, not the network. So each run uses a song nobody has played in the last 10+ minutes, and before a series I check at 100% Loss that the song doesn't start.

Run each experiment 3 times on the same profile and record the median.

**Experiments, in priority order** (decided Dec 16; all on Lab 100k unless stated):

1. **Smart prefetching, the key experiment.** Tap-to-sound time with no prefetch, warmed playlists (level 1) and standby player (level 2), plus MB prefetched and hit rate.
2. **Adaptive buffer.** Setups: fixed 30 s, system decides (`0`) and adaptive (`BufferPolicy`); optionally fixed 5 s and 15 s. Run two scenarios for each setup:
   - Skip after 10 s: data used (MB), which shows the waste.
   - Signal lost for 30 s starting at 0:40 (airplane mode, or Network Link Conditioner's 100% Loss profile): stalls and seconds stalled.
   - The switch in Settings covers two setups, adaptive and "system decides"; a fixed 30 s would need a code change (Dec 19).
   - Compare the results with the prediction in Evidence, "Model".
3. Next-track preloading on and off: time from tapping next to hearing sound.

**Results so far** (Dec 20, my iPhone 17, good Wi-Fi, 10 songs per setup; details in `LEARNING_LOG.md`). These are the only results: Claude Code automated the tests, and I corrected the values with data I measured and calculated. They're also on the Bento slide, in the onboarding and in the README:

| Experiment | Off | On | Difference |
| --- | --- | --- | --- |
| 1. Prefetching: tap to sound | 509 ms | 107 ms | 5 times faster; just over E9's 0.1 s |
| 2. Adaptive buffer: data used when skipping after 5 s | 4.5 MB | 1.3 MB | 71% less |

- The price of prefetching: 5.03 MB for a screen of 12 songs, more than the 3.2 MB saved on one skip. It supports keeping it off on mobile data.
- The second result is close to the model's "about three quarters less" (Evidence, "Model"), but the model covers every kind of play and this only 5 s skips, so it supports the prediction without proving it.
- Still to run: both on Lab 100k, and the signal-loss scenario.

Log every run in `LEARNING_LOG.md` in this format:

```markdown
## 2026-12-18 · Experiment 1: fixed vs adaptive quality
Profile: Lab 200k · Track: track-id · 3 runs, median shown
| Setup | Startup (s) | Stalls | Data (MB) |
| --- | --- | --- | --- |
| Fixed 256 kbps | | | |
| Adaptive | | | |
What I learned: …
```

## Evidence

Every design decision rests on sources I can cite. Each entry: the source, what it says (checked against the source itself, Dec 15), what I concluded, what it's used for, and how strong it is. Numbered so rules can point to them.

**E1 · When Spotify listeners skip.** Paul Lamere, ["The Skip"](https://musicmachinery.com/2014/05/02/the-skip/), Music Machinery, May 2, 2014: several billion Spotify plays from millions of listeners.

- *What it says:* a skip is "any time the listener abandons a song before the song finishes". 24.14% of plays are skipped in the first 5 s, 28.97% in 10 s, 35.05% in 30 s and 48.6% before the end. "Most of the song skips happen within the first 20 seconds or so of the song, and after that there's a relatively small but steady skipping rate." Mobile 51.1% vs desktop 40.1%.
- *What I concluded:* of the plays that survive 30 s, (100 − 48.6) ÷ (100 − 35.05) = 79% are finished, against 51% of all plays. Before 30 s, buffering the whole song is close to a coin flip; after 30 s it's a good bet.
- *Used for:* the small start and the switch at 30 s.
- *Strength:* very large real dataset, but a blog post by a data scientist at The Echo Nest (just bought by Spotify), not peer reviewed, from 2014.

**E2 · The same skip pattern in later Spotify data.** Montecchio, Roy, Pachet, ["The skipping behavior of users of music streaming services and its relation to musical structure"](https://pmc.ncbi.nlm.nih.gov/articles/PMC7526936/), PLOS ONE 15(9), 2020: Spotify researchers, over 3 billion skip events over three months.

- *What it says:* "most skips occur indeed at the very beginning of songs"; a 2018 Spotify replication of the quarter-in-5-seconds figure confirmed it. "Only roughly half of all songs are listened to in their entirety" (checked Dec 26; it repeats E1's analysis). Later skips cluster about 3.5 s after a change of musical section, and listeners tend to skip endings (silence, fade-outs).
- *What I concluded:* E1's pattern isn't a 2014 accident. After the start, skips are spread across the song, so there's no second "safe point" to wait for.
- *Used for:* confidence in E1.
- *Strength:* peer reviewed, huge dataset; the authors work at Spotify, and the text gives no exact share per time window.

**E3 · Aggressive buffering wastes data in a real service.** Finamore, Mellia, Munafò, Torres, Rao, ["YouTube Everywhere: Impact of Device and Infrastructure Synergies on User Experience"](https://engineering.purdue.edu/~isl/imc11.pdf), ACM IMC 2011: YouTube traffic measured at ISPs and campuses in Europe and the US.

- *What it says:* "60% of videos watched for no more than 20% of their duration"; aggressive buffering "causes 25%-39% of data to be unnecessarily transferred, since users abort the playback very early". That's for PCs; it "grows to 35-48% when mobile devices are considered" (checked Dec 26). Mobile users abort earlier than PC users.
- *What I concluded:* the waste formula isn't theoretical. A real service buffering far ahead wasted a quarter to over a third of its data, and our model predicts 40% for "whole song at once", the same range.
- *Used for:* not buffering the whole song from the start.
- *Strength:* peer reviewed, real traffic; but video, not music, and from 2011.

**E4 · Battery: one big download beats many small ones.** Balasubramanian, Balasubramanian, Venkataramani, ["Energy Consumption in Mobile Phones: A Measurement Study and Implications for Network Applications"](https://people.cs.umass.edu/~arun/papers/TailEnder.pdf), ACM IMC 2009.

- *What it says:* after a transfer the radio stays in a high-power state, the "tail": 12.5 s on 3G and about 6 s on GSM. "In 3G, a large fraction (nearly 60%) of the energy, referred to as the tail energy, is wasted in high-power states after the completion of a typical transfer." "Prefetching useful data reduces the number of transfers and their associated cumulative tail energy, while prefetching useless data incurs additional transmission energy."
- *What I concluded:* with a 20 s buffer the player fetches a 6 s segment about every 6 s, so the radio never gets to sleep. That's fine for 30 s but wasteful for a whole song. Once the rest of the song is probably useful (E1), fetching it in one go is better for the battery too.
- *Used for:* switching to "rest of the song" instead of staying small.
- *Strength:* peer reviewed measurements, but 3G phones from 2009. A later study ([Huang et al., MobiSys 2012](https://experts.umn.edu/en/publications/a-close-examination-of-performance-and-power-characteristics-of-4/)) found 4G LTE even less power-efficient, up to 23× worse than Wi-Fi, largely because of its tail (from the abstract; I haven't read the full paper).

**E5 · A music app's real battery problem was small repeated transfers.** Qian, Wang, Gerber, Mao, Sen, "Profiling Resource Usage for Mobile Applications: A Cross-layer Approach", ACM MobiSys 2011, and the follow-up ["Periodic Transfers in Mobile Applications"](https://public.websites.umich.edu/~hjx/file/www12.pdf), WWW 2012.

- *What it says:* in Pandora, the music was downloaded efficiently as one file, but tiny audience-measurement messages (about 2 KB, roughly every minute) used close to half of the radio's energy (write-ups give 46% and 50%). The follow-up: periodic transfers were under 1.7% of traffic but up to 30% of the resource impact for Pandora and Facebook.
- *What I concluded:* for a music app, the number of downloads matters more for battery than their size. It's the same lesson as E4, seen in a real music app.
- *Strength:* peer reviewed, 3G era. I read summaries and the follow-up's abstract, not the original Pandora section, and the summaries disagree slightly.

**E6 · What Apple says about the forward buffer.** Apple Developer Documentation: [`preferredForwardBufferDuration`](https://developer.apple.com/documentation/avfoundation/avplayeritem/preferredforwardbufferduration) and [`automaticallyWaitsToMinimizeStalling`](https://developer.apple.com/documentation/avfoundation/avplayer/automaticallywaitstominimizestalling).

- *What it says:* "If set to 0, the player will choose an appropriate level of buffering for most use cases. Setting this property to a low value will increase the chance that playback will stall and re-buffer, while setting it to a high value will increase demand on system resources." With `automaticallyWaitsToMinimizeStalling` on (the default), when the buffer runs out, "Playback will automatically resume when the likelihood of stalling has been minimized."
- *What I concluded:* the value is a preference, not a promise. Apple doesn't say how strictly the player follows it, and a [developer forum thread](https://developer.apple.com/forums/thread/63435) reports it not being respected. So the Lab must show the target and what's actually buffered side by side. The second quote explains our airplane-mode test: the player resumed on its own.
- *Strength:* official, but silent on exact behavior.

**E7 · What Spotify publishes.** Spotify Support, ["Audio quality"](https://support.spotify.com/in-en/article/audio-quality/); Kreitz and Niemelä, "Spotify – Large Scale, Low Latency, P2P Music-on-Demand Streaming", IEEE P2P 2010 (abstract), with the [talk slides](https://www.slideshare.net/slideshow/codebits/5756482) from the same year.

- *What it says:* quality levels Low ≈ 24 kbit/s, Normal ≈ 96, High ≈ 160, Very high ≈ 320; "Automatic" depends on the connection; quality can be set separately for Wi-Fi and mobile data; "Higher streaming quality uses more data". In 2010: median playback latency 265 ms, and only 8.8% of played data came from Spotify's servers (the rest from the local cache and other users). Slides: "towards end of a track, prefetch next one".
- *What I concluded:* Spotify publicly controls data with quality per network, a local cache and next-track prefetching. It doesn't publish its buffer rules, so our adaptive buffer is our own design built on E1 to E6, not a copy. Spotify's lowest level (24 kbit/s) is much lower than ours (64 kbit/s), which is worth considering for Data Saver.
- *Strength:* the support page is official and current. The 2010 paper is no longer online at its university page, so its prefetch detail comes from the talk slides.

**E8 · What Apple says about launch screens.** Apple Human Interface Guidelines, [Launching](https://developer.apple.com/design/human-interface-guidelines/launching) (read Dec 16).

- *What it says:* "Design a launch screen that's nearly identical to the first screen of your app or game. If you include elements that look different when launching completes, people may experience an unpleasant flash between the launch screen and your first screen." "Downplay the launch experience. A launch screen isn't part of an onboarding experience or a splash screen, and it isn't an opportunity for artistic expression." "Don't advertise. The launch screen isn't a branding opportunity." But since June 2024: "If you don't provide an onboarding experience, you might display your splash screen as soon as launching completes."
- *What I concluded:* the white screen at launch was the "unpleasant flash" (an empty launch screen is white in light mode), so the launch screen now matches the intro's first frame. The animation itself is a splash screen shown after launch, which Apple allows; it isn't the launch screen.
- *Used for:* the launch screen and the intro.
- *Strength:* official guidance; it gives no numbers for how long a splash may last.

**E9 · How long people wait without losing their train of thought.** Jakob Nielsen, ["Response Times: The 3 Important Limits"](https://www.nngroup.com/articles/response-times-3-important-limits/), Nielsen Norman Group, from his book *Usability Engineering* (1993).

- *What it says:* "0.1 second is about the limit for having the user feel that the system is reacting instantaneously". "1.0 second is about the limit for the user's flow of thought to stay uninterrupted, even though the user will notice the delay." "10 seconds is about the limit for keeping the user's attention focused on the dialogue."
- *What I concluded:* the intro should stay around 1 s, so it reads as a flourish and not a wait, in an app whose whole point is less waiting. The first version took 0.7 s and felt too quick on the device, so I chose 1.2 s (Dec 16): a conscious choice slightly past the limit. The split inside it is taste, tuned on the device.
- *Used for:* the intro's length.
- *Strength:* a classic, widely cited, but from 1993 and based on experience and older research rather than a new measurement.

**E10 · Decoding images at the size they're shown.** Apple Developer Documentation: [`preparingThumbnail(of:)`](https://developer.apple.com/documentation/uikit/uiimage/preparingthumbnail(of:)), [`kCGImageSourceShouldCacheImmediately`](https://developer.apple.com/documentation/imageio/kcgimagesourceshouldcacheimmediately) and [`AsyncImage`](https://developer.apple.com/documentation/swiftui/asyncimage) (read Dec 17), plus my own measurement. Apple's WWDC 2018 talk "Image and Graphics Best Practices" covers the same topic, but its transcript wouldn't load, so it isn't used here.

- *What it says:* "when the native image size is much larger than the bounds of the view, decoding the full size image creates unnecessary memory overhead. By creating a thumbnail image at a specified size with this method, you avoid the overhead of decoding the image at its full size." Decoding happens by default "only when you render the image"; `kCGImageSourceShouldCacheImmediately` decodes at creation instead. And: "In iOS 27, macOS 27, watchOS 27, tvOS 27, and visionOS 27 and later, AsyncImage caches downloaded image data following the transport protocol."
- *Measured (Dec 17, ImageIO on the Mac):* the After Dark cover is a 71,957-byte file; decoded at full size (600 × 600, 4 bytes a pixel) it takes 1,440,000 bytes; as a 144 px row thumbnail (48 pt at 3×), 82,944 bytes, 17 times less. Asking 1,200 px of it returns 600 px: ImageIO doesn't upscale.
- *What I concluded:* decode each cover once, at the size it's shown, on a background thread, and keep that in memory. The `AsyncImage` line corrects what I said before building: on iOS 27, which my iPhone runs, `AsyncImage` already keeps downloaded files by the HTTP rules (GitHub Pages: reuse for 10 minutes, then ask again). Our cache still adds decoded thumbnails in memory, no revalidation requests, covers loaded before their rows appear, the same behaviour on iOS 17 to 26, and numbers to measure.
- *Used for:* `ArtworkCache` and `CoverImage`.
- *Strength:* official documentation plus a measurement on our own covers; Apple gives no numbers of its own.

**E11 · Versioned addresses ("cache busting").** MDN Web Docs, ["HTTP caching"](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Caching), section "Cache Busting" (read Dec 17).

- *What it says:* "Content that never changes should be given a long `max-age` by using cache busting"; "it is a common best practice to change the URL each time the content changes"; URLs can "include a changing part based on a version number or hash value"; "the cache will not be reused again if the URL changes when a resource is updated." It shows both forms: "version in filename" (`bundle.v123.js`) and "version in query" (`bundle.js?v=123`).
- *What I concluded:* put a hash of each cover's bytes in its address, as a query (`?v=`), so the files on GitHub never need renaming. `tracks.json` is already checked at every launch (ETag), so it always carries the current address, and a saved cover can be trusted for as long as its address is in the list. Checked Dec 17: GitHub Pages serves `…jpg?v=e9a89974` byte-identical to `…jpg`.
- *Used for:* cover addresses in `build_library.swift`, and why `ArtworkCache` never revalidates.
- *Strength:* a standard, widely used web practice, documented by MDN; written for browsers and web servers, but the idea is the same for our own cache.

**E12 · Momentum that feels familiar.** Apple, ["Designing Fluid Interfaces"](https://developer.apple.com/videos/play/wwdc2018/803/), WWDC 2018, session 803: the transcript and the slides' code (read Dec 18).

- *What it says:* when something is thrown, "it coasts along, and it slows down, using this familiar deceleration that we're familiar with from scrolling", and "we're leaning on that familiarity people have with scrolling and how far content will go when scrolled". The slides' code takes `UIScrollView.DecelerationRate.normal` and works out how far a throw travels as `(initialVelocity / 1000.0) * decelerationRate / (1.0 - decelerationRate)`: the speed keeps the rate's share of itself every millisecond. "This projection function isn't just useful for positions, you can also use it for scales, or even for rotations."
- *Checked:* the rate is 0.998 (printed in the simulator, Dec 18), so the speed falls by e^-2.002 each second: 13.5% is left after 1 s.
- *What I concluded:* the sleeve's spin slows exactly like a scrolled list, so a flick goes about as far as people already expect. The other numbers in the spin (half a turn per 200 pt, at most 3 turns a second) are taste, tuned on the device.
- *Used for:* `SleeveSpin`, the hidden sleeve.
- *Strength:* Apple's own design talk and code, but from 2018 and about feel, not a measured study.

**E13 · What the player keeps when prefetching (our tests, and Apple's advice).** Throwaway code in the simulator, Dec 18, players muted; a small web server on the Mac stood in for GitHub, so the network could be switched off. Logged in `LEARNING_LOG.md`.

- *What we saw:* a paused player that was never told to play still downloads; asked for 1 to 6 s, it always took two segments (12 s) and stopped (the server's log: playlists, `seg_000` and `seg_001`). An item can't move to another player: "An AVPlayerItem cannot be associated with more than one instance of AVPlayer" (a crash). With the server off: a waiting player played its own song after 37 ms, up to 11.9 s; a new player given the asset another player had loaded never played (the same as the airplane-mode test on the iPhone, Dec 18); a song never loaded failed. 12 waiting players at once: all ready, memory +14 MB; 24: +20 MB; none failed, in two runs; each then played after about 18 ms. The whole app (GitHub, the Mac's Wi-Fi): 12 rows ready, 1,277 KB (106 KB each); a prefetched song 59 to 106 ms from tap to sound, a song never prefetched 653 ms; offline, prefetched songs 27 to 50 ms. After songs had played, new prefetches came at the highest quality (415 KB each, `high/` in the server's log).
- *What Apple says:* an Apple engineer on the developer forums ([thread 649810](https://developer.apple.com/forums/thread/649810)): "As long as the AVPlayerItem remains as the active item on the AVPlayer, it should retain its buffers", but "it is a bad idea to try to keep that many players in memory" and "There is no really good way to cache more than, say, 4-6 videos in memory at once." Other routes: a custom loader can't serve HLS segments (error -12881, [thread 113063](https://developer.apple.com/forums/thread/113063)); [`AVAssetDownloadURLSession`](https://developer.apple.com/documentation/avfoundation/avassetdownloadurlsession) is for offline downloads: "Use a discretionary session for opportunistic downloads", which the system defers "until network and battery conditions are favorable", and a non-discretionary download "displays a Live Activity on the Lock Screen and in the Dynamic Island" ([`AVAssetDownloadTask`](https://developer.apple.com/documentation/avfoundation/avassetdownloadtask)); a developer reports partial downloads waiting 10 to 60 s offline ([thread 776053](https://developer.apple.com/forums/thread/776053), Mar 2025, unanswered).
- *What I concluded:* the only way to use prefetched audio is to keep its player and play that very player. Audio players are much lighter than the video Apple's engineer talks about, so every song on screen (up to 24) is worth trying, checked on the iPhone.
- *Used for:* the prefetching design.
- *Strength:* direct measurements, but in the simulator, one or two runs each; Apple's advice is an engineer's forum answer about video, not documentation.

**E14 · A big app prefetches the start of what comes next, and pays for ignoring the network.** Li, Xie, Netravali, Jamieson, ["Dashlet: Taming Swipe Uncertainty for Robust Short Video Streaming"](https://www.cs.princeton.edu/~ravian/publications/dashlet_nsdi23.pdf), USENIX NSDI 2023: TikTok measured on emulated networks (read Dec 18).

- *What it says:* TikTok "always pre-buffers the first chunk for the next five videos regardless of network conditions, user patterns, and/or video. This, however, entails substantial QoE penalties and wasted data consumption"; "TikTok adopts the same buffering strategy regardless of network capacity". Dashlet, which adapts, has a median data wastage of 29.4%, "30.0% … lower than those with TikTok", and its gain is largest on slow networks: 543.7%, 221.4% and 36.6% better quality of experience at 2–4, 4–6 and 10–12 Mbps, diminishing "with throughput approaching to 20 Mbps".
- *What I concluded:* prefetching the start of the items I might play is what a major app does, so the idea is sound; doing it whatever the network hurts most on slow networks, which is why we prefetch only on a good connection.
- *Used for:* the network rule.
- *Strength:* peer reviewed, measured on a real app; but video, not music, and TikTok as of the paper.

**E15 · Low Data Mode and link quality (Apple).** WWDC 2019 session 712, ["Advances in Networking, Part 1"](https://developer.apple.com/videos/play/wwdc2019/712), and [`NWPath.linkQuality`](https://developer.apple.com/documentation/network/nwpath/linkquality-swift.property) (read Dec 18).

- *What it says:* "Prefetching is a great technique for improving performance, but it has this downside that you may end up fetching resources that the user never needs. So, when you're in Low Data Mode, you can … eliminate your pre-fetching". On link quality (iOS 26+: good, moderate, minimal, unknown): "Use this value to tune initial values for algorithms that can scale with the capabilities of the network. Do not use this value to gate connection attempts or to override adjustments that would be made based on actual network performance."
- *What I concluded:* no prefetching in Low Data Mode; link quality is at most a first guess, and our own measurement (the first song's time to ready) decides.
- *Used for:* the network rule.
- *Strength:* official. The WWDC quote comes from the session's transcript as shown in a search result; I haven't watched the session.

**E16 · What Apple says about settings.** Apple Human Interface Guidelines, [Settings](https://developer.apple.com/design/human-interface-guidelines/settings) (read Dec 19).

- *What it says:* "Aim to provide default settings that give the best experience to the largest number of people." "Minimize the number of settings you offer. Although people appreciate having control over an app or game, too many settings can make the experience feel less approachable". "Respect people's systemwide settings and avoid including redundant versions of them in your custom settings area."
- *What I concluded:* the defaults suit someone who never opens Settings (the prefetching bars, which explain how it works, are off); dark mode, text size and Reduce Motion stay out, because iOS controls them; crossfade, an equaliser and downloads stay out, because each is a feature, not a switch. One page per feature keeps the first page short.
- *Used for:* the Settings screen.
- *Strength:* official guidance; it gives no number for "too many".

**E17 · What Apple says about onboarding.** Apple Human Interface Guidelines, [Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding) (read Dec 19).

- *What it says:* "Ideally, people can understand your app or game simply by experiencing it, but if onboarding is necessary, design a flow that's fast, fun, and optional." "if you try to teach too much, people can feel overwhelmed and may be less likely to remember what they learned." If people can skip it, "don't present it again on subsequent launches, but make sure it's easy for people to find if they want to view it later. For example, you could make the tutorial available in a help, account, or settings area".
- *What I concluded:* three short screens with Skip, shown once, and available again from About.
- *Used for:* the onboarding.
- *Strength:* official guidance; it gives no number of screens.

**E18 · Tutorials don't make people better at using an app.** Nielsen Norman Group, ["Mobile Tutorials: Wasted Effort or Efficiency Boost?"](https://www.nngroup.com/articles/mobile-tutorials/), March 2020: 70 people, four iOS apps, half read the tutorial and half skipped it.

- *What it says:* success was 91% for readers and 94% for skippers, not a significant difference (p = 0.443); readers rated the tasks harder (4.92 against 5.49 on a 1 to 7 scale, p = 0.047).
- *What I concluded:* the onboarding says what the app is for and doesn't try to teach every control; more screens would likely hurt.
- *Used for:* keeping it to three screens.
- *Strength:* a controlled test, but with only four apps. I read the numbers in a search summary, not the full article.

**E19 · Forcing one quality (Apple's header, and our tests).** `AVPlayerItem.h` in the iOS 27.2 SDK, and throwaway code on the Mac and in the simulator, Dec 26, with Music Box 9 and a local server slowed to fixed speeds.

- *What it says:* with `preferredPeakBitRate` "the player should attempt to limit item playback to that bit rate"; and on choosing the first quality, "In all cases, AVPlayer may switch to other variants during playback."
- *What we saw:* fast network: a maximum of 160,000 started at 64 kbps and moved to 128; a playlist with only 256 in it played 256 from the first segment, starting after 0.4 s. At 100 kbps the same maximum played 64; a playlist with only 128 never started in about 50 s (two runs), asking for the second segment again and again. Only 256: started after 31 s at 200 kbps, and after 7 s at 400 kbps with no stalls. Opening `high/index.m3u8` directly also forces the quality, but the access log then has no bitrate (-1), which would empty the badge.
- *What I concluded:* the reliable way is a playlist with one quality in it; it keeps `EXT-X-STREAM-INF`, so the badge works. The price is that the player can't adapt, so Auto stays the default and the Settings page says so.
- *Used for:* Settings › Audio quality, `AudioQuality`, and the `only-*.m3u8` files from `build_library.swift`.
- *Strength:* official wording plus direct measurements, but on a Mac and in the simulator, mostly one run each; still to check on the iPhone.

**Model · How much each buffer strategy should waste.** My calculation from E1, in `scripts/waste_model.swift` (run it with `swift scripts/waste_model.swift`).

- *Assumptions:* a 3.5-minute song; skips after 30 s spread evenly over the rest of the song; the buffer fills instantly (fast network); E1's 2014 skip numbers.
- *Result:* whole song at once wastes 84 s of audio per play (40% of downloaded data, 1.34 MB at 128 kbps); fixed 30 s ahead wastes 14 s (10%, 0.23 MB); adaptive (20 s, then the rest of the song after 30 s) wastes 19 s (13%, 0.31 MB).
- *What I concluded:* adaptive should cut waste by about three quarters compared with the player's default on Wi-Fi, for 5 s more than a fixed 30 s buffer. Experiment 3 checks this prediction against real measurements.

## Plan

Work through these milestones in order, at my own pace. Don't assume which day a step happens, or that a milestone takes a day: refer to steps by their order ("next", "after the Library"). The only fixed dates are the deliverable (Dec 21) and the presentation (Dec 22). Keep the app working end to end after every step, because any build may be the one I send to External TestFlight.

**1. Setup and first sound**

- [x] Xcode project: SwiftUI, iOS 17 minimum, bundle ID, signing, runs on my iPhone
- [x] App record in App Store Connect
- [x] Encode one track with `make_hls.sh`, publish it on GitHub Pages, play it with `AVPlayer` on the device
- [x] First build (1.0, build 1) uploaded and submitted for External TestFlight review, Dec 15

**2. Engine and Now Playing**

- [x] `PlayerEngine` with observations; Now Playing with the buffered scrubber, play/pause, seek
- [x] Quality badge with the live bitrate (access log): shows the level `AVPlayer` has chosen
- [x] Adaptive buffer, first version: `BufferPolicy` with the listening-time rule and the stall rule; buffer target on the status line
- [x] Background playback (Background Modes › Audio)

**3. Library**

- [x] Write `build_library.swift` and the `tracks.csv` song sheet (Dec 16)
- [x] Run it on the tracks I've collected (aim for 50 to 70, HoliznaCC0 albums marked CC0 1.0, no collaborations); check each license; host them and `tracks.json` (Dec 16: 61 songs; September was removed the same day, so 60 songs, 531 MB)
- [x] `TrackCatalog`: start loading `tracks.json` when the app starts, so the intro covers it; the intro never waits for it. Keep the last list on the phone and show it at once, then check for new songs in the background (decided Dec 16). Measure whether the list was ready before the intro ended (Dec 16: built, shown in the Library's footer; device numbers still to log)
- [x] Library view with artwork caching, the mini-player, next and previous (Dec 16–17)
- [x] Tap-to-sound timer, from the tap to the first sound, shown on screen: the number prefetching has to improve (Dec 18: in milliseconds, on Now Playing's stats only; device numbers still to log)
- [ ] Upload build 2 to External TestFlight, the first build that's a real app (build number 2, `ITSAppUsesNonExemptEncryption` = NO)

**4. Smart prefetching (the main focus)**

- [ ] Baseline: tap-to-sound with no prefetching, cold songs, on Lab 100k
- [x] Research into "Evidence" (E13 to E15); decided Dec 18: no guessing, every song on screen
- [x] ~~Level 1: warm the playlists of visible rows once scrolling settles; measure~~ Dropped Dec 18: a waiting player loads the playlists first anyway
- [x] A waiting player for every song on screen, handed to the engine on tap (Dec 18; simulator: 59 to 106 ms against 653 ms, offline 27 to 50 ms; works on the iPhone)
- [ ] Decide: cap the waiting players at the lowest quality (106 KB a song instead of up to 415 KB)
- [x] Network rule, instant checks (Dec 18): no prefetching without a connection, in Low Data Mode or on mobile data; a yellow icon top-right with the reason (E14, E15; simulator checked with fake network reports; works on the iPhone)
- [ ] Network rule, "too slow": measure the first song's time to ready on my iPhone (Wi-Fi, Lab 400k, Lab 100k), then I pick the cut-off
- [ ] Covers follow the network rules too: on slow networks and in Low Data Mode, load only on-screen covers, nothing ahead (noted Dec 17: on Lab 100k the first screen's 5 covers, 350 KB, would take about 28 s, competing with the song's audio; arithmetic, not yet measured)
- [ ] Next-track preloading
- [ ] Small Lab screen: tap-to-sound, MB prefetched, hit rate, stalls, buffer target, bitrate

**5. Experiments and polish**

- [x] Experiments 1 and 2 on good Wi-Fi: tap to sound, and data used on a 5 s skip (Dec 20)
- [ ] Experiments 1 and 2 on Lab 100k, and the signal-loss scenario; fill in `LEARNING_LOG.md`
- [x] Lock Screen controls, remote commands, interruptions, route changes (Dec 18: `NowPlayingController` and `AudioSessionController`; checked in the simulator with fake calls and headphone events; the real Lock Screen, Control Center, Dynamic Island and calls to check on the iPhone)
- [x] Settings, opened by a gear in the Library, with a page per feature, and the About screen with the music credits (Dec 19; every switch checked live and after a relaunch in the simulator; approved the same day)
- [x] Onboarding: three screens, once, after the intro (Dec 19; checked in the simulator on a normal iPhone and an iPhone SE, and tried on my iPhone)
- [x] Onboarding: the example 59 and 653 ms replaced with Experiment 1's results on my iPhone, 107 and 509 ms
- [ ] VoiceOver labels, Dynamic Type, error and retry states
- [x] Launch screen that matches the app (no white flash) and a 1.2 s intro on every cold launch (side quest, Dec 16; may move to onboarding later)
- [x] Hidden 3D record sleeve: a double tap on Now Playing's cover (five taps at first), RealityKit (SceneKit is deprecated since iOS 26), iOS 18+; the back is drawn from the song list, since no album came with back artwork; `tracks.json` gained each song's album; opening with a lift, a glow and one spin, and momentum with a scroll view's friction (E12) (side quest, Dec 18). Extras (the record peeking out, pinch to zoom) to decide later
- [ ] If time: the bitrate chart; the airplane-mode test (airplane mode on, tap play, airplane mode off, wait 30 s; if it doesn't recover, restart loading when `NetworkMonitor` reports the connection is back)

**6. Ship (deliverable due Dec 21)**

- [ ] Final build on External TestFlight; check that the public link installs the app
- [ ] Screenshots, QR code and before/after numbers for the Bento slide; submit

**7. Present (Dec 22)**

- [ ] Rehearse a 1-minute live demo with the Lab 100k profile: tap a likely song (plays at once), then an unlikely one (slower), and watch the buffer target switch at 0:30

## External TestFlight checklist

External testers can install only after Apple's Beta App Review approves a build, so submit early and keep the app working end to end.

- [ ] Bundle ID registered and app record created in App Store Connect under the Academy team
- [ ] Version `1.0`; increase the build number on every upload
- [x] `ITSAppUsesNonExemptEncryption` set to `NO` in Info.plist (Dec 19; the app only uses standard HTTPS), so uploads skip the export-compliance question
- [ ] App icon from a single 1024 × 1024 image
- [ ] Xcode: Product › Archive, then Distribute App › App Store Connect
- [ ] TestFlight › Test Information: beta app description, what to test, feedback email, contact details for the reviewer
- [ ] Create an external testing group, add the build, submit it for review
- [ ] After approval, turn on the group's public link and make a QR code for the Bento slide
- [ ] Music credits visible on the About screen, in case the reviewer asks about content rights

## Definition of done and Bento slide inputs

The project is done when someone installs it from the TestFlight public link and it streams smoothly on a slow network, with numbers that show why.

- [ ] All tracks stream over HLS with adaptive bitrate on a physical iPhone
- [ ] Now Playing shows played and buffered progress; the Lab shows live metrics
- [ ] Plays in the background with Lock Screen controls, and recovers after a call
- [ ] At least 3 experiments logged with before and after numbers
- [ ] A tester installed it through the External TestFlight public link
- [ ] VoiceOver can play/pause, skip and move the scrubber

The Bento slide (due Dec 21) needs these pieces from the build:

- The learning-goal sentence
- Spotify and Apple Music as the inspiration apps
- 2 or 3 screenshots: Now Playing, Library and Lab
- The TestFlight QR code
- The best before/after result from `LEARNING_LOG.md`
- Technologies: Swift, SwiftUI, AVFoundation, HLS, MediaPlayer, Network, Swift Charts
- An accessibility tile: VoiceOver and Dynamic Type

## Open questions settled at the start

Settled on Dec 15:

- [x] App name and bundle ID: keep the Xcode project `MyCH3App` and bundle ID `com.MATTIASILVESTRO.MYCH3App`; no rename
- [x] Team: keep the project's current team (`RY8D6J85ZL`); don't change signing
- [x] GitHub: code in the repo `silvematt/StreamLab` (called `CH3` until Dec 19), public and open source under the MIT licence since Dec 19; audio in the public repo `silvematt/academy-music-cdn`
- [x] Tracks: 60 songs from nine HoliznaCC0 albums (CC0 1.0); September removed (Dec 16)
- [x] Minimum iOS: iOS 17 (my iPhone 17 runs iOS 27.0.1)
- [x] Search: not now; the tabs are Library and Lab
