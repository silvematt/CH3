# Project brief: music streaming player

Dec 15, 2026 · @Mattia Silvestro

## How to use this brief

Give this brief to Claude Code at the start of every session: export it as Markdown and save it as `CLAUDE.md` in the project root, so each session reads it automatically. In this brief, "I" is the student developer and "you" is Claude Code.

First prompt for a new session:

```text
Read CLAUDE.md. Don't write code yet. Summarise the plan in 10 lines, list anything unclear, and propose today's steps from the day-by-day plan. Wait for my OK before creating or changing files.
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
- Use Apple frameworks only, no third-party packages: SwiftUI, Observation, AVFoundation, MediaPlayer, Network, Swift Charts.
- Ask me before you refactor working code or change the architecture.
- After each step, tell me what to test on the device and what I should see.
- When I ask "why", answer before you continue.
- Keep `LEARNING_LOG.md` up to date: after each step, add 2 or 3 lines on what I learned and any measurements.
- Spotify and Apple Music are inspiration only. Don't use Spotify's name, logo, brand green or any of its assets in the app.

## What we're building

The app has three screens, matching the Challenge Response collage. The collage shows a Tiziano Ferro song only as a visual example. The real app streams royalty-free tracks that I host myself.

| Screen | What it shows | Inspired by |
| --- | --- | --- |
| Library + mini-player | Track list with artwork, title, artist. A mini-player stays above the tab bar on every screen: artwork, title, play/pause, and a thin line under it showing played and buffered audio. Tapping it opens Now Playing. | Spotify library and player bar, Apple Music mini-player |
| Now Playing | Large artwork, title, artist, a quality badge with the live bitrate, a scrubber with three layers (played, buffered, not loaded), playback controls, a status line such as "Buffered 24 s ahead · Wi-Fi" | Spotify controls and progress bar, Apple Music quality badge |
| Playback Lab | Live metrics: time to first sound, stalls, current bitrate, measured bandwidth, buffered seconds, data used. A bitrate-over-time chart, the network type, a quality picker (Auto, Low, Normal, High) and a Data Saver switch | New: my learning goal, plus Spotify's quality and Data Saver settings |

**Must have by Dec 21**

- Stream HLS audio from my hosted files with `AVPlayer`, with adaptive bitrate across 3 quality levels.
- Now Playing with the buffered scrubber, play/pause, seek, next and previous.
- Library list and mini-player.
- Background playback, plus Lock Screen and Control Center controls.
- Playback Lab showing startup time, stalls, bitrate and buffered seconds.
- Runs on my iPhone and ships on External TestFlight.

**Should have**

- Quality picker and Data Saver, which caps bitrate on mobile data.
- Preloading the next track so skipping is instant.
- Handling phone-call interruptions and headphones being disconnected.
- VoiceOver labels and Dynamic Type.

**Could have**

- Downloading one track for offline playback.
- Exporting a Lab session as CSV.
- Shuffle, repeat and search.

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
| Accent | `#FFA24C` | Learning-goal parts only: quality badge, buffer label, Lab chart, Data Saver switch |

- Use the system font (SF Pro) and SF Symbols for every icon.
- Borrow these patterns: a bottom mini-player that persists across tabs, a full-screen Now Playing with large artwork and a chevron to dismiss, pill-shaped filter chips, and big round play/pause.
- Don't copy: Spotify's logo, brand green, app icon or typeface.
- Make touch targets at least 44 pt, and give every icon-only button an accessibility label.

## Audio content and hosting

The app streams 5 to 8 royalty-free tracks that I host as static HLS files on GitHub Pages. There's no server code: HLS is just a playlist file plus small audio segments, and the player does the clever work.

1. **Choose tracks I'm allowed to use:** CC0, CC BY (with credit), or a royalty-free license. Store each license and credit in `tracks.json`, and show the credits on an About screen.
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
- Export each track's artwork as a 600 × 600 JPEG.

3. **Publish to a separate GitHub repo with Pages enabled**, for example `music-cdn`:

```text
music-cdn/
  tracks.json
  artwork/<id>.jpg
  hls/<id>/master.m3u8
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
    "durationSeconds": 228,
    "artworkURL": "https://<user>.github.io/music-cdn/artwork/track-id.jpg",
    "streamURL": "https://<user>.github.io/music-cdn/hls/track-id/master.m3u8",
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
Services   : TrackCatalog -> PlayerEngine -> PlaybackMetrics | NetworkMonitor (sets bitrate cap)
             AudioSessionController (calls, headphones) | NowPlayingController (Lock Screen)
Frameworks : GitHub Pages (tracks.json + HLS) | AVFoundation | MediaPlayer | Network
```

