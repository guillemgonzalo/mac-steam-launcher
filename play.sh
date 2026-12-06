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
  4108000:) native="$HERE/runtimes/Godot-4.5.2-MachineParty.app/Contents/MacOS/Godot"
            # audio_gate has no macOS build, so the game's bus layout fails to load and
            # the menus break (can't enter lobbies). Swap in a copy without the Gate effect
            # via override.cfg, which Godot reads next to the pack: hence the symlink.
            pack="$HERE/runtimes/machine-party/Machine Party.pck"
            mkdir -p "${pack%/*}"
            ln -sf "$APPS/common/party project/Machine Party_Windows/Machine Party.pck" "$pack"
            printf '[audio]\nbuses/default_bus_layout="%s"\n' "$HERE/machine-party/bus_layout.tres" > "${pack%/*}/override.cfg" ;;
esac
if [[ -n ${native:-} ]]; then
  if [[ ! -x $native ]]; then # first run on this machine: fetch the runtime
    echo "Downloading native Godot runtime..."
    tmp=$(mktemp -d)
    get() { curl -fL -o "$tmp/$1" "$2"; }
    case $id in
      2835570) # GodotSteam 4.4 (Godot 4.1.1)
        get r.zip https://codeberg.org/godotsteam/godotsteam/releases/download/v4.4/macos-g411-s158-gs44.zip
        unzip -q "$tmp/r.zip" -d "$tmp" && app="$tmp/GodotEditor.app" ;;
      4108000) # official Godot 4.5.2 + the game's GDExtensions, loaded from Contents/Frameworks.
        get g.zip https://github.com/godotengine/godot-builds/releases/download/4.5.2-stable/Godot_v4.5.2-stable_macos.universal.zip
        get s.zip https://codeberg.org/godotsteam/godotsteam/releases/download/v4.14-gde/godotsteam-4.14-gdextension-plugin-4.4.zip
        unzip -q "$tmp/g.zip" -d "$tmp" && unzip -q "$tmp/s.zip" -d "$tmp/s" && app="$tmp/Godot.app"
        mkdir -p "$app/Contents/Frameworks" && cp -R "$tmp/s/addons/godotsteam/osx/"* "$app/Contents/Frameworks/"
        # One shared libsteam_api: a second copy inside the framework would stay uninitialized
        # for steam-multiplayer-peer ("Supplied MultiplayerPeer must be connecting or connected").
        for v in debug release; do
          ln -sf ../libsteam_api.dylib "$app/Contents/Frameworks/libgodotsteam.macos.template_$v.framework/libsteam_api.dylib"
        done
        for v in debug release; do
          f=libsteam-multiplayer-peer.macos.template_$v.universal.dylib
          curl -fL -o "$app/Contents/Frameworks/$f" "https://raw.githubusercontent.com/expressobits/steam-multiplayer-peer/addon-0.2.4/addons/steam-multiplayer-peer/macos/$f"
        done ;;
    esac
    mkdir -p "$HERE/runtimes" && mv "$app" "${native%/Contents/MacOS/*}"
    echo "$id" > "$(dirname "$native")/steam_appid.txt"
    rm -rf "$tmp"
  fi
  # The game connects to Steam once at startup (multiplayer/achievements), so native
  # Steam must be up first. Full path: "open -a Steam" can pick CrossOver's steam.app.
  # Wait until Steam is logged on to its servers (last state in connection_log.txt),
  # otherwise lobbies fail with "FAILED TO CONNECT WITH STEAM SERVICES".
  clog="$HOME/Library/Application Support/Steam/logs/connection_log.txt"
  from=1
  if ! pgrep -xq steam_osx; then
    echo "Starting Steam..."
    from=$(( $(wc -l < "$clog" 2>/dev/null || echo 0) + 1 )) # ignore previous sessions
    open -g /Applications/Steam.app
  fi
  state() { tail -n +"$from" "$clog" 2>/dev/null | grep -oE '\] \[(Connecting|Connected|Logging On|Logged On|Logging Off|Logged Off),' | tail -1; }
  for i in {1..120}; do
    [[ $(state) == *"Logged On"* ]] && break
    (( i == 1 )) && echo "Waiting for Steam to log on (sign in if it asks)..."
    (( i == 120 )) && echo "Steam not logged on; multiplayer will not work (offline mode?)." >&2
    sleep 1
  done
  exec "$native" --main-pack "$pack" "${@:2}"
fi

exec "$WINE" --bottle "$BOTTLE" "C:\\Program Files (x86)\\Steam\\steam.exe" -silent -applaunch "$id" "${@:2}"
