#!/bin/bash
# Wrapped in a function so `curl | bash` reads the full script before running.
# Otherwise later commands such as brew can consume the rest of the installer.

cozyclip_install() {
  set -euo pipefail

  local repo_url="https://github.com/joshzandman/cozyclip.git"
  local app_dest="/Applications/CozyClip.app"
  local brew=""
  local repo_root=""
  local script_path=""
  local candidate=""

  COZYCLIP_CLEANUP_DIR=""
  cleanup() {
    if [[ -n "${COZYCLIP_CLEANUP_DIR:-}" && -d "$COZYCLIP_CLEANUP_DIR" ]]; then
      rm -rf "$COZYCLIP_CLEANUP_DIR"
    fi
  }
  trap cleanup EXIT

  if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "CozyClip is a macOS app. This installer only runs on macOS."
    exit 1
  fi

  if ! xcode-select -p >/dev/null 2>&1; then
    echo "Xcode Command Line Tools are required. Install them with:"
    echo "xcode-select --install"
    exit 1
  fi

  if command -v brew >/dev/null 2>&1; then
    brew="$(command -v brew)"
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    brew="/opt/homebrew/bin/brew"
  elif [[ -x /usr/local/bin/brew ]]; then
    brew="/usr/local/bin/brew"
  fi

  if [[ -z "$brew" ]]; then
    echo "Homebrew is required. Install it with:"
    echo '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
    exit 1
  fi

  eval "$("$brew" shellenv)"

  script_path="${BASH_SOURCE[0]:-}"
  if [[ -n "$script_path" && -f "$script_path" ]]; then
    candidate="$(cd "$(dirname "$script_path")" && pwd)"
    if [[ -x "$candidate/setup.sh" && -x "$candidate/build-app.sh" && -f "$candidate/Package.swift" ]]; then
      repo_root="$candidate"
    fi
  fi
  if [[ -z "$repo_root" && -x ./setup.sh && -x ./build-app.sh && -f ./Package.swift ]]; then
    repo_root="$(pwd)"
  fi

  if [[ -z "$repo_root" ]]; then
    if ! command -v git >/dev/null 2>&1; then
      echo "git is required to install CozyClip."
      exit 1
    fi
    COZYCLIP_CLEANUP_DIR="$(mktemp -d)"
    echo "Downloading CozyClip…"
    git clone --depth 1 "$repo_url" "$COZYCLIP_CLEANUP_DIR/cozyclip"
    repo_root="$COZYCLIP_CLEANUP_DIR/cozyclip"
  fi

  cd "$repo_root"

  echo "Checking yt-dlp and ffmpeg…"
  ./setup.sh

  echo "Building CozyClip.app…"
  ./build-app.sh

  if [[ ! -d "$repo_root/CozyClip.app" ]]; then
    echo "Build finished, but CozyClip.app was not created."
    exit 1
  fi

  if [[ ! -w /Applications ]]; then
    echo "Cannot write to /Applications. Install CozyClip.app there yourself, or re-run with an account that can."
    exit 1
  fi

  if pgrep -x CozyClip >/dev/null 2>&1; then
    osascript -e 'tell application "CozyClip" to quit' >/dev/null 2>&1 || true
    sleep 0.4
  fi

  rm -rf "$app_dest"
  ditto "$repo_root/CozyClip.app" "$app_dest"
  xattr -dr com.apple.quarantine "$app_dest" >/dev/null 2>&1 || true

  echo "Installed to /Applications/CozyClip.app"
  open "$app_dest"
}

cozyclip_install "$@"
