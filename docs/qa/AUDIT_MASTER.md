# Audit master

Audit of Cricket Tactix 0.3.4 to 0.3.5 under the "complete audit, repair and quality assurance mandate". Method for every module: inspect, reproduce, diagnose, correct, test, regression-test, re-inspect. Nothing in this document is a PASS unless an executed result for it exists in `docs/qa/evidence/` (the final evidence set is `G4-v0.3.5-final`); anything else is marked UNTESTED or limited, with the reason.

## Scope

In scope: everything the mandate lists that exists in the product: menu and navigation, match setup (T20/T10/T5), the match engine and rules, the match screen with its overlays, results and scorecards, Quick Match, Bowling flow, Tactix Cup, Challenges, Daily Challenge, interrupted-match recovery, career and statistics, achievements, settings, How To Play, teams and player data, AI, persistence, performance, Android build.
Out of scope (mandate): online multiplayer, real-player database, colour-blind mode, screen-reader/TalkBack, DLS, rain, Test and ODI, auctions, custom field placement.

## How the evidence is organised

| What | Where |
|---|---|
| Full gate runs: summary, every log, rules report, contact sheets, SHA-256 manifest | `docs/qa/evidence/<label>/` (`B0` baseline of v0.3.4, `G1` first gate on the new code, `G2` and `G3` intermediate, `G4` final) |
| Before/after output for each defect found | `docs/qa/evidence/defects/<id>/` |
| Check that can fail (defects re-introduced one by one) | `evidence/G4-*/mutation/` |
| Requirement matrix computed from the evidence | `TRACEABILITY_MATRIX.md` (`tools/qa_trace.py`, self-test in `evidence/trace_selftest.txt`) |
| Command that runs everything | `tests/qa_full.sh <label>` (one run: about 35 minutes on 4 cores) |

## Module status

"Executed evidence" lists check IDs that appear in the archived logs of the final gate. Status words: **VERIFIED** (executed checks pass), **VERIFIED (limits)** (passes, with a stated limit), **UNTESTED** (cannot be tested in this environment).

