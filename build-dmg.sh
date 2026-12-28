#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "build-dmg.sh only runs on macOS."
  exit 1
fi

if [[ "$(uname -m)" != "arm64" ]]; then
  echo "CozyClip.dmg is built for Apple Silicon (arm64)."
  exit 1
fi

APP="$ROOT/CozyClip.app"
BIN_DIR="$APP/Contents/Resources/bin"
VENDOR="$ROOT/.build/vendor"
DMG="$ROOT/CozyClip.dmg"

YTDLP_VERSION="2026.12.12"
YTDLP_URL="https://github.com/yt-dlp/yt-dlp/releases/download/${YTDLP_VERSION}/yt-dlp_macos"
YTDLP_SHA256="1f5896e8d8f6a29c97ce1b9831923284cbe852d086a52b9d7286065e5bbed619"

FFMPEG_BASE="https://ffmpeg.martin-riedl.de/download/macos/arm64/1795207104_9.1"
FFMPEG_SHA256="1f66e9a690a7f1c9e60b012379f8869c11818d1797f45b21dbb2f2564ba61ae1"
FFPROBE_SHA256="6ef2df5f575042923a28537ab37adf936f28bf3e7b85de23a1447ed447ec1dbd"

download() {
  local url="$1"
  local dest="$2"
  local sha="$3"
  if [[ -f "$dest" ]] && echo "$sha  $dest" | shasum -a 256 -c --status; then
    echo "Using cached $(basename "$dest")"
    return
  fi
  echo "Downloading $(basename "$dest")…"
  curl -fL --retry 4 --retry-delay 2 -o "$dest.partial" "$url"
  echo "$sha  $dest.partial" | shasum -a 256 -c -
  mv "$dest.partial" "$dest"
}

assert_system_libraries_only() {
  local binary="$1"
  local unexpected
  unexpected="$(
    otool -L "$binary" | awk '/^\t/ { print $1 }' | grep -Ev '^/(usr/lib|System/Library)/' || true
  )"
  if [[ -n "$unexpected" ]]; then
    echo "error: $binary links non-system libraries:"
    echo "$unexpected"
    exit 1
  fi
  if otool -L "$binary" | grep -q '/opt/homebrew'; then
    echo "error: $binary references /opt/homebrew"
    otool -L "$binary"
    exit 1
  fi
}

assert_arm64_or_universal() {
  local binary="$1"
  local info
  info="$(file "$binary")"
  if [[ "$info" != *"arm64"* ]]; then
    echo "error: $binary is not an Apple Silicon binary: $info"
    exit 1
  fi
}

echo "Building CozyClip.app…"
"$ROOT/build-app.sh"

mkdir -p "$VENDOR" "$BIN_DIR"

download "$YTDLP_URL" "$VENDOR/yt-dlp_macos" "$YTDLP_SHA256"
download "$FFMPEG_BASE/ffmpeg.zip" "$VENDOR/ffmpeg.zip" "$FFMPEG_SHA256"
download "$FFMPEG_BASE/ffprobe.zip" "$VENDOR/ffprobe.zip" "$FFPROBE_SHA256"

rm -rf "$VENDOR/ffmpeg-extract" "$VENDOR/ffprobe-extract"
mkdir -p "$VENDOR/ffmpeg-extract" "$VENDOR/ffprobe-extract"
unzip -o -q "$VENDOR/ffmpeg.zip" -d "$VENDOR/ffmpeg-extract"
unzip -o -q "$VENDOR/ffprobe.zip" -d "$VENDOR/ffprobe-extract"

FFMPEG_SRC="$(find "$VENDOR/ffmpeg-extract" -type f -name ffmpeg | head -n 1)"
FFPROBE_SRC="$(find "$VENDOR/ffprobe-extract" -type f -name ffprobe | head -n 1)"
if [[ -z "$FFMPEG_SRC" || -z "$FFPROBE_SRC" ]]; then
  echo "error: static ffmpeg/ffprobe binaries were not found in the downloaded archives."
  exit 1
fi

cp "$VENDOR/yt-dlp_macos" "$BIN_DIR/yt-dlp"
cp "$FFMPEG_SRC" "$BIN_DIR/ffmpeg"
cp "$FFPROBE_SRC" "$BIN_DIR/ffprobe"
chmod +x "$BIN_DIR/yt-dlp" "$BIN_DIR/ffmpeg" "$BIN_DIR/ffprobe"

echo "Verifying bundled binaries…"
for binary in "$BIN_DIR/yt-dlp" "$BIN_DIR/ffmpeg" "$BIN_DIR/ffprobe"; do
  assert_arm64_or_universal "$binary"
  assert_system_libraries_only "$binary"
done

"$BIN_DIR/ffmpeg" -hide_banner -encoders 2>/dev/null | grep -q 'libx264' || {
  echo "error: bundled ffmpeg is missing libx264"
  exit 1
}
"$BIN_DIR/ffmpeg" -hide_banner -encoders 2>/dev/null | grep -q 'libmp3lame' || {
  echo "error: bundled ffmpeg is missing libmp3lame"
  exit 1
}

echo "yt-dlp: $("$BIN_DIR/yt-dlp" --version)"
echo "ffmpeg: $("$BIN_DIR/ffmpeg" -version | head -n 1)"
echo "ffprobe: $("$BIN_DIR/ffprobe" -version | head -n 1)"
"$BIN_DIR/yt-dlp" --ffmpeg-location "$BIN_DIR" --version >/dev/null

if command -v codesign >/dev/null 2>&1; then
  echo "Ad-hoc signing bundled binaries and CozyClip.app…"
  codesign --force --sign - "$BIN_DIR/yt-dlp"
  codesign --force --sign - "$BIN_DIR/ffmpeg"
  codesign --force --sign - "$BIN_DIR/ffprobe"
  codesign --force --deep --sign - "$APP"
fi

STAGING="$(mktemp -d "${TMPDIR:-/tmp}/cozyclip-dmg.XXXXXX")"
cleanup() {
  rm -rf "$STAGING"
}
trap cleanup EXIT

# Copy the signed app into a clean drag-to-Applications volume.
ditto "$APP" "$STAGING/CozyClip.app"
ln -s /Applications "$STAGING/Applications"

rm -f "$DMG"
hdiutil create -volname "CozyClip" -srcfolder "$STAGING" -ov -format UDZO "$DMG"

echo "Built $DMG"
