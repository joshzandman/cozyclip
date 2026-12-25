# CozyClip

Personal native macOS app for previewing, trimming, and saving YouTube clips locally. CozyClip uses `yt-dlp` and `ffmpeg` on your Mac. Nothing is uploaded to a CozyClip server.

## Requirements

- macOS 14 or later, Apple Silicon
- Homebrew
- `yt-dlp` and `ffmpeg` (installed by `./setup.sh`)

## Setup

```bash
./setup.sh
./build-app.sh
open CozyClip.app
```

`./setup.sh` checks for Homebrew and installs `yt-dlp` and `ffmpeg` if needed. `./build-app.sh` compiles a release build and packages `CozyClip.app`.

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
