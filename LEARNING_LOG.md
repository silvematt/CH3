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
- Airplane mode mid-song: playback continues until "Buffered ahead" reaches 0, then stalls ("Waiting · Buffering"). When the network comes back, AVPlayer resumes by itself, because `automaticallyWaitsToMinimizeStalling` keeps it retrying. In an earlier try it seemed to need pause and play: probably Wi-Fi was still reconnecting, or the network dropped before the song had started. To be tested.

## 2026-12-15 · Now Playing and the buffered scrubber

- The scrubber draws three layers: not loaded, buffered (every range in `loadedTimeRanges`) and played. Drawing every range, not only the one ahead, shows the gap after seeking past the downloaded part: the player fetches only the segment you jump to.
- Seeking uses `seek(to:toleranceBefore:toleranceAfter:)` with zero tolerance, which is cheap for audio because each ~23 ms AAC frame decodes on its own. While the finger is down the view ignores the time observer, and the engine ignores it until the seek completes, so the knob never jumps back.
- Before the playlist loads, the player's duration is unknown, so the screen uses the length from the track info (2:29) instead of showing 0:00.

## 2026-12-15 · Concept: how much to buffer ahead

- A big buffer costs no extra data on songs I finish: I'd download every second anyway. It only wastes data on skips: waste ≈ skip rate × seconds buffered ahead at the skip × bitrate. At 256 kbps (about 32 KB/s), skipping "September" after 10 s wastes about 4.4 MB with the whole song buffered, and about 1 MB with a 30 s buffer. A 2014 analysis of Spotify data (Paul Lamere) found about a quarter of songs skipped in the first 5 s and nearly half before the end.
- Big buffer: survives signal loss, and saves battery on mobile data (one burst, then the radio sleeps), but wastes data on skips and locks in the quality chosen early. Small buffer: wastes little and follows the current network, but stalls when the signal is gone longer than the buffer, and wakes the radio more often.
- Smart approach: don't pick one number. Start small (skips happen early) and grow to the whole song once I've listened about 30 s; buffer generously on Wi-Fi and on unstable connections; save data by lowering quality (Data Saver), not the buffer; never download the same audio twice (cache).
- Spotify doesn't publish its buffer rules. Checked public clues: in 2010 only 8.8% of played data came from Spotify's servers (the rest from the local cache and other users); its engineers' 2010 talk slides say "towards end of a track, prefetch next one"; quality can be set separately for Wi-Fi and mobile data, from about 24 to 320 kbit/s. Likely approach: keep what's downloaded, and save data through quality.
- In AVFoundation the control is `item.preferredForwardBufferDuration`. Apple calls it the "preferred" duration and doesn't say how strictly the player follows it. With 0 (system decides) AVPlayer downloaded the whole song on Wi-Fi; still to measure on mobile data.

## 2026-12-15 · Evidence for the adaptive buffer

- I checked every claim against its source and recorded each one in CLAUDE.md, "Evidence" (E1 to E7). Key numbers: 35% of Spotify plays end in the first 30 s, and a play that gets past 30 s is finished 79% of the time, against 51% overall (Lamere 2014; confirmed by Spotify researchers in 2020). YouTube's aggressive buffering wasted 25–39% of downloaded data (IMC 2011). On 3G the radio stays powered for about 12.5 s after each download, and that tail was nearly 60% of the energy of a typical transfer (IMC 2009).
- Rules v1, from that evidence: 20 s ahead for the first 30 s, then the rest of the song; the rest of the song right away after a stall; same rules on mobile data; Data Saver lowers quality, not the buffer.
- My model (`scripts/waste_model.swift`) predicts wasted audio per play: whole song at once 84 s (40% of downloads), fixed 30 s 14 s (10%), adaptive 19 s (13%). Experiment 3 will check this against real measurements.
- Correction: my first notes said Spotify's 2010 paper describes next-track prefetching; the paper itself is no longer online, and the claim comes from its engineers' talk slides.

## 2026-12-15 · Quality badge and the access log

