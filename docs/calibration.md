# Calibration (M4)

Method: batch simulation of AI-vs-AI (normal difficulty, balanced conditions, fictional nations), because the game is played by decisions, not by a fixed policy. Run `godot --headless --path . --script res://tools/sim_runner.gd -- --matches N --seed S --ai normal`. After any change to `intent_base` or the model, regenerate `data/ai/resource_v1.json` (see match-engine.md).

## Reference bands (approximate, public sources; NOT a validated dataset)
Sources consulted: ESPNcricinfo "Numbers Game" T20I phase analyses (over-wise run rates, dot%; death overs about 9-10 rpo, middle about 7.3 rpo since 2012), Crickether T20I top-5 powerplay about 7.2 and middle about 6.7 rpo (since 2016), ESPNcricinfo/Dan Weston boundary-percentage articles (team boundary rates about 15-21%). These cover different eras and competitions; modern men's T20I scoring is likely higher. Bands below are therefore deliberately wide.

| Metric | Band | Result (110 matches, seed 77) |
|---|---|---|
| Avg innings total | 135-160 | 150.7 |
| Runs per over | 7.2-8.3 | 8.00 |
| Dot % | 35-41 | 39.7 |
| Fours % | 9-12 | 9.9 |
| Sixes % | 4-6.5 | 5.4 |
| Wickets per ball | 0.045-0.06 | 0.051 |
| Death rpo highest of the phases | yes | 8.56 vs 8.32 PP, 7.53 middle |
| Chase success | 45-60% | 57.3% (40% on a 40-match seed: sampling noise) |

Run-rate sits near the top of its band; per-phase run rates (PP 8.3, middle 7.5, death 8.6) are above the cited powerplay and middle figures. Death premium is smaller than the 9-10 rpo in older data.

## What changed
- `intent_base` reshaped: fewer dots, more fours, fewer sixes per intent.
- New `phase_mult` model table (powerplay fielding restrictions raise fours, death overs raise sixes and cut dots, middle overs slow rotation). Applies in resolution and in the AI's expectations.

## Limits
- No ball-by-ball licensed dataset was used, so this is band-fitting, not statistical validation. No claim of realism beyond "plausible T20 shape".
- Seed-to-seed variation at 40 matches is large (chase success swung 40-57%); use 100+ matches.
- Segmentation by bowler type, ability and conditions is still unchecked.
