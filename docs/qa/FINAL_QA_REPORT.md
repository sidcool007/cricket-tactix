> **Update (2027-01-02): gate G14-final passed on the final audit pass (version 0.8.0; evidence commit `966a6c8`).** Evidence `docs/qa/evidence/G14-final/` (read `NOTE.txt`). All eight rows pass, including two new guardrail rows (commentary variety, individual statistics): 13,635 unit checks, 65 spec requirements, 225 module checks, every format's calibration bands, sweeps and soaks, UI bots, layout audit (121 screens, 0 errors), real-app and kill -9 journeys, 108 of 108 planted defects caught. The gate found one weak test (M57 against Q-ASSIST-01: an ordering-only check let a near-equivalent bug through after the batting retune), now fixed and recorded with the failed first run. Changes: studio card and splash on the floodlit ground, more commentary wordings, a Test batter that follows the difficulty level (K-07), fewer runaway hundreds (K-09), dead code removed, K-08 and E1 decided as accepted. Still not done: emulator jobs run in CI only, physical-device validation, a human playtest, release signing, the privacy-policy contact address, the official playing conditions, and the open items K-06, K-08, K-09 (ducks) and E1.
>
> **Update (2027-01-01): gate G13-final passed on the source with the UI overhaul, compressed saves and the explainability fix (evidence commit `53b37e5`; `src/` is identical to `cea7cce`).** Evidence `docs/qa/evidence/G13-final/` (read `NOTE.txt`). It supersedes G12, which predates all of that. All eight gate rows pass: 13,671 unit checks, 65 spec requirements, 224 module checks, format fuzzer and referee, calibration and replayability guardrails, sims, exploit sweeps and soaks, UI bots, layout audit (121 screens, four sizes, 0 errors), real-app and kill -9 journeys, 107 of 107 planted defects caught and 3 of 3 engine defects caught. The first attempt failed (three rows plus five hidden module failures, caused by the redesign and one real strictness gap in the new save compression, all fixed) and one mutation was retargeted after the redesign made it dead code; both are recorded in the note. New records: `docs/qa/PERFORMANCE_SECURITY.md`, `REPLAYABILITY.md`, `EXPLAINABILITY.md`, `STATISTICS_CREDIBILITY.md`; new defect QA-D039 (fixed) and open finding K-09. Still not done: the four emulator jobs were not re-run locally (CI only), physical-device validation, a human playtest (nobody has judged the new look or the numbers), release signing, the official playing conditions, and the open items K-06 to K-09 and E1.
>
> **Update (2026-12-31): gate G12-final passed on the latest source (commit `6c919f9`).** Evidence `docs/qa/evidence/G12-final/` (read `NOTE.txt`). It supersedes G11, which predates the fix to the full AI's field choice (the seeded choice was close to random at every difficulty; now Rookie 19%, Pro 23%, Veteran 32%, Legend 47% equal to the best preset in T20). All checks, simulations, sweeps, soaks, UI bots, journeys and kill/resume journeys pass; 105 of 105 re-introduced defects are caught; module QA 222 checks. Still not done: physical-device validation, a human playtest, release signing, the official playing conditions, and the open items K-06, K-07, K-08 and E1 in the defect register and exploit report. This is evidence of correctness and consistency against the project's own rules, not a quality score: none is awarded.
>
> **Update, correctness programme (2026-12-30): gate G11 passed.** Evidence `docs/qa/evidence/G11-correctness/` (read `NOTE.txt` first: the gate ran in parts and one mutation test had to be corrected). Source head `48b1c91`. What changed since G10: the Hundred's ends and strike change every ten balls, a bowler bowls at most two sets in a row, a tied Hundred is settled over five balls; the AI judges its choices on the same probability model the resolver uses; saves are checked for impossible cricket and an impossible save is set aside and reported; scorecards are reconciled after every ball; a referee replays every format. Results: all checks, simulations, journeys and kill/resume journeys pass; 104 of 104 re-introduced defects caught; the module QA re-run on the final commit is recorded in the NOTE. **Still not done:** physical-device validation, a human playtest, release signing, verification of the official playing conditions (`FORMAT_RULES.md` "verify" cells), career and tournament statistics reconciliation, and a broader AI and fielding benchmark (the adaptive field choice showed no benefit over fixed presets). This is evidence of consistency and correctness against the project's own rules, not a quality score: no score is awarded here.
>
> **Update, 0.7.0 (versionCode 13): gate G10 passed.** Evidence `docs/qa/evidence/G10-formats-calendar/` (read `NOTE.txt` first: the gate ran in parts, and the earlier attempts that failed are explained there). 13,678 engine checks, 65 spec requirements, 217 module checks, 240-match format fuzzer, calendar and career sims, UI bots for ODI, Hundred, Test and Cup: all pass; 97 of 97 re-introduced defects caught. Still not done: physical-device validation, a human playtest, release signing, and the privacy-policy contact address. The Hundred changes ends every 5 balls (real rules: 10), Test is a flat 72 overs a day without weather, bad light or reviews, and format numbers are calibrated to wide bands only. The sections below describe 0.4.0.