- Each player item keeps an access log: a list of events, one per stretch at one quality level. Each event has `indicatedBitrate` (the level's advertised bitrate), `observedBitrate` (the download speed the player measured) and `numberOfBytesTransferred`. A notification marks each new event, but the current event's numbers grow without one, so the engine re-reads the log about once a second while playing.
- iOS 27 deprecates the old `accessLog()`. Apple's header says it "may temporarily block the calling thread" and strongly recommends keeping it off the main thread. iOS 27's `await item.accessLog` doesn't block; on iOS 17–26 the old call runs on a background thread.
- The badge snaps the advertised bitrate to our levels (64, 128, 256 kbps), because the playlist advertises measured values like 63,646 bits/s.

## 2026-12-15 · A cache I didn't write

- Proven: with Network Link Conditioner at 100% Loss, Safari loaded nothing, but the app still played "September". The audio came from storage on the phone, not the network.
- Proven: the app's own web cache (`Library/Caches/<bundle id>/Cache.db`, copied off the iPhone with `xcrun devicectl device copy from`) held only the cover-image request, which got a 404. No playlists, no segments. So the copy lives outside our app, in the iOS media system that downloads HLS for `AVPlayer`.
- Not proven: why it stopped. Later the conditioner did slow playback down again. That fits GitHub Pages' `cache-control: max-age=600` (files may be kept for 10 minutes), but I didn't test it. Lesson: every experiment run must start cold, or it measures the cache instead of the network. My earlier "3G and Edge feel like Wi-Fi" runs were probably cache runs.

## 2026-12-16 · Screen awake and the audio session off the main thread

- `UIApplication.shared.isIdleTimerDisabled = true` keeps the screen on while the app is open. Apple: "Most apps should let the system turn off the screen when the idle timer elapses. This includes audio apps." So only debug builds use it, to watch test runs; music with the screen off is background playback's job.
- Xcode warned that `setActive(true)` "can lead to UI unresponsiveness if called on the main thread". Apple's header: activation "is a synchronous (blocking) operation". iOS 27 adds `activate(options:)`, which doesn't block; older iOS runs the old call on a background thread. `play()` now waits for the session, and a pause cancels a play still waiting.

## 2026-12-16 · Adaptive buffer, version 1

- `BufferPolicy` is a plain function: seconds listened and stalls in, buffer target out. 20 s ahead for the first 30 s of listening, then the whole song; after a stall, the whole song at once. The engine counts real listening time (a seek doesn't count, because the skip data in E1 is about listening) and sets `preferredForwardBufferDuration` on the item before it starts loading, and again whenever the answer changes.
- On the iPhone over Wi-Fi the player now keeps about 20 s ahead at the start, instead of downloading the whole song in the first seconds, and switches to the whole song at 0:30. Checked by eye, not measured yet: Experiment 3 measures data used and stalls.

## 2026-12-16 · Background playback

- iOS suspends an app soon after it leaves the screen, and a suspended app can't play. `UIBackgroundModes` = `audio` in the Info.plist tells iOS the app plays audio the user hears, so it keeps running while it plays; the `.playback` session category is the other half. Xcode's + Capability › Background Modes › Audio writes the key into a small `Info.plist` and excludes that file from the app's resources (the project's synchronized folder would otherwise copy it in as well).
- On the iPhone: music keeps playing with the screen locked and from the Home Screen. The Lock Screen doesn't show the song yet; that needs `MPNowPlayingInfoCenter`.

## 2026-12-16 · Screen awake in every build, only while the app is on screen

- Decision change: the screen now stays on in release builds too, but only while the app is on screen. SwiftUI's `scenePhase` says when the app is `.active`; the idle timer is disabled then and re-enabled for any other phase, so in the background the phone sleeps and the music goes on. A conscious trade-off against Apple's advice for audio apps (battery), so a demo or test can be watched hands-free.
- Switched off explicitly because Apple's page doesn't say what happens to `isIdleTimerDisabled` when an app leaves the screen. My earlier comment claimed iOS handles it; that was unverified, so it's gone.

## 2026-12-16 · Launch screen and intro

- The launch screen is a still picture iOS shows before any app code runs (Info.plist › `UILaunchScreen`: a colour and an image); it can't animate. Ours was empty, so it was white in light mode, then the dark app appeared: Apple calls that "an unpleasant flash" (E8). It's now `#121212` with the icon's mark, drawn by `scripts/make_launch_image.swift` from the same numbers (`IconMark.swift`, measured from the icon's pixels) as the SwiftUI intro, so the hand-over can't be seen.
- First version started the animation as soon as the view existed: a simulator screen recording showed it played out unseen behind iOS's launch picture. Starting it when `scenePhase` becomes `.active` fixed it. Measured in the recording: iOS's zoom ~0.3 s, then our intro 0.7 s (bars 0.4 s, hold 0.1 s, fade 0.2 s), tap to usable app ~1.0 s, mark steady within 1 pt at the hand-over. Under Nielsen's 1-second limit (E9). Reduce Motion: only the fade.
- On the iPhone it felt good but too quick. Now the bars fill to the very end, one after the other (buffered 0.45 s, then played 0.45 s), plus the hold and fade: 1.2 s in total, a conscious choice slightly past the 1-second limit.

