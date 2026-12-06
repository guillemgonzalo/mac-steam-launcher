# mac-steam-launcher

Launch the Windows Steam games installed in the CrossOver `Steam` bottle.

Requires: Apple Silicon Mac, CrossOver with a bottle named `Steam` (override with `BOTTLE=...`).

```bash
./play.sh                      # list installed games
./play.sh buckshot [args...]   # launch by name or appid
FORCE_WINE=1 ./play.sh buckshot  # skip native runtime, use CrossOver
```

DirectX games run through CrossOver with D3DMetal (Apple GPTK). Optional: update
CrossOver's D3DMetal to a newer GPTK (Apple Developer download, "Evaluation
environment for Windows games") with the steps in its Read Me; it keeps the
originals as `apple_gptk/*.old`. Redo after each CrossOver update.

## Native Godot runtimes (`runtimes/`, not in git)

Godot games embed their data pack in the `.exe`, so they can run on the native
macOS build of the same engine, with no Wine involved. Buckshot Roulette was
built with Godot 4.1.1 + GodotSteam; `play.sh` downloads the matching
[GodotSteam 4.4](https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.4)
macOS build into `runtimes/` on first launch.

Machine Party (Godot 4.5.2) runs its `.pck` on the official Godot 4.5.2 macOS build,
with the game's GDExtensions for macOS (GodotSteam 4.14, steam-multiplayer-peer 0.2.4)
in `Contents/Frameworks`. Its `audio_gate` extension (voice chat noise gate) has
no macOS build, so `play.sh` points the game at `machine-party/bus_layout.tres`, its
bus layout without the Gate effect, through an `override.cfg` next to a symlinked pack.

Native saves and settings: `~/Library/Application Support/Godot/app_userdata/<game>`.
