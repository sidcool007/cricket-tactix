# Defect register

Severity: **P0** crash, data loss on the normal path or unplayable. **P1** serious loss of a player's progress or a broken core flow. **P2** wrong game information or rules behaviour that a player can notice. **P3** minor wrong value, edge case or latent fault. **P4** hygiene.
"Regression test" names the check that fails when the defect comes back. Where the table says *mutation-proven*, `tests/qa_mutation.sh` (or `tests/mutation_check.sh`) re-introduces the defect and the named check was observed failing (log in `docs/qa/evidence/`).
Evidence for the defects found in this audit is in `docs/qa/evidence/defects/<id>/`: `before_fix.txt` is the failing output of the new check on the unfixed code, `after_fix.txt` the passing output after the fix.

## Defects found and fixed in this audit

| ID | Sev | Module | Description | Reproduction | Expected / actual | Root cause | Correction | Regression test | Status |
|---|---|---|---|---|---|---|---|---|---|
| QA-D001 | P2 | Cup | Net run rate understated six-fold | Play any Cup round; compare table NRR with runs/overs by hand | Team scoring 100 off 20 overs, conceding 80 off 20 = +1.0 per over; table showed +0.1667 | `tournament.gd` divided by 6.0 after balls had already been converted to overs | `(f - a2) if x.bf > 0 and x.ba > 0 else 0.0` | Q-CUP-03, Q-CUP-04 | Fixed, mutation-proven, evidence `defects/QA-D001-nrr/` |
| QA-D002 | P3 | Cup | Order of teams level on points and NRR depended on array sort stability | Two teams equal on points and NRR | Stable, documented order (lower team index first) | No final tie-break key | Tie-break by team index | Q-CUP-05 | Fixed |
| QA-D003 | P3 | Cup | A forfeited Cup match diluted both teams' NRR | Leave a Cup match and confirm forfeit | Forfeit counts as a loss with no balls; actual: 120 balls each added | Forfeit result carried the full quota of balls | `ra_balls = rb_balls = 0` | Q-CUP-06 | Fixed |
| QA-D004 | **P1** | Recovery | A finished match was lost if the app was killed between the final-ball checkpoint and the result being recorded | Kill -9 after the last ball; relaunch | Result recorded once and shown; actual: "resume" not offered, career matches 0, orphan save file | Result recording happened only on the result screen | `Game.recover_finished_match()` records it once at launch and opens the result | Q-REC-01..04, journey kill-at-finish; mutation M16, M17 | Fixed, evidence `defects/QA-D004-lost-final-result/` |
| QA-D005 | P2 | Data / Setup | XI validation accepted duplicates and indices outside the squad | Hand-made XI with a repeated player | Rejected with a reason | `validate_xi` checked only size and keeper | Checks uniqueness and range | Q-DATA-07, Q-SETUP-04 | Fixed |
| QA-D006 | P3 | Daily | Day streak could be farmed by moving the clock backwards | Complete Daily, set clock back a day, complete again | Streak unchanged; actual: incremented | `==` comparison on the day number | Uses `>=` for done-today and for streak continuation | Q-DAILY-03 | Fixed, mutation-proven |
| QA-D007 | P3 | Career | Career highest score included Challenge innings | Play a Challenge with a big innings | Career `best` ignores scenario matches | No mode filter | Only non-scenario matches count | Q-CAR-06 | Fixed |
| QA-D008 | P3 | Career | "Best bowling" was never recorded or shown | Take wickets in a match | Best figures stored and shown | Feature absent | `best_fig`, `best_fig_name`, row on the Stats screen | Q-CAR-07 | Fixed |
| QA-D009 | P3 | Achievements | "Fifer" awarded at four wickets | Take four wickets | Fifer needs five | Threshold `>= 4` | Achievement renamed "Four-for" (the threshold the game actually used) and shown as such | Q-ACH-03 | Fixed (renamed, behaviour documented) |
| QA-D010 | P2 | Profile | A damaged profile file was silently replaced by a blank career | Corrupt `profile` file; launch | Player told; damaged file set aside | Load returned defaults without a signal | Quarantine + `profile_damaged` flag + menu notice shown once | Q-PROF-02, Q-PROF-03, Q-PROF-05; mutation-proven | Fixed |
| QA-D011 | P4 | Hygiene | Dead functions, two unused classes, two scratch scripts (one with a hard-coded path) | Static scan | None remain | Left over from refactors | Removed (diff reviewed) | Q-ARCH-* (no local paths), dead-button scan | Fixed |
| QA-D012 | P3 (latent) | Cup | Cup top-scorer and top-wicket leaders were keyed by player *name* | Two players with one name | Keyed by player id | Name used as key | Keyed by id | Q-CUP-09 | Fixed |
| QA-D013 | P3 | Docs | SSOT.md and docs stale (status, text size, check counts, achievement count) | Read the docs against the code | Docs equal the build | Not updated after later rounds | See CHANGELOG_AUDIT; updated in this audit | Q-ARCH-09 checks the figures that can be checked mechanically | Fixed |
| QA-D014 | P2 | Commentary | A dismissal on a wide or no-ball was narrated as a plain wide/no-ball: wicket not mentioned (stumped or run out off a wide, run out off a no-ball). A run-out after completed runs omitted those runs | Resolve a stumping off a wide: text said only "Wide!" | Text names the wicket and the extra | Commentary tested `kind == "wide"` before looking at the wicket | Wicket narrated first, extra and completed runs appended | Q-COMM-01 (68 combinations: 10 then 2 failures before the fix, 0 after); mutation M29, M30 | Fixed, evidence `defects/QA-D014-commentary-omits-wicket/` |
| QA-D019 | P2 | Content / rights | The built-in name pools contained real cricketers' surnames (e.g. Southee, Latham, Neesham, Bracewell, Brathwaite) and first names that could combine into real people ("Tim Southee" was a possible draw). Found by reading the pools as a player would, not by any earlier check | Read `Content.NAMES` | Invented names only | Pools were built from half-real name lists | New invented pools, unique surname per squad, best-effort deny list | Q-CONT-01, Q-CONT-02 | Fixed (a deny list is a guard, not a legal clearance) |
| QA-D020 | P2 | Gameplay information | The player could not see their chances of a six, a four, a single or a wicket, nor how a bowler matched up against the batter; ratings changed the odds only about 1.6x between extremes | Play a match | Odds visible; weak batter v elite bowler in real trouble | Design gap | Real odds on tiles, ODDS table, bowler picker; mismatch weight and team-tier compression (trade-off measured) | Q-ODDS-01..07, Q-UX-02 | Fixed; strength of the effect limited by the close-finish guardrail (docs/CALIBRATION.md) |
| QA-D021 | P3 | New code (career) | `Career.replaceable` could never choose a player (score started at -1, young high-rated players score below it) so signing a prospect failed silently. Found by looking at the off-season screenshot ("REPLACES " with no name) | Off-season screen | Names the player who would leave | Wrong initial value | Start at minus infinity | Q-LIFE-07, Q-LIFE-12 | Fixed |
| QA-D022 | P2 | New code (player career) | The training focus was cleared before the rollover applied it, so training did nothing | Choose POWER, finish a season | Power rises | Order of two statements | Cleared after the rollover | Q-LIFE-17 (failed first), mutation M49 | Fixed |
| QA-D023 | P2 | New code (player career) | An all-rounder or lower-order created player batted in only 30% of matches and sometimes never played at all | Play 10 matches | Plays in nearly every match | Batting position by rating, bowler chosen by the AI captain | Number three for batters, keepers and all-rounders, number eight for bowlers, captain gives his bowler every second over | Q-LIFE-20 (failed first) | Fixed |
| QA-D018 | P3 | Menu / build | The menu showed "v0.3.4" on the 0.3.5 APK (the label reads project.godot, only the export preset had been bumped). Missed by my audit; found later by playing the menu as a user | Open the menu of the 0.3.5 APK | Label equals build version | Two version sources | project.godot bumped; Q-ARCH-10 compares the two | Q-ARCH-10 (failed before the fix, passes after: `evidence/defects/QA-D018-version-label/`) | Fixed in source; the 0.3.5 APK already sent still shows 0.3.4 and needs a rebuild |
| QA-D017 | P2 | Performance / match screen | The match screen issued about 2,000 to 3,000 draw calls per frame (menu: 147). The stadium scenery (about 1,800 crowd dots, arcs, boards) was re-submitted as separate canvas commands every frame although it never changes. A risk for mid-range phone GPUs and drivers (not measured on a phone) | Run the match screen with the performance monitor: `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` | Expected: low hundreds. Actual: bat 1965, bowl 2981, field 2993 | Static layer drawn live | Scenery baked once into a texture (SubViewport, UPDATE_ONCE, 2x resolution, shown as one quad) | Draw-call budget (600) over every audited screen in `tests/all.sh`; before/after in `evidence/perf_drawcalls_before_after.txt` (budget check fails on the before numbers) | Fixed (software-renderer count; device frame time still unmeasured) |
| QA-D016 | P3 | Layout audit / match screen | Intermittent: the layout audit reported the last-ball commentary strip ellipsised ("1 of 2 lines") on 4 screens in one gate run. **Root cause not reproduced** (0 of 18 re-runs, also under CPU saturation). Hardened: fixed-seed screenshot content, audit waits for the screen to settle, text box reserves two lines, permanent two-line audit case | Gate run G1 | A two-line sentence fits | Not established | See `evidence/defects/QA-D016-last-ball-text-clipped/NOTE.txt` | audit shot `st_<size>_twoline` | **Hardened, unproven** |
| QA-D015 | P3 | Match screen | In the over strip a no-ball on which a batter was run out was drawn as a legal ball (round) although it does not count | Run-out off a no-ball | Diamond like every other extra | Shape chosen from the *event kind* ("wicket") | Shape also chosen from `legal` flag | Q-ACC-03 (legal-ball accounting) and layout audit | Fixed |

