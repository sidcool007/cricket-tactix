# Statistics credibility: are the individual numbers believable, and are the stored ones true?

Two different questions. **Are stored statistics faithful to what happened?** That is checked by tests in the gate. **Are the simulated numbers cricket-like?** That is only
partly known, and this file says which part.

## 1. Stored statistics are faithful (verified, in the gate)
- Scorecard reconciliation: batters' runs plus extras equal the innings total; bowlers' runs equal the total less byes and leg-byes; wickets, balls and overs agree
  (`CricketMatch.save_problem`, Q-REC-09, mutation M104).
- A match is counted once in the profile (keyed by its seed, the last 40 remembered), so a double tap, a resume after the last ball, or a forfeit cannot double-count
  (Q-PROF and Q-CUP checks; `recover_finished_match` tests).
- Tactix Cup standings and leaders reconcile with the fixtures played, with no free retries (`tests/cup_integrity.gd`, gate row "Cup integrity").
- Career and league figures are kept per league and brought to one scale per format; the calendar soaks check that nothing is played twice or by someone in two places.
Limit: these checks prove the numbers are **consistent with the simulated events**, not that the events are realistic.

## 2. Are the simulated individual numbers cricket-like? (measured, partly doubtful)
`tests/individual_stats.gd -- 120` (report only, not a gate; it plays 120 T20 matches with the engine's quick fixture AI, the one used for background fixtures, not
the full AI a player faces). 240 innings, 1,789 batters, 1,536 bowling spells:

| Measure | Simulation | Rough public T20 context (approximate, from general knowledge, not a dataset) |
|---|---|---|
| Ducks, share of dismissals | 14.0% | in the region of 7 to 10% |
| Fifties per 100 innings | 72.5 | plausible; franchise T20 is in the same broad range |
| **Hundreds per 100 innings** | **10.4** | roughly 2 to 5 in franchise T20, lower in internationals |
| Highest score | 148 | consistent with the game's top end |
| Economy p10 / median / p90 | 5.0 / 8.3 / 12.5 | median in the usual 7.5 to 8.5 band |
| Spells of 3+ wickets / 5+ wickets | 4.6% / 0.39% | somewhat low for 3+ wickets |
| Top scorer's share of the innings total (median / p90) | 39% / 56% | plausible |

Reading: team-level numbers are calibrated and gated (`docs/CALIBRATION.md`), and the economy and fifties look reasonable. **The individual spread looks too wide**:
more ducks and more hundreds at once points to batters whose results vary more than in real cricket (for example a sharp gap between a set batter and a new one, or a wide
ability range), and bowlers take three-wicket hauls a little too rarely. This is recorded as **K-09** (open, P3). It was not tuned here: the change would move the
calibrated team totals, needs a sensitivity study against the calibration gate, and the context figures above are approximate and could themselves be wrong by a few points.

## 2b. Retuning after this review (K-09, 2027-01-02)
The batter's momentum (`conf_b`, `conf_r`, `conf_d`, `conf_cap`) and settling-in (`settle`) are now calibration knobs (`Resolver.CAL`), and `tests/individual_stats.gd` takes overrides (`settle=3 conf_cap=4`)
and prints team-level numbers beside the individual ones. Sweep on 240 quick-AI T20 innings (runs per over / wickets per 100 balls / hundreds per 100 innings): current values 8.67 / 4.89 / 9.6; `conf_cap=4`
8.54 / 4.95 / 6.2; `settle=3` 8.54 / 4.95 / 6.0; **`settle=3 conf_cap=4` 8.41 / 5.06 / 4.6 (adopted)**; `settle=1 conf_cap=4` 8.29 / 5.11 / 3.8. The adopted values keep every team band of the gate
(T20 runs per over 8.06 with 150 matches, band 7.0 to 9.2; ODI 5.44, band 5.0 to 6.5; Hundred 6.94, band 6.4 to 7.9; Test 3.28, band 2.8 to 3.9). Ducks by batting position
(share of each slot's dismissals): 1:7% 2:10% 3:10% 4:12% 5:14% 6:17% 7:19% 8:31% 9:35% 10:31% 11:36%; no knob moved the overall 14.7%, and the tail explains most of it. Fifties stayed near 78 per
100 innings, which may still be high; not changed. Still one run of 240 innings per setting and approximate public context; no real data.

## 3. What is not known
- No real match data was used anywhere; "realistic" here means "in a plausible range", never "matches the sport".
- The full AI's individual numbers were not measured (quick fixture AI only).
- The numbers are from one run of 120 matches; the hundreds rate in particular needs a larger sample before any tuning.
