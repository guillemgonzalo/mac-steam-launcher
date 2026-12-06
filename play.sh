#!/usr/bin/env bash
# Launch Windows Steam games from a CrossOver bottle (D3DMetal = Apple GPTK).
# Usage: ./play.sh              -> list installed games
#        ./play.sh <name|appid> [game args...] -> launch game (via Steam, so DRM/cloud saves work)
#        e.g. ./play.sh buckshot --rendering-driver opengl3
set -euo pipefail

BOTTLE="${BOTTLE:-Steam}"
WINE="/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
APPS="$HOME/Library/Application Support/CrossOver/Bottles/$BOTTLE/drive_c/Program Files (x86)/Steam/steamapps"

list() { # prints "appid<TAB>name" per installed game
  for f in "$APPS"/appmanifest_*.acf; do
    id=$(sed -n 's/^[[:space:]]*"appid"[[:space:]]*"\(.*\)"/\1/p' "$f")
    name=$(sed -n 's/^[[:space:]]*"name"[[:space:]]*"\(.*\)"/\1/p' "$f")
    [[ $id == 228980 ]] && continue # Steamworks redistributables, not a game
    printf '%s\t%s\n' "$id" "$name"
  done
}

if [[ $# -eq 0 ]]; then list; exit; fi

match=$(list | grep -iF -- "$1" || true)
[[ -z $match ]] && { echo "No game matches '$1'. Installed:" >&2; list >&2; exit 1; }
[[ $(wc -l <<<"$match") -gt 1 ]] && { echo "Ambiguous '$1':" >&2; echo "$match" >&2; exit 1; }

id=${match%%$'\t'*}
echo "Launching ${match#*$'\t'} ($id)..."

# Godot games: run the .exe's embedded pack on the matching native macOS GodotSteam
# engine (runtimes/, see README) instead of Wine. FORCE_WINE=1 skips this.
HERE="$(cd "$(dirname "$0")" && pwd)"
case "$id:${FORCE_WINE:-}" in
  2835570:) native="$HERE/runtimes/GodotSteam-4.1.1.app/Contents/MacOS/godot"
            pack="$APPS/common/Buckshot Roulette/Buckshot Roulette_windows/Buckshot Roulette.exe" ;;
esac
if [[ -n ${native:-} ]]; then
  if [[ ! -x $native ]]; then # first run on this machine: fetch GodotSteam 4.4 (Godot 4.1.1)
    echo "Downloading native Godot runtime..."
    tmp=$(mktemp -d)
    curl -fL -o "$tmp/r.zip" https://codeberg.org/godotsteam/godotsteam/releases/download/v4.4/macos-g411-s158-gs44.zip
    unzip -q "$tmp/r.zip" -d "$tmp"
    mkdir -p "$HERE/runtimes" && mv "$tmp/GodotEditor.app" "${native%/Contents/MacOS/godot}"
    echo "$id" > "$(dirname "$native")/steam_appid.txt"
    rm -rf "$tmp"
  fi
  # The game connects to Steam once at startup (multiplayer/achievements), so native
  # Steam must be up first. Full path: "open -a Steam" can pick CrossOver's steam.app.
  if ! pgrep -xq steam_osx; then
    echo "Starting Steam..."
    open -g /Applications/Steam.app
    reg="$HOME/Library/Application Support/Steam/registry.vdf"
    for _ in {1..90}; do
      grep -q '"SteamPID"[[:space:]]*"[1-9]' "$reg" 2>/dev/null && break
      sleep 1
    done
    sleep 10 # ponytail: fixed wait for login after client start; poll logs if too short
  fi
  exec "$native" --main-pack "$pack" "${@:2}"
fi

exec "$WINE" --bottle "$BOTTLE" "C:\\Program Files (x86)\\Steam\\steam.exe" -silent -applaunch "$id" "${@:2}"