## Defects found and fixed in the earlier rounds of this project (before the audit mandate)

Commit hashes are in `git log`. They are listed so the register is complete; the regression checks are part of the suites that run in every gate.

| ID | Sev | Module | Description | Fix commit | Regression test |
|---|---|---|---|---|---|
| E-01 | P2 | Match | "SIM OVER" could bypass bowler quota and bouncer rules; bowler picker was not transactional (picks applied before START OVER) | 868e770 | R-BOWL-*, Q-OVL-01, Q-OVL-02 |
| E-02 | P2 | Cup | A Cup match could be abandoned for a free retry | 8169d0a | `cup_integrity.gd`, Q-REC-04 |
| E-03 | P3 | Match UI | Over strip showed extras wrongly, stale chips, toast overlap | 6aebeb1 | layout audit, Q-ACC-09 |
| E-04 | P2 | Setup | TEAMS step overflowed; team profile cut off | 746b39d | layout audit (0 errors over 87 screens) |
| E-05 | P3 | UI | Long names overflowed | d7c8fbe | layout audit |
| E-06 | P2 | Meta | Three stars unreachable in some Challenges; speed label said 2.4x; overshoot easing | 3cc0be1 | R-META-STARS-ATTAINABLE-*, R-UI-SPEED-LABELS |
| E-07 | P2 | Engine | Engine silently repaired illegal deliveries instead of refusing them | d7c8fbe | R-BOWL-ILLEGAL-TYPE-REFUSED, R-AI-LEGAL-ACTIONS, `ai_substitutions == 0` |
| E-08 | P3 | UI | Danger text contrast; FIELD offered during the toss; SKIP too small to tap | ae5c495 | R-UI-CONTRAST, layout audit |
| E-09 | P2 | Persistence | A corrupt match save was ignored without telling the player | ae5c495 | R-PERSIST-CORRUPT-REPORTED |
| E-10 | P3 | CI | Android monkey stress was non-deterministic | 019c19c | CI emulator runs |

