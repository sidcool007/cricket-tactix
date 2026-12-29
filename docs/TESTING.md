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
- No automated touch-ergonomics or accessibility testing (colour-blind safety, font scaling). TalkBack and a colour-blind mode are out of scope for the current release (owner decision).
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

### Adversarial testing round (APK build, hardening)
Tools added: `tests/fuzz_engine.gd` (random matches driven with legal and illegal inputs, invariants checked after every ball), `ChaosBot` (`--drive=chaos`, monkey tester through the real UI: random presses, double taps, Android back, pause/resume, window resizes, checkpoint comparison), an idempotence check in `DriveBot`, `tests/field_strategies.gd`, `tests/spread_probe.gd`, `tests/strength_probe.gd`, `tests/margin_probe.gd`.

Defects found and fixed:
| Defect | How found | Fix |
|---|---|---|
| `set_bowler` accepted mid-over and reset the bouncer count: 3 bouncers in an over were possible | fuzz | refused once the over has started (`over_started`) |
| Illegal intent (0, 5, 7, 99) crashed inside the resolver; `assert` is stripped in release builds | fuzz | `play_ball` validates phase, bowler and intent and returns `{}` |
| Unknown field preset, delivery type, line or tactic stored without checks | fuzz | validated or sanitised |
| Double tap on BAT FIRST appended a second innings; double tap on START INNINGS likewise; toss could be re-called | chaos | `toss`, `elect`, `start_next_innings`, `continue_after_break` are idempotent; UI handlers guarded |
| Scorecard opened before the toss crashed | chaos | guarded |
| Save write deleted the old save before renaming; a kill in between lost it | code audit | write `.tmp`, verify, keep `.bak`, rename over; `read()` recovers from `.tmp`, live file, `.bak` |
| Save checksum used `hash()` (not guaranteed stable across engine versions) | code audit | SHA-256, version 2, v1 saves still readable, newer versions refused |
| Failed save (low storage) was silent | code audit | one toast per failure streak |
| A finished match could be counted twice (double tap, or kill then resume) including cup progress | code audit | per-match key in `profile.recorded`; completion and forfeit are idempotent; verified at every result screen in quick and cup drives |
| Attacking field took fewer wickets than Balanced while conceding about 20 more runs | field sweep | see CALIBRATION.md |

Results after the fixes:
- Engine tests: 12,208 checks, 0 failures (includes save-recovery cases: truncation, bit flip, leftover `.tmp`, partial `.tmp`, all copies corrupt, 200 random blobs, newer version, v1 compatibility, remove, and checkpoint write time of about 5 ms for a 58 KB state).
- Fuzzer: 150 matches, about 595,000 checks, no violations.
- Chaos: 3 headless runs of 15,000 actions plus 1 rendered run (xvfb, OpenGL) of 3,000 actions, 170 to 196 distinct buttons pressed, 0 script errors, 0 soft-locks, 0 state or checkpoint violations. (Run these with separate `XDG_DATA_HOME` folders when in parallel; sharing one save folder makes the runs corrupt each other.)
- Layout screenshots at 540x960, 720x1280, 720x1560 and 800x1066 (menu, squad setup, match): no overflow or clipping seen.
- AI decision cost on this CPU: about 18 ms per ball at the hardest level. On a mid-range phone this may be several times slower and is an open risk to measure on a device.


### UI/UX brief pass (phases 1 to 3), run on the final tree
| Check | Command | Result |
|---|---|---|
| Engine tests | `godot --headless --script tests/run_tests.gd` | 12,206 checks, 0 failures |
| Engine fuzzer (legal and illegal inputs, invariants every ball) | `godot --headless --script tests/fuzz_engine.gd` | 60 matches, 235,938 checks, no violations |
| Rendered quick-match drive (xvfb, OpenGL, 720x1280) | `godot --rendering-driver opengl3 --resolution 720x1280 -- --drive=1 --matches=1 --scale=8` | completed through real buttons, 228 presses, no script errors, idempotence check ok |
| Cup drive | `godot --headless -- --drive=cup --scale=8` | ran to the end of a first match through real buttons, no script errors (one match only; not a full cup) |
| Chaos (random presses, double taps, back, resize) | `godot --headless -- --drive=chaos --matches=2500 --scale=8` | 2,501 actions, 0 soft-locks, 0 violations |
| Screenshots | `tests/shot.sh` at 540x960, 720x1280, 720x1560, 800x1066 | match (batting, bowling, over start, field sheet, pause), result, setup, cup, challenges, stats, settings reviewed by eye; clipping and overlap fixed where seen |

