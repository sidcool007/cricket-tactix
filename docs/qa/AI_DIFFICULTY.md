# AI difficulty on identical states

Question: do Rookie, Pro, Veteran and Legend differ only in how well the AI decides and how consistently it executes, and never in the odds?
Declared by `src/engine/difficulty.gd`: decision temperature (`tau`), a blunder chance, how much the AI reads the human's habits (`read`), an execution
multiplier for the AI bowler's accuracy spread (`exec`), and whether hints show. Method: `tests/ai_difficulty.gd` (positions from matches seeded 11000+k,
played with the quick AI to a chosen ball; 16 positions per format; 30 seeded draws of the batting-intent choice and 12 of the delivery and field choice per
level and position). Regret is the state value lost against the best intent under the full probability model (`Resolver.expected`).

## Part 1: decision quality (higher difficulty should lose less)

| Format | Level | Batting-intent regret | Best intent chosen | Best delivery chosen | Best field chosen |
|---|---|---|---|---|---|
| T20 | Rookie / Pro / Veteran / Legend | 0.309 / 0.259 / 0.177 / 0.075 | 24% / 29% / 40% / 55% | 9% / 10% / 13% / 29% | 17% / 19% / 22% / 29% |
| ODI | Rookie / Pro / Veteran / Legend | 0.274 / 0.250 / 0.198 / 0.084 | 25% / 27% / 36% / 64% | 10% / 9% / 10% / 26% | 17% / 19% / 23% / 27% |
| Hundred | Rookie / Pro / Veteran / Legend | 0.444 / 0.340 / 0.194 / 0.070 | 22% / 30% / 43% / 67% | 8% / 11% / 18% / 33% | 19% / 22% / 22% / 26% |
| Test | Rookie / Pro / Veteran / Legend | 0.275 / 0.275 / 0.275 / 0.275 | 9% / 9% / 9% / 9% | 9% / 9% / 12% / 23% | 18% / 17% / 17% / 27% |

**Field column after the field-choice fix (T20 re-run):** best field chosen 19% / 23% / 32% / 47% for Rookie / Pro / Veteran / Legend (it was 17% / 19% / 22% / 29% before). The field columns for ODI, the Hundred and Test in the table above predate the fix and were not re-measured.

In T20, ODI and the Hundred the ordering is monotonic: regret falls from Rookie to Legend and the best choice is made more often. Rookie and Pro are close
in T20 and ODI (the gap is mainly Veteran and Legend). "Best" here means the best one-ply value under the full model, not the best way to win the match.

**Finding D-DIFF-1 (P2, open):** in a Test the AI's batting-intent choice does not depend on difficulty at all (identical regret and best-choice rate at every level).
`AI.test_intent` blends fixed shot weights (a defence-first rhythm) with a fixed temperature of 2.2 and never reads the level's `tau` or `blunder`; its own
choice also matches the value model's best intent only 9% of the time, by design. Difficulty in a Test therefore changes only the AI's delivery and field
choices and its execution multiplier. Not changed in this round: the Test policy would need recalibrating (the Test numbers are the least validated of the formats),
and "best by one-ply value" is not the objective of a Test batter, so the regret column above is not a measure of Test batting quality.

## Part 2: no hidden channel
For the same ball (same batter, bowler, delivery, line, intent, field), the context handed to the resolver was compared across all four levels, with the human
batting (AI bowling) and with the human bowling (AI batting), in every position and format (96 checks per format, all four formats): **no difference** except
the documented `exec_mult` for an AI bowler. The resolver itself reads no difficulty (`src/engine/resolver.gd` has no reference to it). The AI batter's
execution channel is a zero-mean random form noise added in `play_ball` (standard deviation 3 times the level's `exec`); it is not part of the context and its
effect on results was **not measured here**.

Size of the AI bowler's execution channel, from `Resolver.expected` on the same contexts (one batting intent, T20):

| Level | exec | Expected runs a ball faced by the human | Wicket chance |
|---|---|---|---|
| Rookie | 1.20 | 1.6645 | 0.0410 |
| Pro | 1.00 | 1.6597 | 0.0407 |
| Veteran | 0.92 | 1.6579 | 0.0406 |
| Legend | 0.84 | 1.6563 | 0.0405 |

The whole channel moves expected runs by about 0.008 a ball (0.5%) and the wicket chance by 0.0005: difficulty is, in effect, decision quality.
(ODI, Hundred and Test show the same shape; Test moves 1.098 to 1.076 runs a ball.)

## Limits
Sixteen positions per format and 30 draws: the regret figures are stable enough to order the levels but not to quote to the third decimal. Whether Legend is fun and
Rookie understandable, and whether the pattern-reading (`read`) behaves as designed against a real habit, need human play; the states here have no human history so
`read` was not exercised. No difficulty-versus-win-rate sweep was run in this round.
