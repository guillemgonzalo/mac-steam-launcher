# Game_Porting_Toolkit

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

Native saves and settings: `~/Library/Application Support/Godot/app_userdata/Buckshot Roulette`.