Not done: no device or emulator run, no frame-rate measurement, no TalkBack (out of scope), no colour-blind simulation, no in-motion review of effects, no usability sessions. The 48 dp rule is enforced in code and checked in screenshots, not with a finger.


## v0.2.0 verification run
All on the final code, headless Godot 4.4.1 on Linux (no device):
| Check | Command | Result |
|---|---|---|
| Engine tests | `godot --headless --script tests/run_tests.gd` | 12,266 checks, 0 failures (includes `test_intent_fidelity`) |
| Fuzzer | `godot --headless --script tests/fuzz_engine.gd` | 60 matches, 236,762 invariant checks, no violations |
| Calibration | `tests/calibrate.gd -- 1000` | see docs/CALIBRATION.md |
| Exploit sweep | `tests/strategies.gd -- 60 20 2` and `... 3` | see docs/CALIBRATION.md |
| Rendered quick match (xvfb, OpenGL, 720x1280) | `--drive=1 --matches=1 --scale=8` | completed through real buttons, 244 presses, no script errors |
| Cup | `--drive=cup --scale=8` | first cup match through real buttons, 279 presses, no script errors |
| Chaos soak | `--drive=chaos --matches=8000 --scale=8` | 8,001 actions, 0 soft-locks, 0 violations, 0 script errors |
| Memory across 5 matches | `--drive=1 --matches=5` | before: orphan nodes +78 per match (objects 2,390 to 3,731); after the fix: objects flat near 2,030, +1 stray label per match |
| Audio files | numeric check of every OGG | no NaN, decoded peak 0.86 or below, loop seams under 0.08 |

Bugs found by this run and fixed: (1) setup squad step leaked about 78 nodes on every render (built both tabs, attached one); (2) pause-menu Hints toggle during the toss called `_hud()` with no innings.

Not run: on-device or emulator testing (no KVM here). The emulator job in `.github/workflows/ci.yml` is the intended source of that evidence.

## Android emulator evidence (GitHub Actions, run 51619665748, commit after the Godot 4.7.1 upgrade)
Job: install the debug APK, cold launch, in-app autotest phase 1 (the app plays a full T20 through its own UI), force-stop and relaunch, phase 2 (the finished match is still in the career), Home and back, three timed cold starts, a 3,000-event random touch storm, crash and ANR scan of this app's logcat.
| Emulator | Result | Cold start (3 runs) | PSS before / after storm | Autotest |
|---|---|---|---|---|
| Android 10, Nexus 5, 1.5 GB RAM, cutout overlay | PASS | 787 / 656 / 722 ms | 181 / 194 MB | phase 1 (262 presses), phase 2 pass |
| Android 14, Pixel 6 | PASS | 761 / 868 / 610 ms | 187 / 201 MB | phase 1 (247), phase 2 pass |
| Android 15, Pixel 6 | PASS | 1228 / 1706 / 1187 ms | 175 / 195 MB | phase 1 (257), phase 2 pass |
| Android 16, Pixel 6 | PASS | 833 / 1060 / 911 ms | 182 / 196 MB | phase 1 (263), phase 2 pass |

