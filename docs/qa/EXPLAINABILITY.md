# Explainability: what the player is told, and whether it is true

Rule: **no text the game shows may contradict what the model computes.** The odds, the coach's badge and reasons, and the bowler numbers are read from the
same model the engine and the AI use; they are never written separately.

## What the player sees and where it comes from
| Shown | Source | Notes |
|---|---|---|
| Per-intent "avg runs a ball" and "out %" on the five batting tiles | `Resolver.expected` for the current bowler, delivery prior, field and batter | Expectations, not promises; any intent can produce any outcome |
| Risk pips under each tile | A fixed mapping of the intent's out chance | Relative, not a probability |
| COACH badge on an intent tile and the reason line | `AI.hint_intent`: the badge is the highest-valued intent; the reason is chosen after it (see below) | Only when hints are on (Rookie and Pro) or the assistant is on |
| Bowler picker: RATED, OUT %, PER BALL | `CricketMatch.bowler_matchup`: the bowler's rating, wicket chance and runs a ball against the batter on strike | Sorted by rating, not by recommendation; the COACH badge marks the model's pick |
| Bowling delivery hints | `AI.hint_delivery`: the reason follows the delivery chosen by the model | Reason text describes the delivery type |

## Finding (QA-D039, fixed)
`AI.hint_intent` chose the recommended intent from the model but wrote the reason from fixed situation rules. In an easy chase (required rate 6.5 or less) it always
said "Comfortable rate. Keep wickets in hand and rotate." even when the model recommended a 4 or 6; in a hard chase it said "Time to take the game on" even when the model
preferred a safe shot. The probe `tests/hint_honesty.gd` printed a chase position with the rotate text beside a recommended 4. The reason is now decided after the intent
and cannot argue against it; the function also returns the stance it claims, and Q-HINT-01 checks forced hard and easy chases (mutation M107 restores the defect and is caught).

## Honest account of the probe
The first probe passed 110 batting positions with no contradiction, but it never reached the chase branches, so that clean result said little. A second and third run
printed nothing useful (one was stopped by the 30-minute limit). The fourth run reported 967 contradictions, but that count was a probe bug: it gave the engine a human
side, so when that side was bowling the engine waited for human choices and the loop counted one position about 960 times. Only one distinct contradictory position
was real, and it is enough to confirm the defect that inspection had already shown. The probe now runs without a human side and stops if no ball can be played.

## Limits
- Reasons describe the next ball in a simplified way ("matchup", "required rate"); they are not a full account of the model and the model is not a prediction.
- Q-HINT-01 forces hard and easy chases; other reason branches (free hit, dot streak, thin lower order, Test) are consistent by construction but were not sampled at scale.
- `hint_delivery` reasons were read but not probed for contradiction.
- No player has judged whether the wording is clear or helpful.
