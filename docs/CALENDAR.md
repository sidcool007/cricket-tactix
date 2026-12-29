# The season calendar and dual duty

A season is 40 weeks. Every team a person works for or plays for has competitions in the calendar (`src/engine/cal.gd`, `Cal.COMPS`). A person can only be in
one place in a week.

## Competitions (fictional names)

| id | name | level | format | structure | weeks |
|---|---|---|---|---|---|
| club_t10 | Club T10 Blast | Club | T10 | 7 rounds, semi, final (main) | 2-10 |
| state_t20 | State T20 Trophy | State | T20 | 7 rounds, semi, final (main) | 3-11 |
| state_odi | State One-Day Cup | State | ODI | 4 rounds + final | 14-19 |
| state_test | State Championship | State | Test | 3 rounds + final | 22-31 |
| fran_t20 | Franchise T20 League | Franchise | T20 | 7 rounds, semi, final (main) | 4-12 |
| fran_100 | Franchise Hundred | Franchise | The Hundred | 4 rounds + final | 16-21 |
| intl_t20 | Nations T20 League | International | T20 | 7 rounds, semi, final (main) | 5-13 |
| intl_odi | Nations One-Day Series | International | ODI | 4 rounds + final | 13-19 |
| intl_test | Nations Test Series | International | Test | 3 rounds + final | 21-30 |
| world_t20 | World T20 Championship | International | T20 | every second season, 4 rounds + final | 33-37 |
| world_odi | World One-Day Championship | International | ODI | the other seasons | 33-37 |

The main league of each level is the one the board's objective, promotion and relegation are about; the others are side competitions (trophies, a little
for fans and the board).

## Memberships
A player is in up to three teams at once, one per captaincy slot: a state team, a club or league team, a country. He starts in a club. A call-up **adds** the
next level (club -> state; state -> franchise, which takes the club slot; franchise -> country); a drop takes the highest away. A coach holds one club and one
country at most. Each membership has its own Cups.

## Dual duty
When two of a person's teams play in the same week, the higher duty gets him: country, then league, then state, then club. The other team's fixture is played
without him, at once, by the simulation:
- a **player**: he is not in the XI (the XI is picked from the rest of the squad), the best-qualified team-mate leads ("stand-in captain"), the result counts
  in the table, and the match is not held against him: his captaincy meters ignore it. A note tells him what happened ("Week 7: with Nations, so State played
  ... without you under R. Khan and lost.").
- a **coach**: his assistant coach runs the other team; the results count normally and the board of the team he was away from loses a little patience
  (0.8 points of confidence per absence).

Knockout slots are reserved in the weeks listed; a team that is out of its Cup simply has no fixtures after that.

## Season flow
`Cal.build` creates every Cup at the start of the season. PLAY asks `Cal.next_item` for the next fixture; clashes are resolved there. When every Cup is over,
`Career.finish_season` judges the side competitions once and then each league in turn (the board's verdict, promotion and relegation, the player's call-up
or drop at that level), then rolls the world over.