| Module | Inspected | Executed evidence | Status |
|---|---|---|---|
| Menu and navigation, Android Back | screens, router, back handling in `main.gd` and `Game.back()` | chaos soak 3,001 random actions with Back injected on about 10% of them, 0 soft-locks; Q-OVL-03 (Back in a match); CI emulator runs (3-button navigation, relaunch) | VERIFIED. Gesture navigation on a real phone UNTESTED |
| Match setup (T20, T10, T5, difficulty, teams, venue, XI, order, captain, keeper) | `setup_screen.gd` | Q-SETUP-01..08 (the real screen object, real buttons' handlers, configuration compared with the engine state) | VERIFIED |
| Match engine and rules | `cricket_match.gd`, `resolver.gd`, `rules.gd` | 13,630 unit checks; 65 rule/design requirements (R-*); fuzzer 100 matches; Q-ACC-01..11 | VERIFIED |
| Dismissals, extras, free hit, strike rotation, over completion, innings transitions, chase end, Super Over | same | R-FH-*, R-FLOW-*, R-END-*, R-TIE-SUPER-OVER, Q-ACC-* (24 matches, 48 innings, 542 overs, 211 wickets reconciled ball by ball) | VERIFIED. DLS/rain out of scope |
| Bowling flow (bowler choice, repertoire, quota, bouncer limit, field presets) | `ai.gd`, `field.gd`, match screen overlay | R-BOWL-*, R-FIELD-*, Q-OVL-01, Q-OVL-02, journey J1 (94 BOWL and 15 START OVER presses through the UI) | VERIFIED |
| Match screen, overlays, pause, scoreboard text | `match_screen.gd` | Q-ACC-11 (live scoreboard text equals independent computation in 40 real states), Q-OVL-01..03, layout audit 89 screens, 0 errors | VERIFIED |
| Result and scorecard | `result_screen.gd`, `game.gd` | Q-ACC-01..09 (scorecard equals the ball log), Q-CAR-03 | VERIFIED |
| Commentary | `commentary.gd` | Q-COMM-01 (68 combinations), R-COMM-TRUTH, R-COMM-VARIETY | VERIFIED. Defect QA-D014 fixed |
| Quick Match journey | whole flow | J1 on the real app, then the saved profile read back from disk | VERIFIED |
| Tactix Cup | `tournament.gd` | Q-CUP-01..11, `cup_integrity.gd`, J3 (a whole Cup through the UI, achievement and trophy count checked on disk) | VERIFIED. Defects QA-D001/2/3/12 fixed |
| Challenges | scenarios, stars | Q-CHAL-01..05, R-META-STARS-*, J4 (all 8 through the UI, career unchanged) | VERIFIED |
| Daily Challenge | `streak.gd`, `game.gd` | Q-DAILY-01..08, J5 (real GO button, state identical after relaunch) | VERIFIED. QA-D006 fixed |
| Interrupted match, kill, restore | `save_store.gd`, `game.gd` | Q-REC-01..08, `journey_kill.sh` (4 real SIGKILL and relaunch cases) | VERIFIED. QA-D004 (P1) fixed |
| Career, stats, achievements | `game.gd` | Q-CAR-01..10, Q-ACH-01..05, J7 | VERIFIED. QA-D007/8/9 fixed |
| Settings (mute, volume, hints, effects, reset) | `settings_screen.gd` | Q-SET-01..06 (state, persistence, bus effect), J7 (settings survive relaunch) | VERIFIED (limits): haptic output UNTESTED, it needs a device |
| How To Play | `how_to.gd` | Q-HOW-01, Q-HOW-02 (content equals the product, first-run and reopen paths) | VERIFIED. Readability on a phone not tested by people |
| Teams and player data | `content.gd` | Q-DATA-01..07 (8 fictional teams, unique players, valid XIs, venues) | VERIFIED. Rights position: fictional content only, no real names |
| AI | `ai.gd` | R-AI-NO-PEEK, R-AI-LEGAL-ACTIONS, R-DIFF-*, `ai_substitutions` counter, Q-REC-08 (preparation deterministic after restore), exploit sweeps (smart 37% vs best fixed 13%; best fixed bowling 30% vs hint 70%) | VERIFIED |
| Calibration | `resolver.gd` constants | 150-match calibration inside every band (8.07 runs/over, dot 41.3%, boundary 15.9%, 5.98 wkts/innings, chase win 54%); experience guardrails | VERIFIED against the project's own bands. Real-match data comparison not done |
| Persistence, schema versions, damaged files | `save_store.gd` | Q-PROF-01..05, Q-ARCH-09, R-PERSIST-*, Q-REC-05..07 | VERIFIED |
| Architecture, configuration, privacy | repository | Q-ARCH-01..09 (no network code, engine free of UI, 2 autoloads, VIBRATE only, portrait, no local paths, no secrets, dev hooks inert, versioned saves) | VERIFIED |
| Animation, audio, haptics | `field_view.gd`, `sfx.gd`, `haptics.gd` | animation timing in the pacing probe (T20 27.8 min at 5 s thinking), no script errors in 3,000-action soak, audio bus state in Q-SET-* | Output quality UNTESTED (needs eyes, ears and hands on a device) |
| Performance | profiling | draw calls per frame before/after (QA-D017); AI decision cost (`evidence/perf_probe_v0.3.4.txt`: 17 ms per AI ball on this CPU); CI emulator cold start and memory (CI logs) | VERIFIED (limits): software-renderer and CPU numbers only. Frame rate, thermal, battery on a phone UNTESTED |
| Android build | export, APK | CI: debug APK builds, `check_apk.sh` release invariants, installs and runs on Android 10, 14, 15, 16 emulators (cold start, save/resume across a kill, pause/resume, monkey storm) | VERIFIED on emulators. Physical device UNTESTED. Release signing not done (out of scope) |

## Eight journeys

| # | Journey | Executed by | Result (see `G4-*/journeys/summary.txt`, `journey6-kill-resume/summary.txt`) |
|---|---|---|---|
| 1 | Quick Match | `journeys.sh` J1 | PASS |
| 2 | Bowling | J1 (bowling flow pressed through the real overlays), Q-OVL-01/02, R-BOWL-* | PASS |
| 3 | Cup | J3 | PASS |
| 4 | Challenges | J4 | PASS |
| 5 | Daily | J5 | PASS |
| 6 | Interrupted match | `journey_kill.sh`, 4 cases | PASS |
| 7 | Career and settings | J7 | PASS |
| 8 | Failure recovery | Q-PROF-02/03/05, Q-REC-05..07 (damaged and torn files), mutations M12 and M16-M19 | PASS |

## Requirement traceability

The matrix is **generated**, never typed: `tools/qa_trace.py` reads each requirement's check IDs from `trace_matrix.txt` and looks them up in the archived results. A requirement whose check did not run is `NOT RUN`, a failing check is `FAIL`, and only a requirement that says it cannot be tested here is `UNTESTED`. `evidence/trace_selftest.txt` shows the generator reporting a flipped result, a deleted result and a flipped journey in a tampered copy. Current result: see `TRACEABILITY_MATRIX.md` (all rows PASS except two rows marked UNTESTED: a physical phone, and release signing).
