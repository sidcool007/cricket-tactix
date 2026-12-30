# Formats

Six formats are playable. Each is a rules dictionary built by `Rules.make(id)` (`src/engine/rules.gd`); the engine reads everything about a format from it,
so a format is data, not a branch in the engine. An old save without the newer keys loads as T20 (every reader has a default).

| id | name | length | bowler quota | powerplay / field limits | notes |
|---|---|---|---|---|---|
| T5, T10, T20 | T5, T10, T20 | 5, 10, 20 overs | one fifth of the overs | 2/3/6 overs with two outside the circle, five outside after | free hit, super over on a tie |
| H100 | The Hundred | 100 balls in 20 sets of five | 20 balls | first 25 balls: two outside; then five | a bowler may bowl one or two sets in a row (never three); ends and strike change every ten balls; free hit; super over |
| ODI | ODI | 50 overs | 10 overs | overs 1-10 two outside, 11-40 four, 41-50 five | free hit |
| TEST | Test | four innings, no overs limit | none (spells are rotated by the AI) | five outside the circle throughout | five days of about 72 overs of play; declarations; follow-on at a lead of 200; innings, run and wicket wins; draws; no free hit, no super over |

Simplifications, stated honestly:
- The Hundred's ends, and with them the strike, change every ten balls (`end_balls`), not after every five-ball set (corrected in 0.7.1: 0.7.0 swapped the strike after every set). A bowler delivers five or ten balls in a row, never fifteen (`max_consecutive`). There is no strategic timeout. The no-ball and wide penalties are the engine's general ones (one run); they have not been checked against the competition's playing conditions.
- A Test day is a flat 72 overs; there are no weather interruptions, no bad-light stoppages, no new-ball choice (the ball is new every 80 overs), no day-night
  distinction and no review system. The follow-on is enforced by the leading captain (the AI decides by lead and time; the person is asked).
- Declaration for the AI is a rule of thumb on lead and time left, not a search.
- DLS is not implemented (the project does not claim it).

## Tempo
The resolver's tables were tuned for T20. A format adds a `tempo` (multipliers on dots, ones/twos/threes, fours, sixes and wickets), applied at the end of
`Resolver.dist`. Because the choice of intent, the bowler and the field still change the odds, the tempo only moves the centre.

## Measured (quick heuristic AI on both sides, seeds 5000+, `tests/format_calib.gd`)

| format | matches | runs/over | dots % | boundaries % | wkts/100 balls | avg innings | all out % |
|---|---|---|---|---|---|---|---|
| T20 | 60 | 8.23 | 40.3 | 16.5 | 5.11 | 160.7 | 16 |
| T10 | 60 | 8.83 | 40.3 | 18.8 | 5.14 | 88.2 | 0 |
| The Hundred | 40 | 7.13 (per 5-ball set; 1.43 a ball) | 39.2 | 17.1 | 4.46 | 144.9 | 5 |
| ODI | 40 | 5.67 | 54.5 | 9.3 | 2.59 | 266.7 | 30 |
| Test | 100 | 3.38 | 69.2 | 5.2 | 1.61 | 304 | 62 (draws 11 of 100) |

The full-value AI (`mode=full`) gave ODI 6.05 runs/over, 57.6% dots, 267.6 average, 42.5% all out (40 matches) and the Hundred 7.37 per set, 147 average
(40 matches). These are the numbers the model produces; they are in the range of the formats but have not been checked against real match data, and no claim
of realism is made. The Test numbers in particular rest on a heuristic batting policy and are the least validated.

## How to run
`godot --headless --script tests/format_calib.gd -- ODI 100 quick` prints an `FCAL` line; `tests/fuzz_formats.gd -- 40` is the adversarial fuzzer for every format
(a referee recomputes every Test result from the innings alone).