Lines tie each part to the layer above or below it. Arrows show one service handing data to another. `NetworkMonitor` gives `PlayerEngine` its bitrate cap through `QualityPolicy`.

| Component | Kind | Responsibility |
| --- | --- | --- |
| `Track` | `struct`, `Codable` | One entry from `tracks.json` |
| `TrackCatalog` | `@Observable` class | Downloads and decodes `tracks.json`; exposes `tracks` |
| `PlayerEngine` | `@MainActor @Observable` class | Owns the `AVQueuePlayer`; play, pause, seek, next, previous; publishes current track, isPlaying, elapsed, duration, buffered-until, isBuffering, current bitrate |
| `PlaybackMetrics` | `@Observable` class | Startup time, stalls, bitrate samples, bytes, measured bandwidth |
| `NetworkMonitor` | `@Observable` class | `NWPathMonitor`: interface type, `isExpensive`, `isConstrained` |
| `QualityPolicy` | `struct` | Turns the quality setting, Data Saver and network into a peak bitrate |
| `NowPlayingController` | class | `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` |
| `AudioSessionController` | class | `.playback` category, interruptions, route changes |

```text
StreamLab/
  App/StreamLabApp.swift            // creates the services, passes them with .environment
  Models/Track.swift
  Services/TrackCatalog.swift
  Services/PlayerEngine.swift
  Services/PlaybackMetrics.swift
  Services/NetworkMonitor.swift
  Services/QualityPolicy.swift
  Services/NowPlayingController.swift
  Services/AudioSessionController.swift
  Views/Library/LibraryView.swift
  Views/Library/MiniPlayerView.swift
  Views/NowPlaying/NowPlayingView.swift
  Views/NowPlaying/BufferedScrubber.swift
  Views/Lab/PlaybackLabView.swift
  Views/Lab/BitrateChart.swift
  Views/About/AboutView.swift       // music credits
scripts/make_hls.sh
LEARNING_LOG.md
```

- iOS 17 is the minimum, for the Observation framework and Swift Charts.
- Create the services once in `StreamLabApp` and pass them to views with `.environment(...)`. Views read state and call methods; they never touch `AVPlayer` directly.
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
- Startup time = from the tap (`ContinuousClock.now`) to the first switch to `.playing`. Also record the access log's `startupTime` and compare the two.
- Current quality comes from the access log's `indicatedBitrate`. Measured network speed is `observedBitrate`.

**Tuning controls**

- `item.preferredForwardBufferDuration`: how many seconds to buffer ahead. `0` lets the system decide. Try 5, 15 and 30 s in the Lab.
- `item.preferredPeakBitRate`: caps quality for the quality picker. Set each cap just above the matching variant's `BANDWIDTH` value in `master.m3u8`. With ffmpeg 6.1 the script lists the variants at 70,400, 140,800 and 281,600, so Low = 80,000 and Normal = 160,000. Auto and High mean no cap (`0`).
- `item.preferredPeakBitRateForExpensiveNetworks`: applies only on mobile data or a hotspot. Use it for Data Saver.

**Seeking and errors**

- Seek with `seek(to:toleranceBefore:toleranceAfter:)`. While the user drags the scrubber, ignore updates from the time observer.
- When `item.status` is `.failed`, or the item fails to play to the end, show a retry button instead of a frozen screen.

## Background audio, Lock Screen and interruptions

Music has to keep playing with the screen locked, show up on the Lock Screen, and behave politely when a call comes in.

- **Capability:** turn on Background Modes › "Audio, AirPlay, and Picture in Picture" (`UIBackgroundModes` = `audio`).
- **Audio session:** call `AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, policy: .longFormAudio)`, then `setActive(true)` before the first play.
- **Now Playing info:** set title, artist, artwork (`MPMediaItemArtwork`), duration, elapsed time and playback rate on `MPNowPlayingInfoCenter.default()`. Update it when the track changes, on play/pause and after a seek, not on every tick.
- **Remote commands:** handle play, pause, toggle play/pause, next track, previous track and change playback position on `MPRemoteCommandCenter.shared()`.
- **Interruptions:** on `AVAudioSession.interruptionNotification`, pause when it begins. When it ends, resume only if the options include `.shouldResume`.
- **Route changes:** on `AVAudioSession.routeChangeNotification` with reason `.oldDeviceUnavailable` (headphones unplugged, AirPods taken out), pause.

Test on the device: lock the phone, use Control Center, trigger Siri or a call, and disconnect AirPods mid-song.

## Playback Lab: metrics and experiments

The Lab turns the learning goal into numbers: I change one thing, measure on a slow network, and record the before and after. Those numbers go on the Bento slide.

