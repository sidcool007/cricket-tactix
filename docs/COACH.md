# Assistant coach, custom field and injuries (0.5.0)

## Roles
The **captain** (you) owns the decisions that shape a match: who bowls, the bowling plan, the line, the ball type, the batting stance and the field. The **assistant coach** plays the ball-by-ball choices inside that plan and can only advise and instruct. It never changes the rules; every ball it plays goes through the same checks as yours. It reads only what you can read: the odds panels, the score, the field and the conditions.

## Turning it on
Setup, squad step: ASSISTANT COACH ON or OFF (remembered; a Captain Career starts with it on). In a match, COACH ON/OFF in the bottom bar switches at any moment; OFF gives every ball back to you. Player Career matches do not use it (you play one cricketer there).

## What the coach does (`src/engine/coach.gd`)
| Area | Captain decides | Coach decides |
|---|---|---|
| Bowler | Picks the bowler each over (the list shows his rating, out %, runs a ball; the coach's recommendation is pre-selected and tagged COACH) | Recommends: best matchup against the batter on strike, keeps strong bowlers' last overs for the end |
| Plan | AUTO, CONTROL, NORMAL, ATTACK | AUTO: attack in the powerplay and when the batters are cruising, control at the death and against a steep chase and on a free hit |
| Line | AUTO, OFF, STUMPS, LEG | AUTO tries all three lines and keeps the best value |
| Ball | AUTO or any ball this bowler can bowl now | Chooses the ball with the best wicket chance for the runs it costs, given the plan |
| Field | Any preset or a custom layout, any time | Sets a field for each over from the situation; advises with an APPLY button if the situation changes later; never overrides a custom field |
| Batting | AUTO, DEFEND, BALANCED, ATTACK | Chooses 1, 2, 3, 4 or 6 each ball from the odds: wicket cost depends on stance, wickets in hand, phase and the chase rate |

## Measured behaviour (tests/sim_soak.gd mode=coach, T10, difficulty 1, 24 matches per row, equal-ish teams)
DEFEND: 71% wins, 8.93 runs/over, 4.1 wickets lost per 100 balls. BALANCED: 83%, 10.51, 5.5. ATTACK: 75%, 10.67, 6.5. AUTO: 88%, 10.72, 5.9. The stances are visibly different (defend scores about 1.7 runs an over less and loses a third fewer wickets). The coach is about as strong as a person who reads the odds panel; at difficulty 3 such a player wins about 58% (docs/qa/QUALITY_MASTER.md), so the AI still bites. Samples are small (about plus or minus 15 points).

## Custom field
FIELD, then CUSTOM: tap a fielder (his name and position show), tap where he should stand. The counter shows fielders outside the circle against the limit (powerplay 2, otherwise 5); over the limit APPLY is disabled. At the start of an over CUSTOM re-applies your last layout in one tap. Positions get cricket names from where they are (Short Cover, Deep Square Leg). Engine: `CricketMatch.set_custom_field` validates and stores; `Field.check_custom`, `Field.name_for`, geometry in `src/engine/field_geo.gd`.

## Injuries (career leagues only; `Career.tick`)
After every round of matches in your league: everyone injured moves one match closer to fitness; then each player in the XI that played may be hurt (about 1.1% a match for batters, 1.6% spinners and all-rounders, 2.6% fast bowlers, scaled by stamina). Injuries: hamstring strain 1 to 3 matches, ankle sprain 1 to 3, groin strain 2 to 4, finger fracture 3 to 6, shoulder strain 2 to 5, back stress fracture 5 to 9 (fast bowlers more likely). The off-season heals six matches. The default XI never includes an injured player; a squad with fewer than 11 fit players fields the least injured. The squad screen marks OUT and refuses an injured pick; the career screen shows the assistant coach's report. Your own created player is never injured.
Not built: injuries during a match, substitute fielders, per-injury effect on ratings after recovery, medical staff upgrades.