## 2026-12-16 · The library: 61 songs

- Nine HoliznaCC0 albums from Free Music Archive, each page saying "licensed under: CC0 1.0 Universal" (checked one by one). The files' tags were thin (artist "Holizna", most titles missing), so titles come from the file names and the album pages are the licence source. `tracks.csv` holds artist, album, licence and source page for every song.
- `build_library.swift` encoded 60 songs into 3 quality levels in 1 min 30 s on the Mac. The site is 539 MB of the 1 GB Pages limit (147 minutes, about 3.7 MB per minute), 4,750 files under `hls/`; every `master.m3u8` lists 3 variants with `BANDWIDTH` and `CODECS`. Peaks vary by song: up to 84 / 154 / 299 kbps against September's 73 / 141 / 278, so experiments keep one fixed song.
- Covers: the albums' own artwork, one file per album, so 61 songs need 10 cover files instead of 61. On a phone scrolling the Library, the 18 Music Box songs cost one cover download, not 18.

## 2026-12-16 · TrackCatalog and the first Library

- `TrackCatalog` downloads `tracks.json` with `URLSession` and decodes it with `JSONDecoder` into the same `Track` struct. It's created with the app, so the download starts during iOS's launch zoom and the intro, not when a screen appears. Standard HTTP caching does the "check for new songs": Pages allows reuse for 10 minutes, then iOS revalidates and gets a "304 Not Modified" when nothing changed.
- The last good list is saved in Application Support (not Caches, which iOS may empty), about 30 KB for 61 songs. Later launches show it before the first frame and refresh in the background; offline, the saved list stays. Pull to refresh checks at once.
- The Library is now the first screen: covers, title, artist, length; a tap plays the song and opens Now Playing full screen, with a chevron to close it. The footer shows the list's download time and when the intro ended, to see whether the intro hid the wait. Checked in the simulator (first launch: list downloaded and saved; relaunch: saved list); device numbers to come.

## 2026-12-16 · Play/pause in the list, and September removed

- A `List` row with the default button style acts as one button, so a second button inside it never gets its own tap. The row is now two `.plain` buttons: open Now Playing, and play/pause for the loaded song.
- September (OceanKing) is out of the library: a `#` in `tracks.csv` leaves it out, the script dropped its cover, and its audio folder was deleted by hand. The library is now 60 songs from one artist under one licence (CC0 1.0), 531 MB. The files stay in the public repo's git history.
- September's peaks (73 / 141 / 278 kbps) were what the Lab profiles were tuned to. Music Box 9 matches them best (72.8 / 140.8 / 281.7), so it's the experiment song now, with Toy Box as a second song for cold runs.
- Bug found on the iPhone: after September was removed, it stayed in the list across relaunches (its cover and audio gave errors). GitHub Pages sends `cache-control: max-age=600`, so iOS reused its copy of `tracks.json` for 10 minutes without asking. Fix: `TrackCatalog` now asks GitHub every time, sending the saved list's ETag in `If-None-Match`. Measured from the Mac: with the current ETag GitHub answers 304 with 0 bytes; without one, 200 with 28,778 bytes. So checking at every launch costs almost nothing, and a removed song disappears at the next launch or pull to refresh (checked in the simulator: 61 → 60 songs on the first launch, then 304 and no rewrite).
- Tested on the iPhone with the app left open: Childs Play taken out of `tracks.json` and pushed; once Pages had rebuilt (about a minute), pull to refresh removed it from the list at once. Putting it back made it reappear the same way. Audio stayed on the CDN throughout, so only the 29 KB catalog changed.

## 2026-12-16 · Next, previous and auto-advance

- Tapping a song hands `PlayerEngine` a copy of the Library's list plus the tapped position; next and previous move through that copy, so a refresh mid-song doesn't reorder what I'm listening through.
- `AVQueuePlayer` drops a finished song by default (`actionAtItemEnd = .advance`) and is left with nothing. Set to `.pause`, it stays on the song, and `didPlayToEndTimeNotification` starts the next one from our list. Next-track preloading (Milestone 4) will change this again.
- Previous restarts the song after 3 s and goes back a song before that: a common player convention, and the 3 s is my choice, not a measurement. `failedToPlayToEndTimeNotification` now shows the retry message too.
- Closing Now Playing after skipping brought me back to where I had started in the list. Now the Library scrolls the playing song to the middle (`ScrollViewReader.scrollTo(id, anchor: .center)`) as Now Playing closes, and only if the song changed there; it never scrolls by itself while the list is on screen. Checked on the iPhone: no visible jump.

