# Known issues and limitations

Honest list. Nothing here is hidden behind a pass mark in docs/TESTING.md.

## Not verified on a real device
- **No physical Android device was available.** The container has no KVM, so emulator evidence comes from the GitHub Actions workflow in `.github/workflows/ci.yml` (install, cold launch, self-driven match, restart persistence, background/resume, 3,000-event touch storm, crash/ANR scan). It is green on Android 10, 14, 15 and 16 emulators (docs/TESTING.md). That is emulator evidence only: a real phone has not run this build.
- Frame rate, battery, thermals and touch latency on mid-range phones are unmeasured. Desktop renderer numbers are in docs/TESTING.md and are not a promise about phones.
- Haptics and audio were checked numerically (peaks, loop seams, NaN) and by code review, not by ear or by hand.

## Reported crash (v0.1.0): probable causes, not confirmed
1. `Input.vibrate_handheld` was called on boundaries and wickets with no `VIBRATE` permission in the export. Fixed: permission declared, every haptic call goes through `Haptics` which checks the setting and the platform.
2. About 12 sounds were synthesised in GDScript during the splash screen, a long blocking loop that can trigger an ANR on slower phones. Fixed: sounds are pre-rendered OGG files loaded in a few milliseconds.
3. A pause-menu Hints toggle during the toss called `_hud()` with no innings. Fixed with a guard (found by the chaos bot).
4. On Godot 4.4.1 the emulator job crashed on Android 10 (engine initialised twice in one process) and failed on Android 16 (shader link). Upgrading to Godot 4.7.1 fixed both in CI.
The original report came from a device log nobody has seen, so these remain hypotheses; the fixes are verified only on emulators.

## "3 scored 1" (v0.1.0)
Working as modelled but wrong for players: intent 3 resolved to a single run almost three times as often as three. The outcome table was rebalanced so each of 1, 2, 3 is its own most likely scoring result (enforced by `test_intent_fidelity`). Intents are still not guarantees: a 3 can be a dot, a single, a boundary or a wicket.

## Engine
- Team and player data are fictional and procedurally generated; no real-world calibration data exists. Calibration targets are plausible T20 bands, not measured ones.
- No DLS, no Test or ODI rules, no custom fielder placement (presets only), no online play.
- Dismissal mix (run-outs about 12%) is above real T20 averages.

- Death-over scoring is below the powerplay (see docs/CALIBRATION.md).
- One stray `Label` node is orphaned per match (a few hundred bytes); source not yet found.

## Security and integrity
- Saves are checksummed (SHA-256) and written atomically, which protects against corruption, not against deliberate editing: a rooted user can edit XP or stats. There is no online component, leaderboard or purchase for that to affect.
- The daily challenge uses the device clock, so changing it can skip ahead (affects only the optional streak).
- Release builds are not debuggable; the in-app autotest trigger needs run-as access to the app's private folder, which only debuggable builds allow.

## Presentation
- Godot has no Android accessibility server in this version: no screen-reader support.
- Text floor is 16 canvas px (about 9 dp on a typical phone): legible but small in dense tables.
- The release APK is not built or signed. Debug APKs are signed with a throwaway debug key kept outside the repo.
- Export templates for Godot 4.4 are not 16 KB page-size aligned (Google Play requires that from Godot 4.5 onwards).
