# Audit change log

Every change made under the QA mandate, in commit order (oldest first), with the reason and the evidence. Game rules were not changed silently: the two behaviour changes that a player can see are marked **visible**.

| Phase | Commit | Change | Why | Evidence |
|---|---|---|---|---|
| P0 | (baseline) | No code change. Full gate run on the v0.3.4 code | A reference point before any audit change | `evidence/B0-baseline-v0.3.4/` |
| M1 | 18fa837 | Evidence archiver `tools/qa_archive.sh`. Removed 8 dead functions, 2 unused inner classes, 2 scratch scripts | Dead code hides defects; one scratch script had a hard-coded path | B0, QA-D011 |
| M2 | 9c9c8f1 | Cup: NRR formula, table tie-break, forfeit balls, leaders keyed by id. Damaged profile is set aside and reported | QA-D001, D002, D003, D010, D012 | `evidence/defects/QA-D001-nrr/` |
| M3 | bebbece | `tests/qa_modules.gd` (daily, career, achievements, challenges, settings, data, profile). Daily clock rollback, career records from full matches only, best bowling shown (**visible**: new "BEST BOWLING" row), "Fifer" renamed "Four-for" (**visible**), XI validation | QA-D005..D009 | qa log |
| M3b | b00e057 | Suite self-check: a declared check that did not run is a FAIL. Dead-button check in the layout audit. Mutation harness | T-01, T-02 | `evidence/qa_mutation_run1.log`, `audit_selftest_dead_button.txt` |
| M4 | 5c83737 | Finished-but-unrecorded match is recorded at launch (**visible**: result screen opens after a kill at the last ball). Kill-9 journey. Recovery checks Q-REC-01..08. `CT_TRACE_SAVES` (env var, off by default). `--drive=resume` bot | QA-D004 (P1) | `evidence/defects/QA-D004-lost-final-result/`, `evidence/journey6-kill-resume/` |
| M5 | 069c152 | UI journeys against the real app (`tests/journeys.sh`), architecture checks (Q-ARCH), setup-screen checks (Q-SETUP), traceability generator `tools/qa_trace.py`, orchestrator `tests/qa_full.sh`, mutations M16-M26 | Coverage of the eight journeys and of the modules not yet covered | gate evidence |
| M6 | c529438 | Scoreboard and scorecard accuracy (Q-ACC), commentary grid (Q-COMM), overlay and pause checks (Q-OVL, Q-HOW). Commentary names a wicket that falls on a wide or no-ball and runs completed before a run-out (**visible**). A no-ball run-out is drawn as an extra in the over strip (**visible**). Frame-time and draw-call sampling in the UI bot | QA-D014, D015 | `evidence/defects/QA-D014-commentary-omits-wicket/` |
| M7 | 3164b31, 4646d02 | CI-breaking line-number mutation fixed; layout audit hardened; commentary for wicket-on-extra shortened; best-bowling tie check; mutations repaired; gate G1 (qa-mutation stage FAILED, explained) and G2 (all stages PASS) | T-07, T-08, T-09, QA-D016 | `evidence/G1-*`, `evidence/G2-*` |
| M8 | (final commit set) | Match-screen scenery baked into one texture (**not visible**, same picture; 1946-2993 -> 134-179 draw calls), draw-call budget in the gate, version 0.3.5 (code 9), CHANGELOG, `docs/.gdignore`, generated traceability matrix, the five QA documents | QA-D017, QA-D013 | `evidence/perf_drawcalls_before_after.txt`, `evidence/G4-*` |

| M9 | 2ea845c..1371bfd | Player-perspective round (tasks A, I, H, B, C, D, J): odds on screen and a measured rating effect, content quality, UI clarity, roster editor, Captain and Player Career, tips. 66 new checks (Q-ODDS, Q-CONT, Q-UX, Q-ROST, Q-LIFE), 20 new mutations | QA-D019..D023 | `evidence/G5-*`, `evidence/G6-*` |

## What was not changed

* Calibration constants, ratings, outcome probabilities, difficulty behaviour: unchanged. The calibration bands were re-measured in every gate (see TEST_COVERAGE).
* No dependency, permission, network access or telemetry was added. Q-ARCH-01/04/07 and mutations M20-M23 check this.
* Version number and APK: not changed by this phase until the final gate is green (see FINAL_QA_REPORT).
