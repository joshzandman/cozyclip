# CozyClip

![CozyClip for macOS](docs/cozyclip-screenshot.png)

A personal native macOS app for previewing, trimming, and saving YouTube clips locally. CozyClip is a local wrapper around `yt-dlp` and `ffmpeg` for content you have rights to save.

## Features

- **Trim before you download** — paste a YouTube link, preview the video, drag In / Out handles, and download only the section you actually want (no waiting on a full-length video first).
- **Instant preview controls** — hit **Spacebar** to play, pause, and replay your trimmed loop right inside the app.
- **Video or Audio-only export** — save as frame-accurate **MP4** video or **MP3 / WAV / M4A** audio.
- **Optional Fade In / Out to Black** — clean, configurable fade-in and fade-out baked right into the clip (video + audio).
- **100% local native macOS app** — fast SwiftUI interface backed by your local `yt-dlp` and `ffmpeg`; nothing is uploaded to any server.

## Quick Install

```bash
curl -fsSL https://raw.githubusercontent.com/joshzandman/cozyclip/main/install.sh | bash
```

## Requirements

- macOS 14 or later, Apple Silicon
- Xcode Command Line Tools (`xcode-select --install`)
- Homebrew
- `yt-dlp` and `ffmpeg` (installed by `./setup.sh`)

## Setup

Manual build, if you already cloned the repo:

```bash
./setup.sh
./build-app.sh
open CozyClip.app
```

`./setup.sh` checks for Homebrew and installs `yt-dlp` and `ffmpeg` if needed. `./build-app.sh` compiles a release build and packages `CozyClip.app`.

## Note on Gatekeeper

`./build-app.sh` ad-hoc signs the app locally. If you open a downloaded `.app.zip` release, right-click → Open, or run `xattr -dr com.apple.quarantine CozyClip.app`.

## Use

1. Paste a YouTube link and click **Fetch**.
2. Preview the video, drag the In / Out handles, and optionally enable fade. Press Space to play or pause once the preview is loaded.
3. Choose **Video (MP4)** or **Audio Only** (`MP3`, `WAV`, `M4A`).
4. Click **Download Clip**. Trimmed exports download only the selected section, then `ffmpeg` does a frame-accurate trim and optional fade.

You can also open a local video for preview and trim:

```bash
open CozyClip.app --args --preview-file /path/to/clip.mp4
```

Clips save to `~/Downloads` unless you pick another folder.

## Tests

```bash
swift test
```

The suite covers timecode formatting and parsing, trim validation, fade clamping, `yt-dlp` / `ffmpeg` argument generation, and a real `ffmpeg` encode of a generated test clip.

## License

MIT — see [LICENSE](LICENSE).
