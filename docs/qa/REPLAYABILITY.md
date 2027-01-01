# Replayability: does a 20-match stretch stay varied?

Question from the external review: does a player who plays many matches between the same two sides keep getting different games, or does the result, the
score and the hero repeat? This is a floor measured without a person, not a fun score and not a realism claim.

## Method (`tests/replay_study.gd`)
Consecutive T20 matches with different seeds and everything else equal (same two squads, Pro difficulty, the full AI choosing for both sides). Per pairing it
records: who wins, how often the chasing side wins, the spread (standard deviation) of first-innings totals, the kinds of dismissal, the number of different
top scorers and different match-award winners, and exact repeated scorelines. Guardrails (each failing run is a finding, not something to loosen):
neither side wins more than 85% of decided matches, first-innings standard deviation at least 18, at least 5 dismissal kinds, at least 6 different top scorers
and 5 different match awards, at most one repeated scoreline.

## Result (20 matches per pairing; the third pairing was dropped because 60 full-AI matches took over 15 minutes)
| | Pairing 1 | Pairing 2 |
|---|---|---|
| Wins (side one-side two) | 6-14 | 12-8 |
| Chasing side won | 10 of 20 | 7 of 20 |
| First-innings mean / standard deviation | 165 / 36.5 | 167 / 29.9 |
| Second-innings mean / standard deviation | 136 / 21.3 | 134 / 33.0 |
| Dismissal kinds seen | 7 (caught 126, bowled 45, run out 32, caught behind 19, lbw 19, stumped 9, hit wicket 2) | 6 (caught 130, bowled 62, lbw 45, run out 29, caught behind 25, stumped 9) |
| Different top scorers / match awards | 14 / 13 | 15 / 12 |
| Repeated scorelines | 0 | 0 |

All guardrails passed. In the gate the study runs 12 matches for these two pairings (about 6 minutes).

## What it does and does not show
- It shows the simulation does not collapse into one result: totals range widely, the hero changes, a chase succeeds about as often as not, and every dismissal
  the game models turns up.
- Pairing 1 was won 14-6 by one side; that is a rating gap between those squads, not a fault (the guardrail allows up to 85%).
- It does **not** show the game is fun, that a person will not find it repetitive after hours, or that the matches are realistic (see `docs/CALIBRATION.md`).
  Human decisions (five intents, delivery and field choices) add variety this study cannot; a real playtest is still needed.
- The AI plays both sides with the same method, so a weakness that only shows against a human (for example a habit the AI never punishes) is not visible here;
  that is what `EXPLOIT_REPORT.md` covers.
