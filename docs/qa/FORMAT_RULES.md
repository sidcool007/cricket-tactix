# Format rule matrix

What each format does in the engine today, and how faithful that is. Source of every "engine" cell: `src/engine/rules.gd`, `src/engine/cricket_match.gd`
and the checks named in the last column. **The "real rule" cells come from the project brief and general knowledge of the laws; this session had no
verified access to the ECB, ICC or MCC playing conditions, so every cell marked "verify" must be checked against the current published conditions
before anyone relies on it.** Nothing here claims official behaviour.

Classification: **L** standard cricket law, **C** a competition's playing condition, **S** simplified game rule, **A** deliberate design abstraction, **N** not implemented.

| Rule | T5 / T10 / T20 | The Hundred | ODI | Test | Class | Check |
|---|---|---|---|---|---|---|
| Innings length | 5 / 10 / 20 overs of 6 | 100 balls as 20 sets of 5 | 50 overs | no limit; 5 days, 4 innings | C | Q-FMT-01, 03, 04 |
| Balls per over / set | 6 | 5 | 6 | 6 | C | Q-FMT-01 |
| End change and strike swap | every over | **every 10 balls** (fixed in 0.7.1; 0.7.0 swapped every 5) | every over | every over | C (Hundred: verify) | Q-FMT-11, M98 |
| Bowler quota | one fifth of the overs, rounded up (1 / 2 / 4) | 20 balls (4 sets) | 10 overs | none (the AI rotates spells) | C | Q-FMT-01 |
| Consecutive bowling | not in successive overs | 5 or 10 balls in a row, never 15 (fixed in 0.7.1; 0.7.0 allowed up to 20) | not in successive overs | spells rotated by the AI | C (Hundred: verify) | Q-FMT-11, M99 |
| Powerplay | 2 / 3 / 6 overs, two fielders outside the circle, five after | first 25 balls, two outside | overs 1-10 two outside, 11-40 four, 41-50 five | none; five outside throughout | C (verify ODI and Test figures) | Q-FMT-02 |
| Wide | 1 run plus any run taken, ball re-bowled | same engine rule | same | same | S (the competition penalty has not been checked) | fuzzer, unit tests |
| No-ball | 1 run, ball re-bowled, next ball a free hit | same engine rule | same | no free hit | S (the Hundred's penalty: verify) | fuzzer, unit tests |
| Free hit | yes: only run-out can dismiss | yes | yes | no | C | unit tests |
| Byes, leg-byes, overthrows | modelled; an overthrow can add runs | same | same | same | L | unit tests |
| Dismissals | bowled, caught, lbw, run out, stumped, hit wicket | same | same | same | L (no obstruction, handled the ball, timed out) | unit tests |
| Last-ball and target-reached finish | chase ends the instant the target is passed | same | same | n/a | L | Q-FMT-04, fuzzer |
| Tie | super over (1 over, 2 wickets, 1 bowler), repeated up to three times, then the match is recorded as tied (no boundary countback) | super over | super over | a tied Test is possible and recorded | C (verify; real ODI/Hundred tie-breaks differ by event) | fuzzer |
| Result by innings / runs / wickets | n/a | n/a | n/a | yes, recomputed from the innings by the fuzzer's referee | L | fuzzer |
| Follow-on | n/a | n/a | n/a | enforcing side leads by 200 or more; the person is asked | L (verify the threshold and the 5-day rule) | Q-FMT-07 |
| Declaration | n/a | n/a | n/a | any time after a ball is bowled, not in the last innings; the AI declares by a lead-and-time rule of thumb | L / A | Q-FMT-06 |
| Day length | n/a | n/a | n/a | flat 72 overs of play a day (90 are scheduled) | A | docs/FORMATS.md |
| Weather, bad light, new-ball choice, reviews, day-night | n/a | n/a | n/a | **not implemented** | N | documented |
| DLS / interrupted matches | **not implemented**, and not claimed | N | N | N | N | documented |
| Strategic timeout | N | N | N | N | N | documented |
| Substitutes / injury replacement in a match | **not implemented** | N | N | N | N | KNOWN_ISSUES |

## What is not decided by this file
- Whether the Hundred's no-ball and wide penalties differ from one run, and the exact toss/innings-break rules, need the current ECB conditions.
- Which of the real tie-break rules each competition uses is a content decision (the game's competitions are fictional).
