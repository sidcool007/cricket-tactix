# Calibration methodology and results

## Method
`tests/calibrate.gd -- N` plays N complete AI-versus-AI T20 matches (quick heuristics for both sides, deterministic seeds)
and reports aggregates. Knobs live in `Resolver.CAL` and are overridable on the command line (`key=value`).
Targets are broad T20 ranges, not a fit to a specific dataset. **No real match data has been used or validated against.**

| Knob | Value | Effect |
|---|---|---|
| `offset` | 43.0 | Global batter-versus-bowler balance (retuned together with `skill`) |
| `close` | 2.2 | Wicket boost per unit of close-catcher coverage (was a fixed 0.5) |
| `skill` | 0.3 | Compresses the player-skill part of the edge so team and player gaps matter, but do not decide every match |
| `b4`, `b6` | 0.80, 0.85 | Boundary conversion scalars |
| `w` | 0.58 | Wicket scalar |
| `fit` | 0.5 | Scales the delivery-versus-intent fit term. At 1.0 a single delivery policy (short ball, good length) beat the AI by far too much. |
| `death` | 8.0 | Late-innings batting bonus (final quarter) |
| `conf_b`, `conf_r`, `conf_d`, `conf_cap` | 1.6, 0.5, 0.3, 4.0 | A batter's momentum: a boundary, a scoring shot, a dot, and the cap (was 7.0; retuned 2027-01-02, K-09) |
| `settle` | 3.0 | Value of being settled over the first 18 balls (was 5.0; retuned with the cap) |

## Result at current settings (400 T20 matches, quick AI both sides)
runs/over 8.10 · dots 39.6% · boundaries 17.7% of balls · 13.2 fours + 5.5 sixes per innings · 6.04 wickets per innings ·
4.2 wides + 0.71 no-balls per innings · chase win 50.0% · first innings all out 17.2% · phase run rates: powerplay 8.84, middle 7.54, death 8.36.

Per intent (batting ball outcomes): 1 → 0.80 runs/ball, 2.4% wicket; 2 → 1.04, 4.4%; 3 → 1.36, 5.7%; 4 → 1.62, 6.1%; 6 → 1.87, 11.1%.
Higher intents pay more and cost more wickets, as intended.

## Exploit check (final settings, T10, Pro, 30 matches per policy)
Batting, fixed intent every ball (win% / avg runs): always1 0 / 48.7, always2 3 / 60.7, always3 33 / 78.6, always4 37 / 86.6, always6 33 / 77.7 (6.9 wkts), random 23 / 75.0, smart 47 / 96.2. No fixed intent beats the smart policy; spamming 1s or 2s loses almost every match.

Bowling, fixed delivery every ball (runs conceded / user win%): random 74.5 / 70, good length 82.1 / 50, yorker 76.5 / 53, short 88.6 / 43, slower 82.4 / 50, AI quick policy 75.6 / 63, coach hint 66.8 / 83. No single repeated delivery is dominant. The coach hint concedes about 10% fewer runs than random. Its win rate is only weakly above the others and sits within noise at this sample size. After the first run showed the hint at 65.0 / 87, it was changed to a seeded pick among the top three options (40/35/25%), not the single best.

