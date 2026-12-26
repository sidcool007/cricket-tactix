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
- 16 KB page size: checked on the v0.3.1 APK (Godot 4.7.1 templates): the arm64-v8a libraries (`libgodot_android.so`, `libc++_shared.so`) have 0x4000-aligned LOAD segments. The armeabi-v7a library is 4 KB aligned, which the Play requirement does not cover (32-bit). Not checked: the zip-level alignment of a release-signed AAB/APK, because no release build exists yet.

## Added by the v0.2.3 audit
- Text sizes were checked by reading code and screenshots on a desktop renderer, not on a phone. The new 20 px floor is a judgement from the canvas-to-dp ratio, not a measured legibility test.
- On the bowling screen the pitch is smaller than on the batting screen (about 250 px tall) to keep every control inside the bottom safe margin. A phone with a very large system font or display scaling may still crowd it.
- Save files are checksummed (SHA-256) but not signed, so a determined player can edit and re-checksum them. Acceptable for a single-player game with no leaderboard or purchases; revisit if either is added.
- Daily-challenge streaks use the device clock, so changing the clock can fake a streak. Cosmetic only.
- Abandoning a Quick Match does not record a loss (by design: no penalty). Cup matches count a forfeit as a loss, and Restart is hidden in the Cup.
- The armeabi-v7a (32-bit) build has never been run anywhere; it is the same code and engine, but only arm64 and x86_64 have been exercised.
- On the CI emulators (software GL) Godot logs shader-link errors about a 261 uniform-vector limit at engine start. Not seen to break anything functionally, but never checked on a real GPU; a very low-end phone with a similar limit is a possible risk.
- The emulator autotest takes 104 s (Android 10) to 399 s (Android 15) because of software rendering. Real-phone frame rate is unmeasured.
- Accessibility is partial: text floor, 48 dp-class targets and a Calm effects toggle exist; there is no screen-reader support and no colour-blind palette. The five intents are told apart by number and position as well as colour, but this has not been checked with a colour-blind player.

## Fixed in the v0.3 brief, phase 1 (2026-12-25)
- **SIM OVER bypassed a decision.** At the end of its over the match screen picked the next over's bowler and field for the player before stopping. Fixed: SIM OVER logic now lives in `src/app/sim_over.gd`, hands control back before any next-over decision and cannot start before the bowler is chosen. Regression: `test_sim_over` (12 matches, every over, both sides).
- **Bowler selection mutated the match before confirming.** The bowler overlay wrote to the engine on open (auto pre-selection) and on every tap. Fixed: the choice is local until START OVER, where the engine re-validates quota and last-over rules; a refusal keeps the overlay open with an explanation.

## Reviewed in the v0.3 brief, left as is
- A save that fails its checksum (and has no good `.tmp`/`.bak`) is treated as "no saved match": the resume card simply does not appear and no message explains why. Writes themselves are atomic and tested (flipped bits, truncation, short write), and a failed write warns once ("Could not save progress").
- Setup is already the three-step MATCH / TEAMS / SQUAD flow, the Tactix Cup already offers PLAY MATCH and SIMULATE, and the help overlay is reachable from the menu "?"; the brief's redesign of these is not done beyond spacing fixes (menu logo no longer touches the captain card).
- Not validated on a physical device (frame rate, haptics, audio balance).

## Android launcher re-launch behaviour (found by CI, v0.3.4)
- Starting the app from the launcher while it is already running (the same intent a launcher icon tap sends: `MAIN`/`LAUNCHER`, flags `NEW_TASK|RESET_TASK_IF_NEEDED`) makes the stock Godot 4.7.1 Android template destroy and force-quit the engine on the Android 10 emulator (log: "Engine already initialized", "Destroying Godot Engine", "Force quitting Godot instance"). Android 14 and 16 simply resume the activity. Impact: tapping the icon again in the background can restart the game on some Android versions; the match is saved after every ball and resumes from the menu. Not fixable without a custom Android build template; not tested on a physical device.
- Random edge swipes from the Monkey stress tool become the system Back gesture; Back twice within two seconds on the home screen exits the app by design. CI now uses 3-button navigation for the storm and logs the app's own exits (`APP_EXIT ...`), so a deliberate exit is told apart from a crash.


## Open items after the 0.3.5 audit
- No physical device has been used: touch feel, haptics, audio output, gesture navigation, real frame rate, heat, battery and low-storage behaviour are untested.
- Every Android emulator launch logs 4 "Program linking failed" GL messages (also in 0.3.4). The app renders and all checks pass; the cause is unexplained and may be specific to the software GL.
- QA-D016: one gate run reported four "text ellipsised" layout warnings that could not be reproduced afterwards. Hardened, not proven fixed.
- Draw calls per frame and the AI cost were measured on a server CPU / software renderer only.
Full list: `docs/qa/DEFECT_REGISTER.md` (section "Known issues and limitations").