# Final QA report: Cricket Tactix 0.4.0 (versionCode 10)

Evidence set: `docs/qa/evidence/G6-v0.4.0/` (gate run at commit 6d9d570; the source has not changed since: later commits touch tests, tools and documents only). Raw outputs, checksums and the exact commands are in that folder; `TRACEABILITY_MATRIX.md` and `TEST_COVERAGE.md` are generated from it. Earlier rounds: `G4-v0.3.5-final` (the 0.3.5 audit), `G5-A-odds`. Defects: `DEFECT_REGISTER.md` (QA-D001..D023). The report for the 0.3.5 audit is kept in git history (commit f11de7a).

## 1. Sign-off recommendation

| Question | Answer |
|---|---|
| Do the engine, scorekeeping, saves, careers and the new screens behave as specified, as far as executable checks can show? | **Yes.** Every stage of the gate passes (section 4). |
| Fit to hand to testers as a debug build on real phones? | **Yes.** |
| Fit for a public store release? | **No, not yet.** No physical phone has been used; there is no release signing; the privacy policy still needs your contact address; nobody has yet played the new modes for hours, so their balance (how fast the ladder climbs, how strong the rating effect feels) is set from measurements, not from players. |

## 2. What changed in this round (player-perspective update)
Odds shown for every shot and delivery (and checked against 40,000 resolved balls); a measured rating effect; invented content with ages and potential; clearer picker, result and menu; roster editor; Captain Career and Player Career over four leagues; one-time tips. Details: `CHANGELOG.md`, `docs/CAREER.md`, `docs/CALIBRATION.md`.

## 3. Defects found in this round
Five product defects and two tooling defects (`DEFECT_REGISTER.md`): the old name pools could form real cricketers' names (QA-D019, P2); the player could not see their chances (QA-D020, P2); and three faults in the *new* career code caught by the new checks or by looking at a screenshot: signing a prospect silently failed (QA-D021), the training focus was cleared before it was applied (QA-D022), and a created all-rounder often never played (QA-D023). Tooling: two checks that could not catch the defect they were written for (found by re-introducing it), and a guardrail whose sample was too small and failed once on a healthy build.

## 4. Tests executed (all numbers from the archived G6 run)

| Suite | Executed | Passed | Failed |
|---|---|---|---|
| Engine unit and invariant checks | 13,678 | 13,678 | 0 |
| Rule and design requirements (R-*) | 65 | 65 | 0 |
| Module checks (Q-*, 20 areas: Cup, Daily, career, achievements, challenges, settings, data, profile, recovery, architecture, setup, accuracy, commentary, overlays, odds, content, clarity, roster, career ladder) | 146 | 146 | 0 |
| Engine fuzzer | 100 random matches | no violation | 0 |
| Re-introduced defects (the checks must fail) | 54 (51 module, 3 engine) | 54 caught | 0 missed (2 of them in a documented re-run after stale patterns were refreshed, see `evidence/G6-v0.4.0/NOTE.txt`) |
| Journeys through the real app (J1, J3, J4, J5, J7, saved profile read back) | 5 | 5 | 0 |
| SIGKILL then relaunch then resume | 4 | 4 | 0 |
| UI chaos soak (random taps, Back, pause/resume, resizes, kill/restore; now includes the career screens) | 3,001 actions | 0 soft-locks, 0 violations, 0 touch targets under 82 px | 0 |
| Layout audit (clipping, overlap, size, off-screen, dead buttons) | 101 screens at 4 sizes | 0 errors | 0 |
| Calibration (150 matches) | 8.3 runs/over, 40.4% dots, 16.6% boundaries, 5.8 wickets/innings, chase win 53.3% | inside the bands | 0 |
| Close-finish and other experience guardrails (500 matches) | close finishes 28.8% (floor 25%) | all pass | 0 |
| Exploit sweeps | smart batting 27% vs best fixed 13%; best fixed bowling 20% vs coach 50% | no dominant fixed strategy (the margins are smaller than in 0.3.5: 37 v 13 and 30 v 70) | 0 |
| Draw-call budget (600) | 101 screens, worst 226 | | 0 |
| GitHub Actions on Android 10, 14, 15, 16 emulators + APK checks + tests (commit 6d9d570) | 6 jobs | 6 | 0 |

