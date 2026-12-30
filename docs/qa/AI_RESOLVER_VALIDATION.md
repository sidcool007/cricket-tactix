# AI versus resolver: validation

Question: does the AI choose its batting intent, delivery and field using the same probabilities the resolver really produces?

## What each function does (read from `src/engine/resolver.gd`)

| | `resolve()` (what happens) | `expected()` (full model) | `probs()` (the AI's old model) |
|---|---|---|---|
| Fielding sectors | one sector sampled by `sector_weights` | all 8, weighted by `sector_weights` | the 3 likeliest only |
| Batter execution | `eq` drawn from a normal with `exec_spread` | integrated out (5-point Gauss-Hermite; 3-point when `fast`) | none: execution fixed at neutral |
| Wides | sampled (`pw`), ball re-bowled | excluded | excluded |
| No-balls and free hit | sampled (`pn`); free hit changes the dismissal chances | uses the context's `free_hit`; the chance of a no-ball itself is not included | same |
| Batter, bowler, delivery, line, tactic, intent, field, format tempo | all used | all used | all used (through `dist`) |
| Dismissal kinds | `_wicket` picks the kind | W includes run-outs | W includes run-outs |
| Cost per call (this container) | n/a | 460 us (full), 290-320 us (fast) | 85-95 us |

AI decisions that used `probs()` before this change: `AI.intent_values` (the batting intent), `AI.choose_delivery` and `AI.choose_field`. Nothing else
in `src/` called it. Decisions that do not use probabilities (bowler choice, Test declarations, follow-on, quick heuristic AI) are unchanged.

## Experiment (`tests/ai_resolver.gd`, fixed seeds, reproducible)
For live mid-match positions (match seed 7000+k, played with the quick AI to a chosen ball), every batting intent against the bowler's likely deliveries
is evaluated with each model and with 1,500 calls of the real `resolve()` (wides left out). Run:
`godot --headless --script tests/ai_resolver.gd -- 24 1500 T20` (and `H100`).

| | T20 (24 states, 560 cells) | The Hundred (24 states, 605 cells) |
|---|---|---|
| Distance to observed, `probs()` (L1 over dot/1/2/3/4/6/W) | 0.087 | 0.076 |
| Distance to observed, `expected()` | 0.043 | 0.043 |
| Sampling noise alone (two independent observed samples) | 0.060 | 0.059 |
| Wicket probability error, `probs()` / `expected()` | 0.0067 / 0.0045 | 0.0060 / 0.0042 |
| Error in expected runs off the bat, `probs()` / `expected()` | 0.085 / 0.034 | 0.071 / 0.037 |
| Best intent differs from the observed best, `probs()` | 8 of 24 (33%) | 4 of 24 (17%) |
| Best intent differs from the observed best, `expected(fast)` | 4 of 24 (17%) | 2 of 24 (8%) |
| Mean value lost by following the model, `probs()` / `expected(fast)` | 0.0388 / 0.0061 | 0.0092 / 0.0025 |

Reading it: the noise-only distance (about 0.06) is the distance between two independent samples, so a model that is exactly right sits at about
0.06 / sqrt(2) = 0.042. `expected()` measures 0.043: indistinguishable from exact. `probs()` is about twice that: it is measurably wrong, mostly in
expected runs (it ignores the batter's execution spread and all but three fielding sectors), and following it chose a different best intent twice as
often and lost between 3.6 and 6.4 times more state value.

Limits of this evidence: one run of 24 states per format (the intent-disagreement counts are small and carry wide uncertainty; the distance figures over
560-605 cells are the firmer result); only T20 and the Hundred, only the batting-intent choice (delivery and field choice use the same models but were
not ranked separately); the "observed best" is itself estimated from 1,500 samples per cell.

## Decision and change
The difference is material, so the AI now judges every strategic choice on `Resolver.expected(c, true)` (`AI._pr`, `AI.prob_model = "full"`). The 3-point
version was used because the 5-point costs 1.6 times more and the benchmark shows the 3-point result is already within noise. The old model stays selectable
(`AI.prob_model = "quick"`) so the benchmark can be repeated. Decision cost rises about 3.3 times per probability call (about 90 to 300 us here); the AI
makes on the order of 100 such calls for a field choice, so about 30 ms per field decision on this container. **Not measured on a phone.**

## Unverified and still to do
- ODI, T10, T5 and Test were not benchmarked; difficulty levels not compared on identical states (Phase C).
- No-ball frequency is in neither model (small, about 0.5% to 1%).
- The effect on AI strength and match balance is covered by the strategy sweeps and the calibration checks in `tests/all.sh`; results are in `CHANGELOG_QUALITY.md`.
