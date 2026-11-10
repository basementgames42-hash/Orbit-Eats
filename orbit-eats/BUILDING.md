# Building Orbit Eats

Godot 4.7 (`D:\Godot\Godot_v4.7-stable_win64_console.exe`). Export presets live in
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
`twist_test`, `ads_test`, `boot_test`. Saving and analytics files are disabled
for anything under `res://tests/`.

## Regenerating placeholder audio

```
python tools/gen_audio.py
```