| Metric | How to measure it | Shown as |
| --- | --- | --- |
| Time to first sound | Own timer from tap to `.playing`; also the access log's `startupTime` | Seconds, one decimal |
| Stalls | Count of `playbackStalledNotification`; also the access log's `numberOfStalls` | Count |
| Current bitrate | Access log `indicatedBitrate` | kbps |
| Network speed | Access log `observedBitrate` | Mbps |
| Buffered ahead | `loadedTimeRanges` | Seconds |
| Data used | Sum of `numberOfBytesTransferred` across access log events | MB |
| Bitrate over time | Sample `indicatedBitrate` every 2 s | Swift Charts step line |
| Network | `NWPathMonitor`: interface, `isExpensive`, `isConstrained` | Wi-Fi or mobile, Low Data Mode |

**Simulating bad networks:** on the iPhone, turn on Developer Mode, then go to Settings › Developer › Network Link Conditioner and pick a profile such as 3G, Edge or Very Bad Network. Run each experiment 3 times on the same profile and record the median.

**Experiments, in priority order:**

1. One fixed quality level (point the player at `high/index.m3u8`) versus adaptive (`master.m3u8`) on 3G: stalls and startup time.
2. Segment length 2 s, 6 s and 10 s: startup time.
3. Forward buffer 5 s, 15 s and 30 s: stalls and data used.
4. Next-track preloading on and off: time from tapping next to hearing sound.
5. Data Saver on and off on mobile data: MB used per minute.

Log every run in `LEARNING_LOG.md` in this format:

```markdown
## 2026-12-18 · Experiment 1: fixed vs adaptive quality
Profile: 3G · Track: track-id · 3 runs, median shown
| Setup | Startup (s) | Stalls | Data (MB) |
| --- | --- | --- | --- |
| Fixed 256 kbps | | | |
| Adaptive | | | |
What I learned: …
```

## Day-by-day plan

The plan gets sound playing on the iPhone today and submits a first TestFlight build by Wednesday, because the first External build has to pass Apple's Beta App Review and the review time varies.

**Tue Dec 15 · Setup and first sound**

- [ ] Xcode project: SwiftUI, iOS 17 minimum, bundle ID, signing with the Academy team, runs on my iPhone
- [ ] App record in App Store Connect
- [ ] Encode one track with `make_hls.sh`, publish it on GitHub Pages, play it with `AVPlayer` on the device

**Wed Dec 16 · Engine and Now Playing**

- [ ] `PlayerEngine` with observations; Now Playing with the buffered scrubber, play/pause, seek
- [ ] Audio session and background playback
- [ ] Upload the first build and submit it for External TestFlight review, even if it's rough

**Thu Dec 17 · Library and queue**

- [ ] Encode all tracks; write and host `tracks.json`
- [ ] Library view, mini-player, next and previous, next-track preloading
- [ ] Lock Screen controls, remote commands, interruptions, route changes

**Fri Dec 18 · Playback Lab**

- [ ] `PlaybackMetrics` and `NetworkMonitor`
- [ ] Lab screen with the bitrate chart
- [ ] Quality picker and Data Saver

**Sat Dec 19 – Sun Dec 20 · Experiments and polish**

- [ ] Run experiments 1 to 3 at least; fill in `LEARNING_LOG.md`
- [ ] VoiceOver labels, Dynamic Type, error and retry states, About screen with credits

**Mon Dec 21 · Ship**

- [ ] Final build on External TestFlight; check that the public link installs the app
- [ ] Screenshots, QR code and before/after numbers for the Bento slide; submit

**Tue Dec 22 · Present**

- [ ] Rehearse a 1-minute live demo on the Network Link Conditioner's 3G profile: watch the buffer, the quality drop and recovery

## External TestFlight checklist

External testers can install only after Apple's Beta App Review approves a build, so submit early and keep the app working end to end.

- [ ] Bundle ID registered and app record created in App Store Connect under the Academy team
- [ ] Version `1.0`; increase the build number on every upload
- [ ] `ITSAppUsesNonExemptEncryption` set to `NO` in Info.plist (the app only uses standard HTTPS), so uploads skip the export-compliance question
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

## Open questions to settle on day one

Claude Code should ask me these before creating the project.

- [ ] App name and bundle ID (working title: StreamLab)
- [ ] Which Apple Developer team to sign with
- [ ] GitHub username and repo name for hosting the audio
- [ ] Which 5 to 8 royalty-free tracks, and their licenses
- [ ] Minimum iOS version: iOS 17 is proposed; confirm what my test iPhone runs
- [ ] Is search in scope, or are the tabs just Library and Lab?
