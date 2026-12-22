# Cricket Tactix

An offline-first Android cricket game focused on credible match simulation, tactical decision-making, intelligent opposition AI, and polished 2D sports-broadcast presentation.

## Current project stage
**M1 complete (engine skeleton):** deterministic T20 match engine, rules/model data, event log, replay, crash-safe checkpoints and a test suite, all running headless. No UI, AI or calibration yet. See `docs/match-engine.md` for exactly what exists and what does not.

## Product direction
- Android; offline-first; single-player against AI at launch.
- T20 as the first complete format; ODI and Test are later extensible formats.
- Five batting intents: 1, 2, 3, 4, 6.
- Contextual, bowler-specific delivery selection.
- Field presets and simulation-driven running/fielding outcomes.
- Match engine is authoritative and independent of presentation.

## Getting started
Stack: Godot 4.4.1 + GDScript ([ADR 0001](docs/decisions/0001-stack.md)). Install Godot 4.4.1, then from the repo root:

```
godot --headless --import
godot --headless --script res://tests/run_tests.gd
godot --headless --script res://tools/sim_runner.gd -- --matches 200 --seed 1
```

Sample squads are fictional (`python3 tools/gen_sample_data.py`).

## Roadmap
M1 engine skeleton (done) → M2 player model (done, provisional numbers) → M3 fielding, dismissals, AI v1 → M4 batch calibration against sourced data → M5 greybox playable match (toss, XI, intents, delivery picker, scorecard) + web playtest build → M6 Android build, save/recovery on device → M7 animation, audio, polish → M8 leagues, seasons, challenges.

## Project instructions
Read [CLAUDE.md](CLAUDE.md) before making changes. Approved product decisions belong in [SSOT.md](SSOT.md).

## Rights and content
Real player identities, likenesses, team/league marks, competition branding, kits, and other protected material require an appropriate rights assessment before commercial release. Public availability is not equivalent to permission.

## Status
Engine tests and a full-match UI smoke test pass locally (headless) and in CI. A playable desktop match UI exists (M5, see `docs/ui.md`). Nothing has been run on an Android device; a debug APK is built by GitHub Actions (workflow `android-debug-apk`; download the `cricket-tactix-debug-apk` artifact from the run and sideload it). The APK build is verified; running it on a device is not yet. Match probabilities are uncalibrated placeholders; no realism is claimed.
## Planned play modes (after the first slice)
Per match, a control dial: **Full control** (every ball), **Stance** (attack/balanced/defend, plays on until changed, pauses on wicket, over end, milestones or a tight finish) and **Sim** (auto-play the whole match). Career wrappers: captain career, then manager career (squad, transfers, finances). Stance and Sim use the same AI as the opposition (M3), and every auto decision goes through the normal decision log, so replay stays exact.