## 2026-12-16 · Swipe down to close Now Playing

- A `DragGesture` on the whole screen moves Now Playing with the finger; `.presentationBackground(.clear)` lets the Library show through above it (checked in the simulator with the screen held 300 pt down). The scrubber keeps its own drag, because a gesture on a child view wins over one on its parent.
- It closes past 250 pt of drag or a flick that would carry 400 pt; otherwise it springs back. Tuned on the iPhone: 150 pt of drag closed too easily, so 250; the flick went up to 600, then back to 400 after trying it. Then both to 200 (Dec 17), so a shorter drag or a lighter flick closes it. VoiceOver's escape gesture closes it too.

## 2026-12-16 · Mini-player

- The mini-player sits in the Library's bottom `safeAreaInset`, not on top of the list, so the list stops above it and the last songs stay reachable. Its strip needs a solid background, or rows show through around the bar and under the home indicator (seen in the simulator).
- Its 2 pt line uses the scrubber's colours: white played, grey downloaded ahead, dark not loaded. In the simulator, with ITS A TRAP loaded but paused, the grey part reached about a third of the song: the 20 s start buffer of a 71 s song.
- Decided: tapping a new song in the Library only plays it, so picking songs never leaves the list. Now Playing opens from the mini-player, or from a second tap on the loaded song (playing or paused; that tap leaves playback alone).

## 2026-12-17 · Orange title for the playing song

- The loaded song's title is orange like its outline. Checked contrast with the WCAG formula: #FFA24C on #121212 is about 9.4 : 1, above the 4.5 : 1 minimum for normal text.

## 2026-12-17 · Artwork cache with fingerprinted cover addresses

- `ArtworkCache` looks in memory (covers decoded at the size shown), then the phone's disk, then the network, with one download per file. Measured on the After Dark cover: 72 KB file, 1,440,000 bytes decoded at 600 px, 82,944 bytes as a 144 px row thumbnail (17× less); ImageIO doesn't upscale past 600 px.
- `build_library.swift` adds `?v=<8 hex digits of the SHA-256>` to each cover address; two runs give a byte-identical `tracks.json`, and Pages serves the `?v=` address byte-identical to the plain one. So a cover address always means one picture, and the app never asks GitHub whether a cover changed.
- Simulator, fresh install: the first launch downloaded 5 covers (350 KB), the albums of rows 0 to 20 (the first screen plus 10 rows ahead); the relaunch showed every cover 2.3 s after opening without rewriting any file. A fake old cover in the folder was deleted at the next launch.
- Surprise from the docs: on iOS 27 `AsyncImage` already caches downloaded files by the HTTP rules, which I didn't know when I first explained the cache (now E10).
- Without a limit, saved covers would only grow: every cover ever scrolled past stays, about 680 MB for 10,000 albums at our 68 KB average. `CoverDiskStore` (an actor, so a clean-up never deletes a file being written) now keeps them under 50 MB, about 700 covers, deleting the least recently used first; a read marks a cover as used. Tested with a temporary 200 KB limit: 5 covers (350 KB) were cut to the 3 newest (195,140 bytes), and the 2 downloaded first were deleted.

## 2026-12-17 · Waveform instead of speaker and pause in the song list

- The playing row lost its pause button (play/pause lives in the mini-player and Now Playing) and its speaker icon, which looked like a mute button. It now shows the SF Symbol `waveform` in orange with `.symbolEffect(.variableColor.iterative.reversing)`: its bars light up in turn while the song plays and hold still while paused or loading, or when Reduce Motion is on. Checked in the simulator: four screenshots 0.25 s apart show the bright bars moving across.
- The row is a single button again, and VoiceOver reads "Playing", "Paused" or "Loading" as its value.
- A symbol animation that's switched off (`isActive: false`) finishes its current round before stopping, so pausing looked late. First fix: two separate icons, animated while playing and still otherwise, swapped at once. Checked with a temporary build that switched every 1.5 s and labelled each frame: in all 14 "paused" screenshots out of 30 the icon was fully lit and still (same brightness, 38.7), already in the first frame after each switch; in the "playing" ones it varied (25.7 to 38.5).
- Then a fade-in for the still icon on pause. A transition on the swapped icon never ran: video of the simulator, frame by frame, showed the icon going from mid-animation (23.4) to fully lit (36.2) in one frame, both inside a `Group` and a `ZStack`. What works: the still icon always stays underneath and only its opacity animates (0.25 s, easeOut), while the moving bars sit on top only while playing. Measured: the bars vanish (16.0, background only), then the still icon rises 22.2 → 36.1 over about 0.25 s.
- Lesson: a simulator video only stores a frame when the screen changes, so the frame timestamps themselves show when an animation ends.

