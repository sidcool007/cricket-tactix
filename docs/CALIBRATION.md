# Calibration methodology and results

## Method
`tests/calibrate.gd -- N` plays N complete AI-versus-AI T20 matches (quick heuristics for both sides, deterministic seeds)
and reports aggregates. Knobs live in `Resolver.CAL` and are overridable on the command line (`key=value`).
Targets are broad T20 ranges, not a fit to a specific dataset. **No real match data has been used or validated against.**

| Knob | Value | Effect |
|---|---|---|
| `offset` | 21.0 | Global batter-versus-bowler balance |
| `b4`, `b6` | 0.80, 0.85 | Boundary conversion scalars |
| `w` | 0.55 | Wicket scalar |
| `fit` | 0.5 | Scales the delivery-versus-intent fit term. At 1.0 a single delivery policy (short ball, good length) beat the AI by far too much. |
| `death` | 8.0 | Late-innings batting bonus (final quarter) |

## Result at current settings (400 T20 matches, quick AI both sides)
runs/over 8.10 · dots 39.6% · boundaries 17.7% of balls · 13.2 fours + 5.5 sixes per innings · 6.04 wickets per innings ·
4.2 wides + 0.71 no-balls per innings · chase win 50.0% · first innings all out 17.2% · phase run rates: powerplay 8.84, middle 7.54, death 8.36.

Per intent (batting ball outcomes): 1 → 0.80 runs/ball, 2.4% wicket; 2 → 1.04, 4.4%; 3 → 1.36, 5.7%; 4 → 1.62, 6.1%; 6 → 1.87, 11.1%.
Higher intents pay more and cost more wickets, as intended.

## Exploit check (fixed bowling policies, T10, Pro, 40 matches, before `death` knob)
Concede spread across policies is now about 71 to 92 runs, down from about 102 to 188 at `fit` = 1.0. The coach-hint oracle still concedes least; hints exist only on Rookie and Pro.
Batch results at the final settings are in the TESTING.md results log.

## Known issues
- Death-over scoring (8.4 runs/over) is still below typical real T20 death overs; chase win 50% is plausible but unvalidated.
- Second-innings averages are skewed by early chase finishes.
- Sample sizes are small for the exploit checks (30 to 40 matches per policy). Treat differences under about 10% as noise.
- Nothing here claims realism; it only shows the distribution is in a plausible range and that no tested fixed policy is dominant.
