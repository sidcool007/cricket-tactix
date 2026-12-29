# Career modes

Source: `src/engine/career.gd` (rules and world), `src/app/game.gd` (state, persistence, swap), `src/ui/screens/career_screen.gd`. Checks: `Q-LIFE-01..20` in `tests/qa_modules.gd`.

## The world
Four leagues of eight teams, 15 players each, generated deterministically from the career seed:

| Level | Name | Format | Mean XI rating (measured) |
|---|---|---|---|
| 0 | Club League | T10 | about 58 |
| 1 | State League | T20 | about 66 |
| 2 | Franchise League | T20 | about 73 |
| 3 | International | T20 | about 76 (the eight national-style teams) |

All names are invented. Real clubs, states, franchises or players can be typed in with the roster editor (base teams only for now).

## A season
Since 0.7.0 a season is a **calendar** of 40 weeks (docs/CALENDAR.md): every team the person is with plays every competition of its level, in six formats, and a clash of two teams in one week goes to the team of higher duty. The league of each team (Club T10 Blast, State T20 Trophy, Franchise T20 League, Nations T20 League) is its main Cup: 7 league rounds, top four to semi-finals, then the final (`Tournament`); the rest are shorter side competitions of four rounds and a final. Promotion, relegation and the board's objective are about the main Cup. The career swaps `Game.world` and `profile.tournament` for the competition being played while the Cup screens are open (`enter_career` / `leave_career`, `Game.career_route` picks the next fixture).

## Between seasons (deterministic from seed and season)
* Everyone is a year older. Players of 25 or younger grow towards their potential, 26-30 hold, 31-34 lose a little, 35+ lose more (pace, stamina and running first). Q-LIFE-04 measures the direction.
* Players who turn 36 or older retire (probability rising with age; 39 always) and a 17-19 year old with high potential takes the slot, same role (Q-LIFE-03).
* **Coach Career** (called Captain Career before 0.6.0): jobs, boards, fans, offers and sackings are in docs/JOBS.md. Finish in the top two (or win) to move up a league with your whole squad; bottom two go down (not from Club, not from International). The teams you swap with move the other way, so every league keeps eight teams (Q-LIFE-05). Three academy prospects are offered each year; signing one releases the weakest of the oldest players and keeps a keeper (Q-LIFE-07).
* **Player Career:** you create one cricketer (name, role, batting hand, bowling style) at 18 in a club of your choice. Your team is never promoted; *you* are: a call-up **adds** a team (club to state keeps the club; the franchise league takes the club's place; the country is a third team) and a drop takes the highest away (docs/CALENDAR.md). Your season's match points (runs, scaled by strike rate, plus 22 a wicket, minus a penalty for expensive overs) averaged over at least 3 matches decide: 24 / 28 / 32 or more at Club / State / Franchise level calls you up to a team in the next league; under 8 drops you a level (Q-LIFE-15b). Each off-season you choose a training focus (+2 to that group of skills). The career ends when he turns 40 (Q-LIFE-16).

## Playing as one player (focus mode)
`CricketMatch.focus_mode()` is on when the match meta names a focus player. You decide only the balls in which he is on strike or bowling (`user_acts_now`); every other ball is played for you by the team (the same quick heuristics as SIM OVER) and instantly. The AI captain chooses the bowlers and the field, but gives your bowler every second over until his quota is used, and your player is placed at number three (batters, keepers, all-rounders) or number eight (bowlers) so that he actually plays: over 10 matches per role he faces a ball in at least 85% of matches (batters/keepers/all-rounders) and bowls in at least 90% (bowlers) (Q-LIFE-20). Odds, hints and the normal batting and bowling controls work as usual.

## Not built (and why)
* Tours and bilateral series as such: the calendar has Nations series and world events with fictional names, not a touring schedule.
* Transfers, contracts and budgets: not modelled (injuries are, see docs/COACH.md; jobs, boards and captaincy are, see docs/JOBS.md).
* Selection: in a Player Career you are always in the XI.
* Real leagues, clubs and players: not bundled (rights). The roster editor covers typed-in names for the base teams only.
* Balance of the ladder (how long a climb takes, how often a good player is called up) is set from measured match points, not from playtesting.