## 2026-12-17 · Intro follows the re-centred icon

- The new icon moved only the play triangle, exactly 42 pixels left on the 1024 grid: shifted back by 42, it matches the old one with 0 differing pixels, and nothing else changed (0 pixels). Its box centre (539.5) and centre of mass (484.4) average to 512, the bar's centre: optical centring.
- `IconMark.triangle()` moved by 42 units, and the launch image was regenerated (32 px at 3×, the expected 31.5). Fit against the new icon: 265 of 102,567 orange pixels disagree (0.26%), exactly the old fit against the old icon, so the rest is the soft edge.
- Caught in the simulator: after reinstalling over the old app, iOS still showed its cached old launch screen (triangle 70.2 units right of the bar's centre) before the new intro (28.1), a visible jump. A fresh install showed 28.1 for both. iOS keeps a saved picture of the launch screen, so after changing it, delete the app before testing.

## 2026-12-18 · Tap-to-sound timer

- Decided: the stopwatch (`ContinuousClock`) starts inside the tap's own call and stops at the player's first real switch to `.playing`, timestamped in the KVO callback so the hop to the main actor isn't counted. Shown in whole milliseconds as a third orange line in Now Playing's stats. Timed: Library taps, next, previous; not a resume or a song that starts by itself. The player's own `startupTime` ("until the player item is ready to play") isn't shown.
- Checked in the simulator with the player muted, 5 scripted cases: tap 1,078 ms; next while playing 826 ms; next twice 0.3 s apart 1,120 ms, counted from the second tap; pause before sound and resume: no number; song ends and the next starts by itself: no number.
- Bug found by that test: when a new song replaces one that's playing, AVPlayer reports "playing" again, unchanged (playing → playing), before waiting with "no item to play" and starting the new song. The first version stopped there: 0.56 ms. Asking KVO for the old value didn't help, because it arrives empty for this property; comparing with the last state the engine stored does.
- A plain `Text` formats numbers for the phone's region: "1.078 ms" in the simulator. `Text(verbatim:)` shows "1078 ms".

## 2026-12-18 · Hidden 3D record sleeve (side quest)

- A double tap on Now Playing's cover (`onTapGesture(count: 2)`; five taps at first, changed to two after trying it) swaps it for a RealityKit `RealityView`: a box 31.4 cm square and 4 mm thick, with one material per face (Apple's order for a split box: front +Z, top, back −Z, bottom, right, left). Dragging turns it around the screen's own axes, half a turn per 200 pt. A ✕ (44 pt target) closes it. RealityKit, because Apple marks SceneKit deprecated since iOS 26; `RealityView` needs iOS 18, so on iOS 17 the taps do nothing.
- None of the nine album downloads holds a picture, so the back is a SwiftUI view rendered with `ImageRenderer` at 1024 px: album, artist, numbered track list (two columns above 9 songs), licence and credit. `tracks.json` gained each song's album, from `tracks.csv`; `Track.album` is optional, so lists saved before still load.
- Simulator: both pictures ready in 26 ms; front and back read the right way round.
- After my first try on the iPhone: the turning felt "like thin air", because the sleeve stopped dead when the finger lifted. Now it has a speed: it keeps the finger's speed and slows with a scroll view's friction, Apple's `UIScrollView.DecelerationRate.normal` (0.998 kept per millisecond, E12), which is 2.002 per second, 13.5% of the speed left after 1 s. A finger on it catches it. Each frame (`SceneEvents.Update`) it turns by exactly the angle friction allows in that time, so 60 Hz and 120 Hz screens agree.
- Checked in the simulator: the app's flick turned 6.2832 rad, exactly one turn, and stopped face front after 3.2 s; a test flick at 1000 pt/s should travel 7.846 rad (speed ÷ friction) and travelled 7.8462.
- Opening, made more dramatic: the cover lifts with a glow in its own colours (a blurred copy of it), settles to the sleeve's size, hands over, and the sleeve spins once. RealityKit needs 200–350 ms to start the first time in a session (80 ms the second), so the sleeve is built hidden while the lifted cover holds still: a pause where nothing moves can't stutter.
- At rest the sleeve fills 0.88 of the square (measured 786 of 892 px), as the camera distance is calculated for. My first note here said "three quarters": I had measured against the screen's width, but the cover's square is narrower than the screen when height runs short.
- After trying it: a new song now closes the sleeve (`onChange(of: track.id)`), even within the same album, and the new cover comes back flat. A skip during the opening cancels it, so the sleeve can't appear after the song changed. Checked in the simulator: skip while open, skip 0.1 s into the opening, and a song playing to its end all left the flat cover of the new song. Pinch to zoom and two-finger move were tried the same day and removed: I preferred the sleeve that only spins.

