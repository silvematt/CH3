# Stream Lab

An open-source iPhone music player for building and testing audio streaming algorithms under real playback conditions. It is a technical project rather than an everyday music app, and the included songs serve as sample material.

The songs stream over HLS in three qualities (64, 128 and 256 kbps). The app uses Apple frameworks only, with no third-party packages.

## Included algorithms

Each one can be turned on or off in Settings to compare results.

- **Smart prefetching** ([`Prefetcher.swift`](MyCH3App/MyCH3App/Services/Prefetcher.swift)) loads the first seconds of the songs visible on screen, so that playback starts sooner after a tap. It is off by default on mobile data and always off in Low Data Mode.
- **Adaptive buffer** ([`BufferPolicy.swift`](MyCH3App/MyCH3App/Services/BufferPolicy.swift)) loads 20 seconds ahead at first, so that less data is wasted when a song is skipped. The rest loads after 30 seconds of listening, or earlier if playback stalls.

During playback, the app shows the time from tap to sound, the seconds buffered, the data downloaded and the streaming quality.

## Run it

1. Open `MyCH3App/MyCH3App.xcodeproj` in Xcode. The project was made with Xcode 27.2; the app needs iOS 17 or later.
2. In the target's Signing & Capabilities, choose your own team and bundle identifier.
3. Run it on an iPhone. The simulator works too, but only a real device shows real network behaviour.

To test on a slow network, turn on Network Link Conditioner on the iPhone (Settings › Developer).

## Add your own algorithm

**To change how much is buffered**, start with `BufferPolicy.target(secondsListened:stalls:)`. It is plain Swift with no AVFoundation: it takes the seconds listened and the number of stalls, and returns how far ahead to load. `PlayerEngine` asks it again as the song plays and passes the answer to the player.

**To change what is loaded before a tap**, start with `Prefetcher`. The Library tells it which songs are on screen, and `PlayerEngine` asks it for a song's player when that song is tapped.

**To add a switch in Settings**:

1. Add a property and a key to [`AppSettings.swift`](MyCH3App/MyCH3App/Services/AppSettings.swift).
2. Add a toggle to [`SettingsPages.swift`](MyCH3App/MyCH3App/Views/Settings/SettingsPages.swift).
3. Read the property where your algorithm decides, as `PlayerEngine.target(secondsListened:stalls:)` does for the adaptive buffer.

## More

- [`CLAUDE.md`](CLAUDE.md) is the project brief: the design decisions and the sources behind them.
- [`LEARNING_LOG.md`](LEARNING_LOG.md) records what was learned and measured along the way.
- [`scripts/`](scripts) encodes songs to HLS and builds the song list. The encoded songs live in [academy-music-cdn](https://github.com/silvematt/academy-music-cdn).

## Credits and licence

The code is released under the [MIT licence](LICENSE). The songs are by [HoliznaCC0](https://freemusicarchive.org/music/holiznacc0), released under CC0 1.0 Universal, and are not part of this repository.

Stream Lab is a student project made at the Apple Developer Academy.