Caveat: "random" bowling winning 70% shows the harness favours the user side generally (the scripted batter policy is stronger than the AI batter's reads), so compare policies against each other, not against 50%.

## Balance sweep, full T20, after the predictability rule (24 matches per policy)
Finding that prompted the rule: before it, fixed "always 4" scored 162 on average at Veteran (42% wins) against 155 (46%) for the smart mix, so one button was nearly optimal. Rule added: a batting side that repeats the same intent gets read by the bowlers (see MATCH_ENGINE.md). It applies equally to human and AI batters and never to intent 1.

After the rule (win% / avg runs). Veteran: always1 8 / 100.5, always2 8 / 107.9, always3 29 / 123.4, always4 12 / 112.7, always6 0 / 73.4, random mix 29 / 139.3, smart mix 38 / 150.0. Legend: always1 0 / 99.1, always2 4 / 105.7, always3 8 / 111.8, always4 4 / 100.2, always6 0 / 58.8, random mix 29 / 131.5, smart mix 38 / 147.4.
Bowling at Veteran (conceded / user win%): random mix 128.0 / 50, good length 154.8 / 29, yorker 142.8 / 38, short 177.5 / 17, slower 152.1 / 33, AI policy 142.2 / 46, coach hint 114.5 / 54. Varying deliveries beats any single repeated one, and the coach is a modest help (about 11% fewer runs than a random mix), not a cheat code.
Re-calibration, 400 matches: 8.05 runs/over, 39.7% dots, 17.6% boundaries, 6.09 wkts/inn, chase win 49.2%, 4 ties, phases 8.78 / 7.51 / 8.24. Sample size 24 per policy: differences under about 15 points are noise.

## Spread and team-strength pass
Problem found by driving a full Tactix Cup through the UI: several wins by 150+ runs. Measured with `tests/spread_probe.gd` (300 AI-vs-AI matches, mixed teams and pitches) the old model gave an innings-total SD of about 55 runs, 24 to 26% of matches decided by 100+ runs and only 7 to 9% close finishes, and `tests/strength_probe.gd` showed the strongest team beating the weakest in 100% of 300 matches. Real T20 is closer to SD 30 to 35 with blowouts of a few percent.
Cause: the exponential skill edge amplified the gap between players and teams. Fix: a `skill` factor on the skill part of the edge (decision effects, repetition and read penalties, stay at full weight), with `offset` retuned.

| Measure | Before | After (skill 0.3, offset 43) |
|---|---|---|
| Innings total SD | 55 | 30 |
| Wins by 100+ runs | 24 to 26% | 2% |
| Close finishes (within 10 runs or 6 balls) | 7 to 9% | 30% |
| Strongest vs weakest team | 100% | 91% |
| Tier 76 vs 70 (teams 0 and 3) | not measured | 78% |
| Tier 71 vs 66 (teams 2 and 5) | not measured | 62% |
| Runs/over, dots, wickets/inn (300 matches) | 8.05, 39.7%, 6.09 | 7.96, 39.8%, 6.0 |
| Chase win rate | 49% | 52.0% over 1,000 matches (the 55% seen at n=300 was noise; margin of error about 3 points at that size) |

Exploit sweep after the change, full T20 at Veteran / Legend, 24 matches (win% / avg runs): always1 0 / 99 and 0 / 99, always2 8 / 119 and 4 / 117, always3 12 / 132 and 4 / 131, always4 21 / 129 and 0 / 124, always6 0 / 92 and 0 / 80, random mix 29 / 148 and 17 / 141, smart mix 38 / 161 and 25 / 156. Bowling at Veteran (conceded / win%): random mix 146 / 58, good length 174 / 42, yorker 160 / 46, short 190 / 17, slower 171 / 38, AI policy 156 / 58, coach hint 134 / 67. Smart play and varied bowling still win; no single repeated choice is competitive.
1,000-match run after the change: 7.93 runs/over, 39.8% dots, 17% boundaries, 5.94 wkts/inn, wides 4.4/inn, no-balls 0.78/inn, inn1 avg 165.3/5.8, inn2 150.6/6.1, 11 ties (about 1%).
Open risk: the 91% strongest-versus-weakest figure may still be high for a league where the best team should lose now and then. Team tiers could be compressed if the Tactix Cup feels predictable.

## Known issues
- Death-over scoring (8.4 runs/over) is still below typical real T20 death overs; chase win 50% is plausible but unvalidated.
- Second-innings averages are skewed by early chase finishes.
- Sample sizes are small for the exploit checks (30 to 40 matches per policy). Treat differences under about 10% as noise.
- Nothing here claims realism; it only shows the distribution is in a plausible range and that no tested fixed policy is dominant.


## Fielding pass (adversarial testing round)
`tests/field_strategies.gd` plays the human bowling side with ONE fixed field preset for every over against the AI's adaptive field, same bowling mix. First result (Veteran and Legend, 30 matches): the Attacking preset took FEWER wickets than Balanced (5.2 vs 6.6 and 5.8 vs 7.3) while conceding about 20 more runs, so it was a trap option. Cause: it had no deep fielders, so every aerial shot became a boundary; boundary weight grew and diluted the wicket share. Close-catcher coefficient alone could not fix it (tried 1.6 and 3.5 at n=40 and n=120, still below Balanced at Legend).
Change: Attacking gets a deep Long-on (replacing Mid-on; still legal in the powerplay with at most 2 outside the circle), `close` coefficient 2.2, and `w` 0.55 to 0.58 to keep wickets per innings at about 5.9.
Result at n=120 per cell (conceded / wickets): Veteran Attacking 167.6 / 6.9 vs Balanced 166.0 / 6.4; Legend Attacking 170.6 / 6.9 vs Balanced 165.8 / 6.8. Attacking now concedes a few more runs for a few more wickets: a gamble, not a trap and not dominant.
Recalibration (400 matches): 7.98 runs/over, 39.6% dots, 16.8% boundaries, 5.89 wkts/inn, innings totals 164.9 / 151.1. Spread probe (300 matches): innings SD 29.4, 2% of matches decided by 100+ runs, 31% close. Strongest vs weakest team 89%. Batting exploit sweep at Veteran (24 matches): always1 4%, always2 8%, always3 17%, always4 25%, always6 4%, random mix 38%, smart mix 46%.
Fixed field for the whole innings (30 matches, noisy, SE about 6 runs): at Veteran Balanced 157, Defensive 153, Death 154, Boundary 159 against an adaptive 161; no fixed field is dominant. A defensive field all innings is slightly ahead of the adaptive AI field at both levels, within noise.


## v0.2.0 re-calibration (intent fidelity)
Trigger: a player reported "I tap 3 and it scores 1". Cause: in the v0.1.0 table intent 3 gave a single (23%) almost three times as often as three (8%), and intent 2 gave a single (35%) more often than two (23%).

Change: `Resolver.BASE` rows for intents 2 and 3 now put the most mass on their own run count (2: dot .26, 1 .21, 2 .36; 3: dot .29, 1 .11, 2 .17, 3 .23) and `CAL` moved to offset 49, b4 0.84, w 0.55 to hold the headline rates. `test_intent_fidelity` fails the build if a future edit breaks it.

Result, 1,000 T20 matches, quick AI both sides, seeds 1..1000 (`tests/calibrate.gd -- 1000`):
| Metric | v0.1.0 | v0.2.0 |
|---|---|---|
| Runs per over | 7.93 to 7.98 | 7.93 |
| Dot balls | 39.8% | 41.5% |
| Boundary balls | 17% | 15.4% |
| Wickets per innings | 5.9 to 6.0 | 5.91 |
| Chase win | 50 to 52% | 51.5% |
| Innings 1 / 2 average | 165 / 151 | 165.1 / 150.1 |
| Phase rpo (PP / mid / death) | 8.84 / 7.54 / 8.36 | 8.57 / 7.61 / 7.72 |

Per-intent runs per ball (batter side): 1 = 0.77, 2 = 1.19, 3 = 1.40, 4 = 1.51, 6 = 1.69. Strictly increasing, so no intent is dominated, and 3 stays below 4.

Exploit check (60 full T20 matches per policy, Pro-level bowler AI `diff` 2 = Veteran, `diff` 3 = Legend):
| Policy | win% vs Veteran | win% vs Legend |
|---|---|---|
| always 1 | 2 | 0 |
| always 2 | 8 | 7 |
| always 3 | 18 | 10 |
| always 4 | 15 | 3 |
| always 6 | 5 | 0 |
| random | 30 | 20 |
| state-aware mix | 50 | 37 |
No single-button policy comes close to the state-aware policy.

Spread (200 innings): mean 153.1, SD 27.6, 2% of wins by 100+ runs, 28% close finishes.

Known gap: death-over scoring (7.7 rpo) is below real T20 death overs and below the powerplay. Raising `CAL.death` from 8 to 26 only moved it to 7.9 rpo, so the limit is the quick AI's intent choice at the death, not the constant. Left as is and recorded in docs/KNOWN_ISSUES.md.

## v0.2.1: death-over weight
Finding: with `CAL.death = 8` death overs (16-20) scored 7.84 runs/over, slower than the powerplay's 8.59, the reverse of real T20. Raising it to 18 or 26 earlier moved it little; 40 gave 8.81.
Change: `CAL.death = 32`. 800 matches, quick AI, Godot 4.7.1: runs/over 8.07, dots 41.2%, boundaries 15.9%, wickets/innings 5.86, first-innings average 168.2 (was 165.6), chase win 53.0%, powerplay / middle / death 8.60 / 7.61 / 8.50.
Caveat: the targets are the project's own stated ranges, not fitted to real match data. The exploit sweep was re-run after this change (see docs/TESTING.md).

## v0.2.3: individual-level check (`tests/individual_stats.gd`, 300 matches = 600 innings, quick AI, seeds 5000+)
Team totals can look right while individual outcomes are silly, so this reports per-innings extremes:
ducks 13.3% of dismissals; 50s per 100 innings 72.7; 100s per 100 innings 3.8 (top score 130); spells of 3+ wickets 5.8%, 5+ wickets 0.21% (best 6); bowler economy p10 / median / p90 = 5.0 / 8.0 / 12.0 (spells of 1+ over); top scorer's share of the innings total: median 37%, p90 53%.
Reading: plausible for a high-scoring T20 league (about 8 runs an over); ducks run a little high against international T20. No target was fitted to these; they are a sanity check on the shape, and they are not evidence of realism against real match data.

## Matchup pass: do ratings matter? (2026-12-27)
Question from play: a weak opener against a world-class bowler should have real trouble, and the player should be able to see it. Measured with `tests/rating_sweep.gd` (the same ball, one batter and one bowler scaled to a target rating; per-ball odds for "go big") before any change:

| Batter v bowler | Six | Out |
|---|---|---|
| 60 v 85 | 13.8% | 8.7% |
| 72 v 72 (equal) | 19.2% | 7.0% |
| 85 v 60 | 25.6% | 5.3% |

The dismissal chance varied only 1.6x between the extremes. Changes and what they cost (all numbers measured, 150 calibration matches and 600 experience matches):

* A larger global `skill` (0.45, 0.5, 0.6) was tried first and rejected as a blunt tool: it also made the equal-rating contest harder, needed a new `offset` to hold the run rate, and raised the strongest-versus-weakest win rate towards 97%.
* Kept instead: an extra weight that grows with the cube of the mismatch (`CAL.tail` 45, centred on `CAL.mid` -0.28, the gap of two equal players) and applies only to wickets and dots. Ordinary pairings barely move; big mismatches count for more. `offset` 49 to 50 re-centres the run rate.
* Team tiers are compressed towards the middle (`Content.TIER_SPREAD` 0.3): the strongest side now beats the weakest in about 68% of matches (it was about 92-96%, the open risk recorded above). Squads keep their stars and weak links; only the gap between teams is smaller.

Result: weak v elite 12.7% six / 8.1% out against elite v weak 25.1% six / 4.2% out (the QA scenario; the sweep script gives 12.8 / 9.5 against 27.1 / 4.7), a dismissal chance 1.9-2.0 times higher, with fewer sixes and more dots. Calibration bands stay inside their limits: 8.23 runs/over, 40.9% dots, 16.4% boundaries, 5.91 wickets per innings, chase win 54.7%.

The trade-off, measured: the share of close finishes (the guardrail in `tests/experience.gd`, floor 25%) falls as the mismatch weight grows: tail 0: 32.3%, tail 25: 27.5%, tail 40: 25.3%, tail 60: 23.8% (600 matches each). A stronger rating effect is possible, but it buys it with more one-sided matches. 25 is the strongest setting that keeps a margin above the guardrail. If playtesting shows the effect is still too gentle, the next lever is wider individual ratings in the squads (task I), not a larger `tail`.

### The odds shown to the player
`Resolver.expected()` computes the exact chances `resolve()` produces for a context: every fielding sector weighted as in play and the batter's execution spread integrated out (5-point Gauss-Hermite). `CricketMatch.intent_odds()` (batting) averages it over the deliveries the bowler can bowl now, because the batter cannot see which one is coming; `delivery_odds()` (bowling) averages over a typical T20 intent mix against the batter on strike. Both are read-only and draw no random numbers. Check Q-ODDS-02 resolves 4 x 20,000 balls and requires every outcome to be within 1.3 points (3 standard errors) of the displayed figure (measured worst difference 0.32 points over 40,000 balls in one situation, 1.0 in another at 12,000). The old `Resolver.probs()` (three likeliest sectors, no execution spread) was 4-5 points off for dots and 1.6 for wickets, which is why it is not used for display.
Cost: about 30 ms for both on this server CPU; not measured on a phone.

### Re-measured after the content rewrite (2026-12-27, later)
The new name pools, ages and the class spread inside squads changed every generated player. With `tail` 25 the QA matchup check (4 situations, weak batter 60 against bowler 85) averaged 1.79 times the elite-batter dismissal chance, just under its 1.8 target, so `tail` was raised to 45. Measured with 400 matches each: close finishes 29.5% (tail 25) against 28.5% (tail 45); 150-match calibration 8.30 runs/over, 40.4% dots, 16.6% boundaries, 5.80 wickets, chase win 53.3%; strongest side beats the weakest in about 61% of matches. The effect to expect: about 1.7 to 2.0 times the dismissal chance in an elite-v-weak mismatch compared with the reverse.

### Team strength against close finishes (measured 2026-12-27, 200-300 matches each)
`Content.TIER_SPREAD` sets how far apart the eight base teams are. It trades against the close-finish share (`tests/experience.gd` floor 25%):

| TIER_SPREAD | Strongest beats weakest | Close finishes |
|---|---|---|
| 0.3 (shipped) | 58% | 27.0% to 28.8% |
| 0.5 | 67% | 23.3% (below the floor) |
| 0.7 | 78% | 24.3% (below the floor) |

The shipped setting makes the eight base teams nearly even (a strong side is only slightly favoured). If players find that choosing a strong team means too little, raise it and accept fewer close finishes, or lower the guardrail on purpose. The career leagues are separate: each level is clearly stronger than the one below (mean XI rating about 58, 66, 73, 76), so promotion and relegation feel like moving between standards even though sides inside one league are close.
