# Baseline audit (Phase A of the correctness programme)

Environment: Linux container, headless Godot 4.7.1, branch `claude/kind-edison-9q75zi`. Starting commit `472e5fd` (gate G10 evidence was archived at `03311d6`).
No physical device and no human tester exist in this environment. The repository keeps its quality documents in `docs/qa/`; the brief's `docs/quality/`
names are mapped onto them rather than duplicated (`QUALITY_MASTER`, `AUDIT_REGISTER`, `DEFECT_REGISTER`, `TEST_COVERAGE`, `QUALITY_SCORECARD`,
`CHANGELOG_QUALITY`, `FINAL_QA_REPORT` already exist; this file, `AI_RESOLVER_VALIDATION.md` and `FORMAT_RULES.md` are new).

## Architecture in one paragraph
`src/engine/` is the authoritative, UI-free layer (about 6,000 lines in 24 files): `cricket_match.gd` (state machine, ball resolution into one event
dictionary, saves), `resolver.gd` (outcome model), `ai.gd` / `coach.gd` (decisions), `rules.gd` (format registry), `field.gd`, `pl.gd` (player
model), and the career layers `career.gd`, `cal.gd`, `standing.gd`, `tournament.gd`, `roster.gd`. `src/app/` holds the game singleton, bots and
audits; `src/ui/` the screens. Outcomes come from the engine before any animation (documented in `MATCH_ENGINE.md`).

## Findings from the brief, checked against the current source

| Claim in the brief | Result | Action |
|---|---|---|
| The Hundred swaps ends/strike like T20 at every set | **Confirmed**: strike swapped after each five-ball set; `consecutive` allowed up to 20 balls in a row | Fixed: `Rules.end_balls`, `max_consecutive`; Q-FMT-11; mutations M98, M99. Not yet checked: UI/scorecard wording of an end change |
| `probs()` approximates, `expected()` is fuller; the AI uses `probs()` | **Confirmed and material** (see `AI_RESOLVER_VALIDATION.md`) | Fixed: AI uses `expected(fast)`; `tests/ai_resolver.gd` reproduces the benchmark |
| "T20 figures: 3.38 runs/over, 69.2% dots, 5.2% boundaries, 1.61 wickets/100 balls, average 304" look wrong | **Misattributed**: these are the **Test** row of `docs/FORMATS.md`. T20 is 8.23 / 40.3% / 16.5% / 5.11 / 160.7 | No defect. The Test row is plausible for a Test; still the least validated format |
| The G10 manifest is tied to a different commit and a dirty tree | **Partly confirmed**: the manifest says commit `03311d6` (the last code commit; evidence itself was committed in `a3a2ad4`) and `dirty: 1`, which was the untracked evidence folder itself | Fixed in `tools/qa_archive.sh`: `tracked_files_modified` and `untracked_outside_evidence` are recorded separately, plus environment and start data. `qa_full.sh` should also refuse a dirty tree at start (**still to do**) |
| Draw calls 237 vs 5,148; process time 199-473 ms | **Unverified**: different measurements (per-screen draw calls from the layout audit vs a whole-match automation log). Not reconciled yet | Phase F |
| First-launch retry in the smoke test may hide a failure | **Unverified** | Phase F |

## Defects confirmed so far
| ID | Sev | Where | Summary | Status |
|---|---|---|---|---|
| QA-D031 | P1 | `cricket_match.gd` play_ball (over end) | Hundred: strike swapped after every five-ball set instead of every ten | Fixed, mutation-proven (M98) |
| QA-D032 | P1 | `rules.gd` hundred, `available_bowlers` | Hundred: a bowler could bowl up to four sets in a row | Fixed, mutation-proven (M99) |
| QA-D033 | P1 | `ai.gd` (`intent_values`, `choose_delivery`, `choose_field`) | AI optimised against a model that disagrees with the resolver (best intent differs in 33% of T20 states against 17% with the full model) | Fixed; regression numbers in `AI_RESOLVER_VALIDATION.md` |
| QA-D034 | P3 | `tests/qa_modules.gd` | Check id Q-FMT-10 was used twice in one draft (caught when writing Q-FMT-11) | Renumbered |

## Test inventory (what exists)
13,678 engine checks (`tests/run_tests.gd`), 65 spec requirements, about 250 module checks (`tests/qa_modules.gd`, 21 sections), fuzzers for the
engine and for every format, 99 re-introduced defects (M01-M99), journeys through the real app, kill/resume journeys, UI bots per format, layout audit,
screenshot matrix, long career/calendar/captaincy simulations. The gate (`tests/qa_full.sh`) runs them in parts.

## Not yet inspected in this programme (open for later phases)
Save-state semantic validation (`CricketMatch.valid_save` and its callers); an authoritative per-delivery event record shared by scorecard, commentary and
animation (the event dictionary exists; whether every consumer reads only it is unverified); deterministic replay of a whole match from decisions;
statistics reconciliation against the event history; match-ending edge cases; difficulty fairness; fielding effectiveness; dominant strategies;
Android lifecycle, performance and release signing on real hardware.
