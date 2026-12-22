# Handoff for Claude Code

Read `CLAUDE.md`, `SSOT.md`, `README.md`, then this file. Latest work is on branch `feat/m5b-ui-spec` (stacked on M1-M5; PR #1 covers M1-M3).

## Run it
- Godot 4.4.1 (GDScript). Tests: `godot --headless --path . --script res://tests/run_tests.gd` (about 98.5k checks, ~110 s).
- UI smoke (full match through the real screen): `godot --headless --path . --script res://tools/ui_smoke.gd`.
- Screenshots (needs xvfb): `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tools/ui_shot.gd -- /tmp/shots` (use `--resolution WxH` for other sizes; the script may hang at the end, kill it).
- Play: open the project in Godot and press Play (main scene `scenes/main.tscn`).
- Android: CI workflow `android-debug-apk` builds a debug APK (artifact `cricket-tactix-debug-apk`). Not yet tested on a device.

## Hard-won rules
- The engine is authoritative; UI only presents resolved events. Replay uses a decision log, so any new randomness must come from a seeded stream that replay reproduces (the AI uses its own RNG).
- Changing `intent_base` or the resolution model means regenerating `data/ai/resource_v1.json` with `tools/gen_resource_dp.gd`, then re-checking `docs/calibration.md` numbers.
- GDScript: use explicit types for Dictionary values (`:=` fails), re-read a file before editing, no duplicate variable names in one scope; a parse error in a test file hangs the runner.
- GitHub here: GraphQL is blocked, so use REST (`gh api repos/sidcool007/cricket-tactix/pulls ...`) and `git -c push.negotiate=true push`.
- Never commit keystores or secrets. Release signing needs the owner's keystore (not set up).

## State
Done: engine, player model, local AI (no API cost), calibration pass (band-fitted, not validated data), playable UI (menu, XI, toss, match, scorecard, pause, result, autosave/resume), broadcast ground and HUD, debug APK in CI.
Verified: tests, UI smoke, screenshots at 1280x720 and 2400x1080. Not verified: any device, touch, performance, audio.

## Next (owner delegated full autonomy)
1. Tactics panel (field preset preview, bowling plan) and a commentary panel, per `docs/` spec in the owner's UI/UX document.
2. Splash and main menu; ODI/Test shown as "coming later".
3. Audio and haptics (original or licensed only), settings with volume, accessibility (font scale, colour-blind-safe intents).
4. Device validation of the APK, profiling, safe-area checks.
5. Then leagues, seasons, captain career, manager career; real calibration data and licensing review before real names.
Decisions: proprietary licence; Android landscape, arm64, min API 24.
