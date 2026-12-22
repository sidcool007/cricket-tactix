# Test strategy and results

## Layers
| Layer | Tool | What it proves |
|---|---|---|
| Engine invariants | `tests/run_tests.gd` | Scorecard consistency over 60 matches (T20/T10/T5): batter runs + extras = total, bowler/over accounting, wickets vs dismissals, FOW, quotas, result margins. Determinism (same seed → identical state). Save/restore mid-match equals an uninterrupted run. Repertoire validity, bouncer limit, free-hit rules, field legality for every preset in and out of powerplay, super over. |
| Smoke | `tests/smoke.gd` | A complete AI-vs-AI match with the full AI. |
| Calibration | `tests/calibrate.gd` | Aggregate distributions (see CALIBRATION.md). |
| Exploit checks | `tests/strategies.gd`, `tests/bowl_strategies.gd` | No fixed batting intent or fixed delivery beats state-aware play. |
| UI end-to-end | `--drive` (`src/app/drive_bot.gd`) | A bot presses real buttons: setup wizard → toss → 40 overs of intents and deliveries → innings break → result. Catches wiring and lifecycle bugs. |
| Visual | `tests/shot.sh` | Renders any screen/state to PNG for review. |

## Latest recorded results
See the "Results log" at the bottom; update it whenever calibration or the engine changes.

## Not yet covered (honest gaps)
- No Android build, device, soak, thermal or battery testing. No profiling of release builds.
- No automated touch-ergonomics or accessibility testing (colour-blind safety, font scaling).
- UI tests exercise one scripted path; edge flows (pause mid-animation, app backgrounding, low storage) are implemented but only partly exercised.
- Statistical realism is checked against stated T20 target ranges, not against real match data.

## Results log

### 2026-12-22 (portrait build)
| Check | Command | Result |
|---|---|---|
| Engine and UI-logic tests | `godot --headless --script tests/run_tests.gd` | 11,643 checks, 0 failures (re-run after the coach change) |
| UI-driven T20, portrait 720x1280 | `--drive=1 --matches=1 --scale=6` | Completed: 226 presses, 7-run win, no script errors |
| Calibration, 400 T20 matches | `tests/calibrate.gd -- 400` | 8.10 runs/over, 39.6% dots, 17.7% boundaries, 6.04 wkts/inn, chase win 50.0%, about 85 ms/match. Details in CALIBRATION.md |
| Batting exploit check, T10, Pro, 30 matches | `tests/strategies.gd -- 30 10 2` | always1 0%, always2 3%, always3 33%, always4 37%, always6 33%, random 23%, smart 47% |
| Bowling exploit check, T10, Pro, 30 matches | `tests/bowl_strategies.gd -- 30 10 1` | Concede 65 to 89 runs across policies. Coach hint 83% win (was 87% before it was made non-optimal). No dominant fixed delivery |

Not run: a Legend-level T20 batting sweep (stopped to restart at smaller scale), Android device tests, release-build profiling.

### 2026-12-22 (balance sweep and restyle)
| Check | Result |
|---|---|
| Engine tests after the predictability rule, with new daily-streak and read-rule tests | 11,609 checks, 0 failures (the count varies slightly with the random path of the generated matches; it was 11,643 before) |
| Batting sweep, full T20, 24 matches, Veteran and Legend | See CALIBRATION.md. Fixed intents lose clearly. Always-4 fell from 162 to 113 average runs |
| Bowling sweep, full T20, 24 matches, Veteran | Varying deliveries beat any repeated one. Coach hint 54% against 50% for a random mix |
| Calibration, 400 matches | 8.05 runs/over, 39.7% dots, chase 49.2% |

### 2026-12-22 (spread and strength pass)
| Check | Result |
|---|---|
| Engine tests | 12,189 checks, 0 failures |
| UI-driven Tactix Cup (`--drive=cup`) | Full cup completed through real buttons: 9 user matches, 2,145 presses, stage `done`, no script errors (run before the spread fix). Re-run after it: 8 user matches, 2,116 presses, margins 13 runs, 9 wkts, 98, 55, 8 wkts, 2 wkts, 8 wkts, 7 wkts, no script errors |
| Spread and strength probes | See CALIBRATION.md |