## Defects in the QA tooling itself (found by the self-tests)

| ID | Description | Detected by | Correction |
|---|---|---|---|
| T-01 | The suite ignored a check that aborted on a script error and still printed "0 failed" | mutation M04 (semi-final pairing was missed) | Suite self-check: a declared check that never ran is reported FAIL |
| T-02 | The dead-button scan passed on any GButton because GButton has its own built-in handler | planted dead button (`deadprobe`) was not flagged | Per-class baseline of built-in handlers subtracted |
| T-03 | Q-CUP-05 passed regardless of the order | mutation run 1 | Asserts the exact order |
| T-04 | Q-CUP-08 used a forged fixture | review | Uses `Tournament.user_fixture` |
| T-05 | Q-ACC-11 left a live match screen running that recorded a result in the middle of another test (silent SCRIPT ERROR) | full-suite run showed a script error that single sections did not | Screen is freed immediately; `all.sh` treats `SCRIPT ERROR` as failure |
| T-07 | The engine mutation check (`tests/mutation_check.sh`) addressed its mutation by a hard-coded source line number; after two dead functions were removed the line moved, 2 mutations were SKIPPED and CI went red (job "Tests and level validation" on c529438) | CI | Pattern-based edit (first occurrence), still reports SKIPPED if the pattern disappears |
| T-08 | Q-CAR-02 (best bowling) could not detect a reversed tie-break: no test data had two spells with equal wickets | mutation M10 was MISSED | Comparison extracted to `Game.better_figures`, Q-CAR-10 tests the tie cases |
| T-09 | Mutations M20-M23 planted a line before `extends` and so did not compile; the harness called that "stayed green" | gate G1 | Harness reports BROKEN when the suite gives no result for the named check; mutations corrected |
| T-10 | Q-ODDS-02 compared a helper's output, not the figures handed to the screen, so a mutation swapping the estimator was missed | mutation M33 | Compares `intent_odds()` against resolved frequencies |
| T-11 | Q-LIFE-15 passed with a wrong card read because the player did not bat or bowl in the sample match | mutation M51 | Uses an all-rounder who really batted and bowled |
| T-12 | The experience guardrail used 120 matches: the close-finish share has about +-4 points of sampling noise there, so the gate failed once at 24.2% on a true value of about 28.5% (floor 25%) | gate G6 first run | 500 matches (about +-2 points) |
| T-06 | Q-REC-06 compared two matches that differed only by a random venue | failing test, investigated | Same explicit venue is passed |

## Known issues and limitations (not defects of this build)

| ID | Sev | Description | Why not fixed |
|---|---|---|---|
| K-01 | P3 | Android 10 launcher re-launch can restart the engine (stock Godot export template behaviour) | Belongs to the export template; documented in `docs/KNOWN_ISSUES.md`; save/recovery makes it lossless |
| K-02 | P4 | Maiden overs about 0.9% of overs | Observation from calibration, deliberately not re-tuned without real-match data |
| K-03 | - | No physical device was available: touch feel, haptics, audio output, thermal and battery behaviour, real GPU frame time are UNTESTED | Environment limitation, see FINAL_QA_REPORT |
| K-05 | P3 (unexplained) | Every Android emulator launch logs 4 "Program linking failed" GL messages (also in the v0.3.4 CI logs; the app renders and passes every check). Cause not investigated: it may be specific to the SwiftShader software GL; whether real GPUs show it is unknown | Cannot be examined without a physical device; first thing to look at in `adb logcat` on a phone |
| K-04 | - | Software-renderer emulators only for Android runs | Environment limitation |
