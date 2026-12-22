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
