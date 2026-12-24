# Building the Android APK

Status: a debug APK (`build/CricketTactix.apk`, about 27 MB, arm64-v8a, minSdk 21, targetSdk 34, no permissions, portrait) has been exported and signature-verified (v2 and v3). It has NOT been installed or run on a device or emulator: no device was available in the build environment. Frame rate, touch ergonomics, audio, safe-area behaviour and lifecycle on real hardware remain unverified.

## Requirements
- Godot 4.4.1 stable plus its Android export templates (`android_debug.apk`, `android_release.apk`) in `~/.local/share/godot/export_templates/4.4.1.stable/`
- JDK 17 and an Android SDK folder with `build-tools/<ver>/apksigner` and `zipalign`, `platform-tools/adb`, `cmdline-tools/latest/bin/sdkmanager`
- A debug keystore (generate with `keytool`; never commit it)

## Environment without access to dl.google.com
The build used Ubuntu packages instead of Google's SDK downloads: `apt-get install apksigner zipalign adb aapt openjdk-17-jdk-headless`, then a folder shaped like an SDK whose `build-tools/34.0.0/` symlinks `apksigner` and `zipalign`, `platform-tools/adb` symlinks adb, and `cmdline-tools/latest/bin/sdkmanager` is a stub script. The non-Gradle export only needs those tools. Editor settings (`~/.config/godot/editor_settings-4.4.tres`) set `export/android/android_sdk_path`, `java_sdk_path`, `debug_keystore`, `debug_keystore_user`, `debug_keystore_pass`.

## Export
`godot --headless --export-debug Android build/CricketTactix.apk` (the `build/` folder is git-ignored).

A release build needs your own release keystore (kept outside the repository) and `--export-release`; set `export_presets.cfg` keystore fields locally and do not commit them.

## Checks done on the APK
`apksigner verify` (v2, v3 OK); `aapt dump badging`: package `com.crickettactix.game`, no `uses-permission` entries, `screen.portrait` feature, native code arm64-v8a only.