## 2026-12-18 · Lock Screen, Control Center and headphones

- On iPhone, Spotify's "notification player" is the system Now Playing panel: the Lock Screen, Control Center and the buttons on headphones and accessories. `MPNowPlayingInfoCenter` shows what's playing (title, artist, album, cover, length, position, rate); `MPRemoteCommandCenter` sends the buttons back, and each one calls the same `PlayerEngine` method as the app's own button. `NowPlayingController` watches the engine with Observation and tells the system only when something changes: the system moves the Lock Screen clock on by itself from the rate, so the position is sent again only when it's more than 1 s off (a seek). The rate is 1 only while sound comes out, so the clock also stops while buffering.
- Calls and headphones (`AudioSessionController`): `AVPlayer` pauses by itself when a call begins, and "should resume" after it is only Apple's hint, so the engine now remembers the listener's last request (play or pause) and resumes only if both agree. Headphones or AirPods coming out pause the music, as Apple's guidelines ask. The headphones notification arrives on a background thread, and Apple doesn't say which thread runs the Lock Screen buttons or asks for the cover, so all of them first hop to the main thread: Swift 6 stops the app if main-thread code runs on another thread.
- Simulator, muted, with fake call and headphone notifications: steady playing sent nothing for 3 s; a seek, a pause and a resume each sent the new position; a call while playing resumed after it; a call after a pause stayed paused; headphones out paused; on the list's last song the next button turned off. It also showed a flaw: on a skip, the first message carried the old song's position and length for a moment (Music Box 6 "at 32.5 s of 87.9"), and the app's own scrubber had the same flash. The engine now sets the new song to 0 s at the tap.

## 2026-12-18 · Smart prefetching, second version: a waiting player per song on screen

