#!/bin/bash
set -euo pipefail

echo "CozyClip setup — checking local yt-dlp and ffmpeg"

if ! command -v brew >/dev/null 2>&1; then
  echo "Homebrew is required. Install it from https://brew.sh and re-run ./setup.sh"
  exit 1
fi

need_install=()
if ! command -v yt-dlp >/dev/null 2>&1 && [[ ! -x /opt/homebrew/bin/yt-dlp && ! -x /usr/local/bin/yt-dlp ]]; then
  need_install+=("yt-dlp")
fi
if ! command -v ffmpeg >/dev/null 2>&1 && [[ ! -x /opt/homebrew/bin/ffmpeg && ! -x /usr/local/bin/ffmpeg ]]; then
  need_install+=("ffmpeg")
fi

if ((${#need_install[@]})); then
  echo "Installing: ${need_install[*]}"
  brew install "${need_install[@]}"
else
  echo "yt-dlp and ffmpeg are already installed."
fi

YTDLP="$(command -v yt-dlp || true)"
FFMPEG="$(command -v ffmpeg || true)"
[[ -z "$YTDLP" && -x /opt/homebrew/bin/yt-dlp ]] && YTDLP=/opt/homebrew/bin/yt-dlp
[[ -z "$FFMPEG" && -x /opt/homebrew/bin/ffmpeg ]] && FFMPEG=/opt/homebrew/bin/ffmpeg

if [[ -z "$YTDLP" || -z "$FFMPEG" ]]; then
  echo "Setup finished, but a required tool is still missing."
  exit 1
fi

echo "yt-dlp: $("$YTDLP" --version)"
echo "ffmpeg: $("$FFMPEG" -version | head -n 1)"
echo "Ready. Build the app with ./build-app.sh"
