# QUALITY MASTER (persistent audit state: read this first after any context reset)

Mandate: the "Master Quality Excellence and Continuous Improvement Mandate" plus its addendum (independent validation, real player experience, quality control). Rounds: 1 Discovery, 2 Core integrity, 3 Product experience, 4 Stress and regression, 5+ independent audits until the exit criteria hold.
Rule that governs everything here: **a 9+ score is earned by evidence, never declared.** Anything not measured is UNVERIFIED, not 9.

## Status at a glance (update every round)
| Item | State |
|---|---|
| Current round | 5 (independent re-audit of 0.4.0 plus simulation round) |
| Overall weighted score | **7.5 / 10** (see `QUALITY_SCORECARD.md`; target 9 not met) |
| Dimensions at 9 or above | 0 of 10 |
| Dimensions UNVERIFIED for lack of a device or testers | Performance and Android, Audio and feedback, human side of Gameplay, UI and Visual |
| Known critical or major defects | 0 open (all found so far fixed, see `DEFECT_REGISTER.md`) |
| Last full gate on current source | **G7-sims at 9bf68a3: all 5 stages PASS, 32 of 32 summary rows PASS** (evidence/G7-sims). Source unchanged since. NOTE: run the gate with the Bash tool's run_in_background; `nohup`/`setsid` jobs die when a turn ends |
| Last CI | green on 9bf68a3 (6 jobs: Android 10, 14, 15, 16 emulators, APK checks, tests) |

## Where things are
| Need | File |
|---|---|
| Scores with evidence and round-to-round comparison | `QUALITY_SCORECARD.md` |
| Module-by-module audit findings | `AUDIT_REGISTER.md` |
| All defects (QA-D001..D029 and tooling T-xx) | `DEFECT_REGISTER.md` |
| Test cases, results, unverified areas | `TEST_COVERAGE.md` (generated from the latest evidence folder) and `TRACEABILITY_MATRIX.md` |
| Change history for quality work | `CHANGELOG_QUALITY.md`, `CHANGELOG_AUDIT.md` |
| Raw evidence per gate | `evidence/<label>/` (G1..G6 so far) |
| Earlier sign-off report (0.4.0) | `FINAL_QA_REPORT.md` |

## How to resume after a reset (do these in order)
1. `git status`, `git log --oneline | head`; read this file, `QUALITY_SCORECARD.md`, the OPEN list below.
2. `export PATH=/home/user/godot47/bin:$PATH`; `godot --headless --import`.
3. Quick regression: `tests/all.sh quick` (about 12 min). Full gate: `tests/qa_full.sh <label>` (about 2 hours) detached with `setsid nohup ... < /dev/null &`; never edit `src/` or `tests/` while it runs; commit before it (the mutation harness edits and restores source).
4. Playtest by the UI: `godot --path . --rendering-driver opengl3 -- --drive=1 --matches=1 --style=player --shots=<dir>` under xvfb (saves what a player sees; developer-only flags).
5. Simulations: `tests/sim_career.gd`, `tests/sim_soak.gd` (modes focus, resume, profile, worlds), `tests/rating_sweep.gd`, `tests/experience.gd`.

## OPEN list (unresolved, ordered)
1. **No physical Android device**: frame rate, touch feel, haptics, audio, battery, heat, low storage are unmeasured. Blocks Performance and Audio scores. Owner action: install the APK on a phone; see `docs/DEVICE_TEST_PLAN.md`.
2. **No human playtest**: comprehension, fairness, fun, replay intent are unobserved. Owner action: 3 to 5 unfamiliar players, unguided, 20 minutes each (protocol in the scorecard).
3. Difficulty ladder measured (40 matches per cell, equal teams, user bats first): reading the odds wins 88%, 80%, 80%, 58% and random tapping 65%, 55%, 48%, 30% at difficulties 0 to 3. Ordered and skill-rewarding; Easy is forgiving by design (owner may want it harder). Sample is small (+/- 15 points).
4. Career balance (ladder pace, rating effect) is measured by simulation, not felt by players.
5. Independent reviewer: no second reviewer or separate session has audited this work. This is the largest process risk.
6. Not built: international tours, calendar, key-moments mode, transfers, contracts, injuries, real names and clubs (rights; owner decision).
7. Release signing, store listing and privacy-policy contact address (owner).
8. Setup team-pick step lists all eight teams twice with a faint selected state (UI polish, low).

## Change-control rules (from the addendum)
Every change needs a documented weakness, an expected benefit, a verification method and a regression result. No redesign of a working component without a measurable reason. Stop polishing when the benefit is negligible or the risk exceeds it.