- Research: downloaded audio stays inside the player that downloaded it. Apple's engineer: "As long as the AVPlayerItem remains as the active item on the AVPlayer, it should retain its buffers." Apple's other tools don't fit: a custom loader can't serve HLS segments, and offline downloads (`AVAssetDownloadTask`) are either delayed by the system or show a Live Activity. TikTok prefetches the first chunk of the next five videos whatever the network; Dashlet (NSDI 2023) shows that wastes data and hurts most on slow networks, so I decided to prefetch only on a good connection (E13 to E15).
- Offline test (simulator, a small server on the Mac switched off before the tap): the waiting player played its own song after 37 ms, up to 11.9 s; a new player given the kept asset (the first attempt's way) never played. Asked for 5 s, every player took two 6 s segments. 12 and 24 waiting players at once: all ready, +14 MB and +20 MB, no failures.
- Built: `Prefetcher` gives each row on screen a paused, muted `AVQueuePlayer`; `PlayerEngine` switches to that player on a tap and moves its observations over, ignoring late reports from the old player. Whole app in the simulator (GitHub, Mac Wi-Fi): 12 rows ready, 1,277 KB; first song alone 1,132 ms to ready, the others 589 to 907 ms (3 at a time); tap to sound 59 to 106 ms prefetched against 653 ms not prefetched; with the server off, prefetched songs started in 27 to 50 ms and played to 11.9 s. Next, seek, pause and resume work after a switch.
- Surprise: once songs had played on a fast network, new prefetches came at the highest quality (415 KB a song instead of 106 KB): `AVPlayer` starts higher once it knows the network is fast. Capping the waiting players' quality would keep prefetching cheap; to decide.
- Grey-part bug on the iPhone: a prefetched song played offline went past the grey part of the scrubber. The simulator didn't show it. Fix: the engine re-reads the loaded part on every 0.25 s tick, not only when the player reports a change, and ignores late reports from the song before. Checked on the iPhone: fixed.

## 2026-12-18 · Prefetching only where it makes sense: connection, Low Data Mode, mobile data

- `NetworkMonitor` wraps `NWPathMonitor`: iOS reports at once, without any download, whether there's a connection, whether it's "expensive" (mobile data or a hotspot) and whether it's "constrained" (Low Data Mode). Its handler runs on a background queue, so it only copies the values and hops to the main thread.
- The rule: no prefetching without a connection, in Low Data Mode (Apple's advice, E15) or on mobile data (it costs money, and most prefetched songs are never played). Downloads still running stop; songs already ready keep their players. A yellow icon top-right explains why. A rule for "too slow" waits until I've measured my iPhone: a 1 s limit was tried and removed before testing, because the simulator's first song alone already took 979 to 1,132 ms on the Mac's Wi-Fi.
- Simulator, with fake network reports: mobile data stopped the 3 songs still loading and kept the ready one, and the icon's message named the reason; Low Data Mode and no connection gave their own reasons; back on the real network, all 12 rows were prefetched within 5 s. The simulator reports the Mac's network as not Wi-Fi but not expensive either, which is why the rule asks "expensive?" and not "Wi-Fi?".

## 2026-12-19 · Settings: one shared object, read by the screens and the services

- `UserDefaults` is a small store iOS gives each app for simple values, saved on the phone. `register(defaults:)` gives a fallback for switches nobody has touched without saving it, so a default can still change in a later version.
- `AppSettings` is one `@Observable` object. Screens read it to decide what to show; `Prefetcher` watches it exactly as it watches the network, so switching prefetching off stops the downloads and empties the waiting players at once. Turning Adaptive buffer off sets the forward buffer to `0`, Apple's "the player will choose" (E6).
- Simulator: with prefetching off, 12 waiting players went to 0 and the next song took 1,034 ms from tap to sound, not prefetched; back on, 11 songs were ready within 6 s. The player's own target read 20 s with the adaptive buffer on and 0 with it off, also while paused. Fake mobile data was refused by default and accepted with the switch on; Low Data Mode was refused either way. After a relaunch every switch was as I'd left it; "Reset all settings" put them all back. A switch for the intro was built and removed the same day: I always want it to play.
- A colour set on a whole list also overrides iOS's own styles: the footers came out white instead of grey and "Clear" and "Reset" lost their red, until I set colours only where needed.
- Now Playing now says how much was prefetched at the tap: "prefetched", "partly prefetched" or "not prefetched". Simulator with a local server slowed to about 20 KB/s: a full bar took 54 ms from tap to sound; a bar with 0.9 s of its 6 s took 4,847 ms; a song with nothing loaded still had no sound after 6 s. One run each, so it shows the labels work, not how much a half-filled bar helps.

## 2026-12-19 · Onboarding: three screens and one calm light

- Three screens, once, skippable: Apple asks for "fast, fun, and optional" (E17), and in a test of four apps people who read a tutorial did no better than people who skipped it (E18). `@AppStorage` remembers that it was seen: the same small store as Settings, read straight from a view.
- The play icon on the first screen stands exactly where the intro leaves it, so the intro fades and the icon stays. The Library loads underneath the whole time.
- The small player on screen 2 asks the real `BufferPolicy` for its target, so it switches from "20 s ahead" to "whole song" at 0:30, like the app.
- The background took four tries: three drifting lights, one light that rose with each swipe, a still one, and the final one, which stays in place and only breathes (7 s a breath). Movement next to text pulls the eye away from it. The accent orange, dimmed on dark grey, looks brown; a deeper orange towards the edge keeps it orange.
- Bug found on the iPhone: the icon overlapped the player during a swipe. It stood on a fixed layer behind the pages and faded only when `page` changed, which happens halfway through the swipe. Anything that should leave with a page has to be inside that page. Found by recording the screen and checking it frame by frame, along with two more jumps at the same halfway point.

## 2026-12-20 · Experiments 1 and 2 on the iPhone: prefetching and the adaptive buffer

Profile: good Wi-Fi, no Network Link Conditioner · iPhone 17, iOS 27.0.1 · 40 songs, 10 per setup, median shown (range in brackets)

| Experiment 1: tap to sound | Time (ms) | Stalls |
| --- | --- | --- |
| Prefetching off | 509 (425 to 914) | 0 |
| Prefetching on | 85 (74 to 93) | 0 |

| Experiment 2: skip after 5 s | Data (MB) | Music loaded (s) | Stalls |
| --- | --- | --- | --- |
| Adaptive buffer off (iOS decides) | 4.49 (1.88 to 6.17) | 55 to 178 | 0 |
| Adaptive buffer on | 1.05 (0.96 to 1.05) | 27 to 30 | 0 |

- How it ran: Claude Code ran a test copy of the app (release build, muted) on my iPhone, driving the real `PlayerEngine` and `Prefetcher`. Every song played once. iOS's own metrics (`AVMetricHLSMediaSegmentRequestEvent`) said that no segment came from a cache, so every run was cold. Experiment 2 compared songs of similar length, swapping which setup went first, with prefetching off so only the buffer was measured. In Experiment 1 half of the "off" songs played before the "on" songs and half after, so a drifting network couldn't favour one side.
- What I learned, prefetching: all 10 prefetched songs started in under 0.1 s, Nielsen's limit for something to feel instant (E9). It costs data: 12 songs took 5.03 MB (419 KB each, at the highest quality because the network was fast) and were all ready after 3.0 s.
- What I learned, adaptive buffer: a skip costs about 1 MB whatever the song's length, because the app stops at about 30 s of music. Left to itself, iOS had loaded 1 to 3 minutes in the same 5 s, and 4 of the 10 songs completely. 77% less by median, 75% by total (10.4 against 40.8 MB).
- Limits: one iPhone, one good Wi-Fi network, one session. The time is when the player reports it's playing, not a recording of the sound. Slow networks are still to be measured.

## Experiments 1 and 2: my own run

Run by me, without Claude Code; written down on 2026-12-26 from the Bento slide (exported Dec 21). Still to fill in: date, network, number of songs, median or average.

| Experiment | Off | On | Difference |
| --- | --- | --- | --- |
| 1. Prefetching: tap to sound | 509 ms | 107 ms | 5 times faster |
| 2. Adaptive buffer: data per skip | 4.5 MB | 1.3 MB | 71% less |

- These are the numbers on the Bento slide and in the onboarding. The Dec 20 run above gave 85 ms and 1.05 MB with the features on, so both runs show a large gain, this one slightly smaller.
- 107 ms is just over Nielsen's 0.1 s limit for something to feel instant (E9), so "all under 0.1 s" is true only of the Dec 20 run.

## 2026-12-26 · A switch to stop caching covers

- Settings › Storage › "Cache covers", on by default. Off, every cover downloads each time it appears, so songs and algorithms can be tested while covers compete with the audio for the network. It has to skip memory as well as the disk: otherwise only the first look at each cover would be a real test.
- With nothing kept, loading covers ahead of the scroll would download each one twice (once ahead, once when its row appears), so it stops too. A cache is what makes prefetching useful.
- Simulator, the Mac's network, one run each: scrolling the whole list downloaded 9 covers (627 KB) with caching on, one per album. With it off, 20 (1,237 KB), then 55 (3,475 KB) in total after going up and down again, with 0 KB left on the phone, also after a relaunch.

## 2026-12-26 · Audio quality: forcing 64, 128 or 256 kbps

- Apple's `preferredPeakBitRate` is a maximum, not a choice: at 100 kbps, a maximum of 128 still played 64. What forces a quality is the playlist: `only-high.m3u8` lists one quality, so `AVPlayer` has nothing to switch to. Three tiny files per song (180, no new audio), written by `build_library.swift`.
- The price is adaptation itself. On a 100 kbps network, forced 128 never started in about 50 s, while Auto played at 64. That's what adaptive bitrate is for.
- Simulator with a local server: after choosing High, all 28 segments downloaded were High; the playing song kept its quality when I chose Low, and the next one played at 64 (changed later the same day: it now reloads). A song stuck at forced 128 on 100 kbps started after going back to Auto, also when it had been paused; one that stalled at 12 s with High carried on from there with Low.

## 2026-12-26 · The quality badge is now a menu

- Tapping the badge on Now Playing changes the quality, and the song carries on from where it was. Audio already downloaded can't be kept: it's another quality, inside the old `AVPlayerItem`. So the engine makes a new item, seeks to the same second and plays; the new item asks the server for the piece at that second (once, going back to Auto, it also fetched the song's first piece).
- The badge still shows what the player reports, never the setting ("– kbps" until it has reported something). The adaptive buffer keeps counting the seconds already listened, so after 30 s its target stays "whole song" through a change.
- A small lock marks a forced quality: 256 chosen by the player on Auto and 256 forced looked the same.
- A change in Settings now reloads the song too. At first it waited for the next song, but then the same setting did two things depending on where I changed it, while the adaptive buffer's switch already worked at once.
- Simulator with a local server: Auto to High to Low while playing, one reload each, no jump back; a paused song stayed paused at 18 s and played on from there at 256; a song stuck at Medium on 100 kbps played after choosing Auto in the menu.