Failures that occurred during the round (nothing hidden): the QA mutation stage of this gate reported 2 stale patterns; the first G6 attempt failed the close-finish guardrail at 24.2% (n=120) on a build whose true value is about 28.5%; an earlier attempt failed the odds matchup check at 1.79 against 1.8 after the content rewrite, which led to a stronger matchup weight; an auto-mode safety check once blocked the mutation harness until the work was committed. Each is in `DEFECT_REGISTER.md` or `docs/CALIBRATION.md`.

## 5. Performance
| Measurement | Result | What it is, and is not |
|---|---|---|
| Draw calls per frame | 101 audited screens, worst 226; match screen about 150 | Batching count under a software renderer; not a frame time |
| Odds maths | about 30 ms for a batting or bowling panel, about 20-60 ms for the bowler picker on this server CPU | A phone CPU may be several times slower: never measured there |
| Career season rollover | instant for ranking, a few hundred milliseconds for 480 players | server CPU |
| Emulator cold start, memory | see `evidence/G4-v0.3.5-final/ci/emulator_perf_excerpt.txt` (0.6 to 1.2 s, 185 to 238 MB PSS) | software-rendered emulators |

Not measured at all: frame rate on a phone, GPU time, battery, temperature, storage use of a long career (the career file is a few hundred kilobytes).

## 6. Remaining limitations
1. **No physical device** (touch feel, haptics, audio, real frame rate, heat, battery, low storage).
2. **The new modes are unplayed by people.** The ladder's pace and the rating effect are measured, not felt. Team differences are deliberately small (best beats worst about 58%) because a larger spread costs close finishes (`docs/CALIBRATION.md`).
3. Player Career: you are always selected; the AI captain gives your bowler every second over; there are no contracts, injuries, transfers or tours (`docs/CAREER.md`, "Not built").
4. The roster editor edits the eight base teams; career leagues keep their own invented names.
5. Every emulator launch logs 4 GL "Program linking failed" messages (also in 0.3.4); QA-D016 (one unreproduced layout warning) is hardened, not proven.
6. Name pools are invented and checked against a best-effort list of famous surnames: a guard, not a legal clearance.
7. Release signing, store listing, rights-cleared real content and the contact address for the privacy policy are not done.

## 7. Build and install results
| Item | Result |
|---|---|
| Local debug build | `build/CricketTactix.apk`, 83230889 bytes, SHA-256 `0cd20a2ef558ebbaaccd3f9da4b26453902dee5b0ce52f4e11dd6c9bf0c5275a`, package `com.nerdfoxgames.crickettactix`, versionName 0.4.0, versionCode 10, ABIs arm64-v8a and armeabi-v7a, permission VIBRATE only |
| `ci/check_apk.sh` | passed |
| Signature | verifies with APK Signature Scheme v2 and v3. **Debug certificate, not a release build.** |
| In-game version label | v0.4.0 (screenshot of the menu from the same tree); Q-ARCH-10 keeps it equal to the build version |
| Install and run | CI installs and runs the CI-built debug APK of commit 6d9d570 on Android 10, 14, 15 and 16 emulators (cold start, a scripted match, kill and resume, monkey storm): passed. This local file was not itself installed on a device. |

## 8. Reproduce
```
tests/qa_full.sh <label>        # about 90 minutes now: all.sh full, journeys, kill journeys, both mutation harnesses, archive with checksums
python3 tools/qa_trace.py docs/qa/evidence/<label> > docs/qa/TRACEABILITY_MATRIX.md
python3 tools/qa_coverage.py docs/qa/evidence/<label> > docs/qa/TEST_COVERAGE.md
```
