# Building the Android APK

Status (2027-01-02): a debug APK (`build/CricketTactix.apk`, 59 MiB, arm64-v8a and armeabi-v7a, minSdk 24, targetSdk 36, portrait) for version 0.8.0 (versionCode 14) was exported from the commit the G14 gate ran on and signature-verified (v2 and v3, debug key). `aapt dump badging`: package `com.nerdfoxgames.crickettactix`, the only permission is `VIBRATE` (no internet). sha256 `5a034c578dfe3268acb69286d9f604e02f61a7364fec3c5ce0ec1bb4fb09b331`. It has NOT been installed on a physical device (the CI emulator jobs install and start the debug build on Android 10, 14, 15 and 16), and it is debug-signed, so it is not a release. The export excludes `tests/`, `docs/`, `build/` and `tools/`: without `build/` the screenshots the UI tests write under it were packed into the APK (it was 83 MiB).

## Requirements
- Godot 4.7.1 stable plus its Android export templates (`android_debug.apk`, `android_release.apk`) in `~/.local/share/godot/export_templates/4.7.1.stable/`
- JDK 17 and an Android SDK folder with `build-tools/<ver>/apksigner` and `zipalign`, `platform-tools/adb`, `cmdline-tools/latest/bin/sdkmanager`
- A debug keystore (generate with `keytool`; never commit it)

## Environment without access to dl.google.com
The build used Ubuntu packages instead of Google's SDK downloads: `apt-get install apksigner zipalign adb aapt openjdk-17-jdk-headless`, then a folder shaped like an SDK whose `build-tools/34.0.0/` symlinks `apksigner` and `zipalign`, `platform-tools/adb` symlinks adb, and `cmdline-tools/latest/bin/sdkmanager` is a stub script. The non-Gradle export only needs those tools. Editor settings (`~/.config/godot/editor_settings-4.7.tres`) set `export/android/android_sdk_path`, `java_sdk_path`, `debug_keystore`, `debug_keystore_user`, `debug_keystore_pass`.

## Export
`godot --headless --export-debug Android build/CricketTactix.apk` (the `build/` folder is git-ignored).

A release build needs your own release keystore (kept outside the repository) and `--export-release`; set `export_presets.cfg` keystore fields locally and do not commit them.

## Checks done on the APK
`apksigner verify` (v2, v3 OK); `aapt dump badging`: see the status line at the top (package, version, the single VIBRATE permission, `screen.portrait`, native code arm64-v8a and armeabi-v7a).