History worth keeping: on Godot 4.4.1 the same job failed on Android 10 (SIGILL after "Singleton already exist" errors, i.e. the engine initialised twice in one process) and on Android 16 (canvas shader link failure, then timeout), and passed on 14 and 15. The engine was upgraded to 4.7.1 (the version the studio's other game passes on) and all four pass. One run also failed on Android 15 because Monkey reported a crash of the emulator's launcher, not of this app; the script now only counts this app's own crashes.
These emulators use software rendering on x86_64 CI hosts. They prove install, launch, play, persistence, lifecycle and no crash under a touch storm. They say nothing about frame rate, battery or the feel of the haptics on a real phone.

## v0.2.1 re-verification (death-over weight 32, coin toss, 2x2 delivery grid)
- Engine tests: 12,208 checks, 0 failures. Fuzzer: 60 matches, 237,449 checks, no violations. Rendered UI drive (2 matches, 559 presses): OK, memory flat (about 2,065 objects, 0 orphans).
- Exploit sweep vs the hardest AI, 50 full T20 matches per policy: always-1 0%, always-2 6%, always-3 10%, always-4 6%, always-6 0%, random 20%, state-aware 48%. Small sample (about +/-14 points at 95%): it shows no fixed button is a winning strategy, not precise win rates.

## v0.2.2 re-verification (legibility pass, ball trails, pressure strip)
Engine untouched in this round. Engine tests 12,221 checks, 0 failures (includes the new cosmetic-reward tests). Rendered UI drive: 2 matches, 496 presses, memory flat (about 2,060 objects, 0 orphans). Chaos soak: 3,001 actions, 0 soft-locks, 0 violations, no script errors. Screens viewed: chase HUD, 2x2 delivery grid, Career with trail picker, ball in flight and at the rope.

## v0.2.3 audit round verification
Engine untouched. Engine tests 12,225 checks, 0 failures (adds XP-farming and reward tests). Rendered drives after the 20 px text floor and layout changes: Cup drive OK (240 presses); two chaos soaks of 3,001 actions each, 0 soft-locks, 0 violations, no script errors. Screens re-checked visually at 720x1280, 720x960, 720x1600 and 1080x1440 (menu, match batting and bowling, setup, career, settings, teams, result, cup, credits, challenges, field and pause overlays). Audio: loops confirmed set in code; worst-case stem mix measured at 1.07 peak before the limiter (16 samples over in 19 s), limiter added.

### v0.2.3 emulator investigation (CI bisect, 2026-12-24)
After the audit round (20 px text floor, tighter match cards, limiter, XP, back-to-exit, 32-bit ARM) the Android 14, 15 and 16 emulators started failing "autotest phase 1 did not finish in time", while Android 10 kept passing. What was tried and what it showed:

| Commit / probe | Android 10 | 14 | 15 | 16 |
|---|---|---|---|---|
| `7c2eed2` (previous green) | pass, then one flaky fail on re-run | pass | pass | pass |
| audit round, two attempts (3 jobs re-run once more) | pass | **fail x3** | **fail x3** | **fail x3** |
| probe 1: old UI files restored (non-visual changes kept) | pass | pass | pass | pass |
| probe 2: new layout, text floor back to 16 px | pass | pass | pass | **fail** (244 of ~250 presses at the 240 s limit) |
| audit round restored + 540 s autotest budget | pass 104 s | pass 279 s | pass 399 s | pass 347 s |

Findings, with their limits:
- The limiter, XP change, back handler and 32-bit build are not involved (probe 1 passed with them).
- The failing jobs show GL shader-link errors ("Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)") at engine start, including the engine's own 3D scene shader before any game code runs. The project has no custom shaders or Light2D. Reading the engine source (4.7.1), the failing variants reference large uniform-block arrays. **Since established** (run on `035f049`): all four emulators, including the fast and passing Android 10, log exactly 4 of these errors in the autotest launch, so they are baseline noise from the emulator GPU and not the cause of the slowdown.
- The only deterministic difference is speed. On the software-GL emulator the 20 px floor makes the UI autotest slower (larger glyph quads cost fill-rate on a CPU renderer), and Android 14-16 are 3-4x slower than Android 10 here. Locally (llvmpipe) a whole match is about 9% slower (49.8 s vs 45.8 s for the same seed and scale), not 2x.
- Conclusion: the previous 240 s budget raced a slow software renderer. It is now 540 s (logged as `PERF AUTOTEST ... ms=`), because the check exists to catch crashes and soft-locks. This does **not** prove frame rate on a real phone, and it does not prove real GPUs are free of the shader-limit message; both need a physical device.

### Final emulator run for v0.2.3 (CI run on `035f049`, all four jobs green)
| Emulator | Autotest (presses, time) | Cold start 1 | PSS after 3,000 monkey events | GL shader-link errors |
|---|---|---|---|---|
| Android 10 | 272, 127 s | 1.07 s | 207 MB | 4 |
| Android 14 | 261, 315 s | 0.89 s | 233 MB | 4 |
| Android 15 | 197, 250 s | 0.87 s | 227 MB | 4 |
| Android 16 | 253, 341 s | 0.79 s | 215 MB | 4 |
Phase 2 (persistence after process restart) passed on all four. These are x86_64 emulators with software rendering; they say nothing about frame rate on a phone.
Local gates on the same tree: 12,225 engine checks, 0 failures; full UI-driven match 265 presses, 0 orphan nodes, 2,042 objects; chaos soak 3,001 actions, 0 soft-locks, 0 violations.


## v0.3 brief, baseline run (2026-12-25, Godot 4.7.1, headless, this repo at the Phase 4 commit)

| Command | Result |
|---|---|
| `tests/run_tests.gd` | 13,615 checks, 0 failures (adds SIM OVER and analysis-consistency tests) |
| `tests/fuzz_engine.gd -- 150` | 150 matches, 594,428 invariant checks, no violations |
| `tests/calibrate.gd -- 300 quick` | 168.7 / 152.2 avg innings, 8.10 runs/over, dot 41.1%, boundary 16.0%, 5.94 wkts/inn, chase win 53.7%, 3 ties |
| `tests/strategies.gd -- 40 10 2` (batting, 10 overs, difficulty 2) | always1 2%, always2 12%, always3 20%, always4 20%, always6 15%, random 28%, smart 45% |
| `tests/bowl_strategies.gd -- 30 20 1` | random 70%, good 43%, yorker 50%, short 23%, slower 47%, quick_ai 53%, hint 80% (win % of the bowler) |
| `tests/bowl_strategies.gd -- 30 20 3` (hardest AI) | random 47%, good 10%, yorker 17%, short 7%, slower 13%, quick_ai 40%, hint 60% |
| `tests/field_strategies.gd -- 30 20 2` | adaptive 53%, attacking 50%, balanced 50%, defensive 60%, powerplay 37%, death 50%, spin_attack 50%, boundary 57% |
| `--drive=chaos --scale=10` (3,001 UI actions incl. back, pause/resume, resize) | 0 soft-locks, 0 violations, 160 distinct buttons, 0 touch targets under 82 px tall at 720 wide |

Reading: no fixed batting policy beats the smart one (45% vs a best fixed 20%); on the bowling side no single delivery or field preset is a dominant exploit. N=30 per cell means a standard error of about 9 points, so field-preset differences of up to ~10 points (defensive 60 vs adaptive 53) are noise at this sample; they are not evidence of an exploit. The bowl "random" row at difficulty 1 (70%) is a known weak-AI effect at the easiest level, not a regression (hardest level: 47%).

## One-command suite: `tests/all.sh [quick|full]`
Runs, in order: import/compile, engine unit tests, fuzzer (100 matches), smoke, calibration with explicit bands (runs/over 7.0-9.2, dot 34-48%, boundary 12-20%, wickets/innings 4.8-7.0, chase win 42-62%), the UI bots (full match, Tactix Cup, 3,000-action chaos soak), the 82 px touch-target audit, and a screenshot matrix (menu, setup, cup, challenges, teams, career, settings, result, result analysis, and the five match states at 540x960, 720x1280, 720x1560, 800x1066: 56 images, checked for blank renders, plus contact sheets). `full` adds the batting and bowling exploit sweeps (smart policy must beat every fixed policy). Output: `build/test-report/summary.txt`, logs, screenshots, `sheet_<size>.png`; exit code 0 only when everything passes.
First run (quick, 2026-12-25): 11 of 11 checks passed in about 17 minutes. Limits: screenshots are only machine-checked for being non-blank, so the contact sheets still need a human look; the pass/fail band logic was only spot-checked with a bad number, not by breaking the game; it does not run on emulators (CI does) or a physical phone.

### Mutation check: `tests/mutation_check.sh`
Applies deliberate bugs and requires the suite to go red: (1) an extra run on every four, caught by both `run_tests.gd` (batter runs + extras != total; bowler runs != innings) and the fuzzer; (2) boundary odds doubled, caught by the calibration band (10.5 runs/over against the 7.0-9.2 band). Result 2026-12-25: all three caught; files restored by `git checkout`. A first attempt mutated the wide-ball branch, was not caught, and turned out to be nearly unreachable (a wide whose total is exactly 6), so the script mutates the main scoring path. Runs in CI after the calibration step.


## Testing without a phone: what the suite stands in for (v0.3.4)
`tests/all.sh quick` (about 25 min) or `full` (adds the exploit sweeps). Every item below is automated; none needs a person or a device.

| What a phone playtest would tell you | Automated stand-in | Where |
|---|---|---|
| Do the cricket rules work (extras, strike, free hit, quotas, bouncers, powerplay field, chase end, super over, results) | **Executable rules spec**: 56 requirements, each with an ID, the document section it came from and a real assertion over 24 full AI matches, 900 super-over-hunting matches, refusal cases, save/restore after every ball. Report: `build/test-report/spec_report.md` | `tests/spec_rules.gd` |
| Can I cheat or break it (illegal taps, double taps, stale choices) | Engine refuses illegal deliveries, lines, plans, intents and mid-over swaps (it no longer repairs them); fuzzer with illegal input; chaos bot with 3,000 random UI actions incl. Back, pause/resume, resizes; mutation check | `cricket_match.gd`, `fuzz_engine.gd`, `chaos_bot.gd`, `mutation_check.sh` |
| Is text cut off, is a button covered or too small or off-screen | **Layout audit** on the live scene tree of every screenshot (64 per run): clipped or truncated text, font floor, target size 82 px, overlap, covered-by-another-control (emulated touch routing), off-screen without scrolling | `src/app/layout_audit.gd` |
| What happens with very long names or narrow phones | Same audit with every team and player renamed to worst-case names at 540x960 and 720x1280 | `all.sh` (`long_*` shots) |
| Is it legible | WCAG contrast of the real text/background token pairs (4.5:1) plus the 20 px font floor | `spec_rules.gd`, audit |
| Does it feel too slow or too fast | **Pacing probe** from the game's own animation builder and pause rules: about 234 deliveries per T20, 2.25 s per ball at 1x; at 5 s thinking per ball, T20 about 28 min, T10 14, T5 7 | `pacing_probe.gd`, `pacing.gd` |
| Is it tense or boring | **Experience guardrails** over 120 simulated T20s: close finishes 30%, chases still live with 12 balls left 62%, maiden overs 0.9%, longest dot run 4.7 balls, 1.24 boundaries or wickets per over | `tests/experience.gd` |
| Is there a dominant strategy | Batting and bowling sweeps (`full`) | `strategies.gd`, `bowl_strategies.gd` |
| Does it look right | 64 screenshots incl. contact sheets for human review | `all.sh` |

What it cannot tell you: whether it is fun, whether the animation timing *feels* right, how haptics and audio feel, real frame rate, thumb reach and one-handed comfort, and how a first-time player understands the controls. Those need people and devices (`docs/DEVICE_TEST_PLAN.md`). The experience bands are plausibility guardrails to catch regressions, not evidence of fun.

Observation (not changed, calibration is separate): maiden overs are about 0.9% of overs in the simulation; real T20 is higher, so dot-ball clusters from tight bowling may be under-represented.


## The QA gate and its evidence (0.3.5)
`tests/qa_full.sh <label>` runs, in order: `tests/all.sh full` (21 checks incl. a draw-call budget), `tests/journeys.sh` (five journeys through the real app, saved profile read back), `tests/journey_kill.sh` (real SIGKILL and resume), `tests/qa_mutation.sh` (32 re-introduced defects that named checks must catch) and `tests/mutation_check.sh` (3 engine defects), then archives everything with SHA-256 checksums to `docs/qa/evidence/<label>/`. `tools/qa_trace.py` and `tools/qa_coverage.py` generate `docs/qa/TRACEABILITY_MATRIX.md` and `docs/qa/TEST_COVERAGE.md` from that archive; a requirement whose check did not run is reported NOT RUN, never PASS (self-test: `docs/qa/evidence/trace_selftest.txt`). Results, defects and limits: `docs/qa/FINAL_QA_REPORT.md`.


## Simulations (added in the 0.4.0 simulation round)
Run by `tests/all.sh full` (about 20 minutes of the run, in parallel). Each prints a SUMMARY line with its count of violations; any violation fails the gate.

| Script | What it plays | What it checks |
|---|---|---|
| `tests/sim_career.gd kind=captain|player role=... seeds=N seasons=25` | Whole careers with the real engine, a virtual person signing the best prospect or training a focus each year | After every season: 4 leagues x 8 teams x 15 players, unique ids, attributes 0-100, potential not below rating, valid default XI, a keeper, 13+ different surnames, leagues ordered by strength, the person's player never lost, rank 1-8, season always finishes |
| `tests/sim_jobs.gd policy=ambitious|loyal|rover seeds=N seasons=N` | Whole coach careers (three policies: take every better offer, only the country, always the best offer); the quick AI plays every Cup | After every season: at most one club and one country, no team held twice, post level equals the team's league, meters and reputation inside 0-100, windows cleared in the off-season, a jobless coach always has an offer (including a Club job), no offer for a team he has, a country offer only with reputation 70 and two seasons, a sacking only at confidence 15 or less, saves valid and under 600 KB |
| `tests/sim_cap.gd role=BAT|BOWL|AR|WK seeds=N seasons=N` | Whole player careers taking every captaincy offered | One captaincy per slot, the slot matches the team's league, he captains only the team he plays for, confidence inside 0-100, an offer only to an eligible player, stripped only at confidence 15 or less |
| `tests/format_calib.gd ODI|H100|TEST N quick|full` | Per-format calibration (runs/over, dots, boundaries, wickets, innings average, all-out rate) | Wide bands only; no realism claim, Test is the least validated |
| `tests/fuzz_formats.gd N` | Random matches in every format with a Test referee (follow-on, declarations, days, results) | No rule violation in 240 matches |
| `tests/sim_cal.gd kind=player|coach seeds=N seasons=N` | Whole calendar seasons with several teams: dual duty, clashes, stand-in captains, nothing played without him | 0 violations |
| `tests/sim_soak.gd mode=focus` | Player-career matches (all four roles, T5/T10/T20, four difficulties) with random decisions by the person | Every match finishes, the person is involved, no refused ball, the AI never repaired, scorecards reconcile (cards + extras = score, legal balls, wickets, quota) |
| `mode=resume` | A season killed and restarted from disk at random fixtures | Ends exactly like the uninterrupted season, including the off-season |
| `mode=profile` | 150 matches recorded through the real profile path with double completion and save and reload | Counters, XP, levels, history length, achievements, save round trip |
| `mode=worlds` | AI matches on all 4 leagues and 3 formats | No stall, reconciled scorecards, runs per over 5 to 12 |

Measured on the shipped code (2026-12-28): 12 captain careers and 12 player careers over 25 seasons, 120 focus matches, 240 league matches, 40 profile matches: 0 violations after the fixes in DEFECT_REGISTER QA-D024..D029 (the first runs reported 129 league-order, 25 XI and 6 surname violations and one stalled season).
Runs per over by league and format in the world sim: 7.98 to 9.59 (T5 is highest, as expected), wickets per 100 balls 4.6 to 6.6.


**Gate in parts.** `tests/qa_full.sh <label>` takes more than two hours, so a background job runs it as `PART=1` (all.sh full), `PART=2` (journeys, kill/resume, both mutation stages, archive) and, to re-run only the mutation stages after a mutation was corrected, `PART=3`. The long simulations run in two waves of at most five jobs because nine at once on four cores made them time out.
