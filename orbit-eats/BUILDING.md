# Building Orbit Eats

Godot 4.7 (the tools default to `D:\Godot\Godot_v4.7-stable_win64_console.exe`; set the `GODOT` environment variable if yours is elsewhere). Export presets live in
`export_presets.cfg`; builds go to `../build/` (outside the project).

## Web (play-test on an iPhone in Safari)

```
godot --headless --path . --export-debug "Web" ../build/web/index.html
python tools/serve_web.py
```

Open the printed `http://<pc-address>:8060` link in Safari on a phone on the same
Wi-Fi (allow the Windows Firewall prompt on private networks the first time).
The web build uses the Compatibility renderer and mock ads. Saves live in the
browser's storage for that address.

### Publishing to the public play page

The playable build lives at https://a-k983.github.io/orbit-eats-play/ (public
repo `a-k983/orbit-eats-play`; this source repo stays private, with a public
mirror on the Basement Games account, see below). `../build/web`
is a clone of that repo. To export and publish in one go:

```
python tools/publish_web.py "What changed"
```

### Mirroring to the Basement Games GitHub

A public copy lives on the shared Basement Games account:
https://github.com/basementgames42-hash/Orbit-Eats (source on branch `Alon`,
web build on `gh-pages`, playable at
https://basementgames42-hash.github.io/Orbit-Eats/). After committing (and
publishing the web build), update it with:

```
python tools/publish_basement.py
```

It copies new `main` commits onto the local `Alon` branch (same files and
messages, author emails swapped for a GitHub no-reply address), pushes it, and
pushes `../build/web` to `gh-pages`. It signs in with the
`basementgames42-hash` login stored in the GitHub CLI, so `a-k983` stays the
active account. The last synced commit is kept in `refs/basement/synced`; to
set the mirror up on another PC, fetch `Alon` into a local branch and point
that ref at the matching `main` commit.

## Pacing simulator

```
godot --headless --path . -s res://tools/pacing_sim.gd -- --no-save [--payback=600] [--fit]
```

Models each planet's economy (arrivals, cooking and delivery limits, prices,
tips, seating, rushes, hot food) and reports how long a smart player takes
per unlock, with and without station levels, against the design targets.
`--fit` searches each planet's `station_level_cost_multiplier`. Use it after
changing prices, costs, spawn rates or station levels.

## Android (debug APK)

```
godot --headless --path . --export-debug "Android" ../build/android/OrbitEats.apk
```

Needs: Android SDK at `%LOCALAPPDATA%\Android\Sdk` (platform-tools, build-tools
35.0.1, platforms/android-35), a JDK set in Godot's Editor Settings → Export →
Android → Java SDK Path, and the debug keystore at
`%APPDATA%\Godot\keystores\debug.keystore` (password `android`).
Install on a phone with `adb install -r ../build/android/OrbitEats.apk`.

Release builds need your own upload keystore (Editor Settings / preset
`keystore/release*`), never the debug one.

## Tests

```
godot --headless --path . res://tests/<name>.tscn
```

`smoke_test`, `unlock_test`, `robot_test`, `save_test`, `menu_test`,
`twist_test`, `ads_test`, `boot_test`, `planet_test`, `gas_test`, `lava_test`, `franchise_test`, `weekly_test`, `wardrobe_test`, `shop_test`, `daily_test`, `station_levels_test`, `gems_boost_test`, `gear_test`, `door_test`, `counter_test`, `progression_test`, `retention_test`. Saving and analytics files are disabled
for anything under `res://tests/`.

## Regenerating audio

Sound effects (13 WAVs in `assets/audio/sfx`, synthesised in GDScript: FM bells,
filters, sweeps and a small reverb):

```
godot --headless --path . -s res://tools/gen_sfx.gd
```

The older `python tools/gen_audio.py` still makes the Moon music loop, but its
`sfx()` would overwrite the reworked effects with the old placeholders.

Developer screenshots of each planet, the menus, the crate reveal and the boot
screen (Compatibility renderer, like the web build):

```
godot --path . --rendering-method gl_compatibility --resolution 540x960 res://tests/dev_shots.tscn -- --shots=<dir> [--only=moon,closeup,ice,gas,lava,menus,crate,boot]
```

## App icon

The icon is rendered in Blender (`blender_assets/planet_assets.blend`, scene
`icon_scene`) as three 1024 px PNGs: the full icon, the foreground on
transparent, and the backdrop. Then:

```
godot --headless --path . --script res://tools/make_icons.gd -- <full.png> <fg.png> <bg.png>
```

writes `assets/icon/icon.png`, `icon_192.png` and the Android adaptive icon
layers used by the Android export preset.

## Store screenshots

```
godot --path . --resolution 540x960 res://tests/store_shots.tscn -- --shots=<absolute path to store/screenshots>
```

renders five 1080 × 1920 portrait screenshots offscreen (the window size
doesn't matter). See `LAUNCH.md` for the rest of the release checklist.
