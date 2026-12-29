# Jobs, boards, fans and captaincy (0.6.0)

A career is a job that can be earned, lost and offered. This document is the rule book; the code is `src/engine/standing.gd` (pure data, no UI), wired into `src/engine/career.gd`. Every number below is a constant in that file, so a change of balance is a one-line change and shows up in the tests.

Nothing here changes how a ball is resolved. Board confidence, fan mood and squad spirit decide jobs, offers and who asks to leave. They never give a team a hidden bonus in a match (the project rule: no secret outcome rigging).

## 1. Coach career

### One club and one country
A coach holds at most **one domestic post** (a Club, State or Franchise side) and **one national post** (a country, the International league) at the same time. `Standing.valid` rejects a career with a third post or two posts in the same slot, and accepting a second job in a slot replaces the first.

With both posts a season has **two Cups**: the club's first, then the country's. Each Cup is judged by its own board. The season ends (age, retire, offers) once, after the last Cup. Stored as `c.windows` (team ids in order), `c.win` (index now playing) and `c.review` (one verdict per Cup, kept in the save so it survives a restart).

The International league is closed: nobody is promoted into it or relegated out of it. Domestic leagues still promote the top two and relegate the bottom two (Club to State to Franchise).

### The board
Each post has an objective for the season. It starts from the squad's rank by rating among the eight teams (`expected_rank`) and is shifted by the board's ambition, which depends only on the team's id: a **patient** board asks for one place less than the paper rank, a **balanced** one for the paper rank, a **demanding** one for one place more. The text is one of "Win the league", "Finish in the top two", "Reach the play-offs (top four)", "Finish in the top six", "Avoid the bottom two". A country always wants at least the play-offs.

Three meters per post, each 0 to 100:
| Meter | Moves with |
|---|---|
| **Board** (confidence) | every result (1.4 + 3.4 x how surprising it was, signed), the fans a little, and the season verdict |
| **Fans** | every result (2.2 + 4 x surprise), +1 for a high-scoring innings, -0.6 for a slow one, drifting back to 50 |
| **Squad** (spirit) | wins and losses, minus 1.6 for each unhappy player (up to four) |

A result nobody expected moves the meters more: the surprise is the opponent's chance of winning (from the average rating of each side's best XI) for a win, or the user's own chance for a loss.

### Players expect to play
A fit player who has missed three matches in a row and is within three rating points of the XI's average is unhappy. Unhappy players lower the squad spirit. After four rounds of grievance, if the squad spirit is below 40 at the end of the season, the best such player **asks to leave** and a teenager of the same role replaces him. A happy squad loses nobody. (The XI that counts is the one the coach picked for the last match, otherwise the default XI.)

### The verdict
At the end of each Cup the finish is compared with the objective: **exceeded**, **met**, **missed** (one place short) or **failed**. The board's confidence changes by +20, +11, -9 or -22; winning the league adds 8, promotion 6, relegation costs 12; fans below 30 cost 6 ("empty stands") and above 75 add 4. Reputation moves by +10, +5.5, -1 or -4.5 (scaled by 0.8 at Club level up to 1.3 for a country, with +4 for a title and smaller gains for a famous name).

**At or below 15 the board sacks the coach** (reputation -8). A coach on a bad run is warned during the season when confidence falls under 35.

### Offers
After the last Cup of the season the leagues notice the coach. Deterministic from the career seed and the season.
| Offer | Needs |
|---|---|
| a State job | reputation 34 |
| a Franchise job | reputation 54 |
| a country | reputation 70 and two seasons as a coach, and no national job already |
An employed coach is only tempted by a bigger job (a higher league, or a stronger team in the same one) and gets none, one or two depending on board confidence (under 55, 55 to 75, over 75). A coach with no job gets three offers and **always at least one Club job**, so a career cannot get stuck. He cannot start a season without a job. He can **resign** between seasons (reputation -2).

Reputation labels: Unknown, Local name (20), Regional name (34), National name (54), International name (70), Legend (85).

## 2. Player career: earning the captaincy
A player is a **candidate** only when every line is met (the career screen lists them with your figures):
- age 24 or more;
- two completed seasons with the current team;
- 25 matches played;
- temperament 55 or more;
- reputation for the level: Club 24, State 32, Franchise 42, International 58;
- no loss of the armband in the last three seasons.

Being a candidate is not enough: each off-season the board offers the captaincy with probability 0.55 (deterministic from the seed), so it takes years and some careers never get it. Reputation comes from your own figures against what your level asks (a strong season adds up to 9, a poor one takes away up to 3, a title +3, a call-up +3, a drop -4) with diminishing returns for a famous name.

A captain leads **one team per slot** (club or league, state, country) in the formats that team plays. Expectations: the board's objective for the team, a captain's own figures (leading from the front adds confidence, a weak personal season takes it away), and the fans. At or below 15 the captain loses the armband (reputation -5, three seasons before the board will consider him again). A call-up or a drop to another team hands the captaincy of the old one over.

As captain you also choose **the bowler of every over and the field** when your team bowls (`meta.captain`; without it the AI captain does that and you only play your cricketer).

## 3. Save format
A career saved before 0.6.0 loads: `Standing.ensure` gives it `role`, `rep`, `posts` (one, its own team), `offers`, `windows`, `log` (and `caps`, `cap_hist`, `cap_offer` for a player), and is idempotent. `Career.valid` rejects damaged shapes: posts that are not a list, meters outside 0-100, two posts in a slot, two captaincies in a slot.

## 3b. Morale actions (0.7.0)
A post or a captaincy has morale points: four at the start of a season, half a point for every match played (a side competition counts for 0.55 of that), at most eight. The actions cost points and move only the fans, the squad (the team, for a captain) and the board:

| action | cost | effect | who |
|---|---|---|---|
| Meet the fans | 2 | fans +7, squad +1 | both |
| Open training | 1 | fans +3 | both |
| Praise the players | 1 | squad +5 | both |
| Bonding camp | 3 | squad +10, board +1 | both |
| Brief the board | 2 | board +6 (about a third of that after three defeats in a row) | both |
| Talk to the unhappy | 1 | squad +2, up to three unhappy players lose a grudge | coach |
| Rally the dressing room | 1 | squad +4 | captain |

A gain is scaled by how much room the meter has (a full stand gains little). No action touches match odds (Q-ACT-02 checks that an action changes nothing but the meters and the points).

## 4. Known limitations (stated, not hidden)
- **Formats.** T20, T10, T5, The Hundred, ODI and Test exist (docs/FORMATS.md). A captaincy still carries the formats the team's league plays; "captain of one format and not another" is only possible between competitions of different formats of the same team, which the calendar now has (a state side plays T20, one-day and Test cups) but a captaincy belongs to the team, not to a format.
- **Dual duty.** A player is with up to three teams (docs/CALENDAR.md). The captaincy meters ignore matches he missed on duty elsewhere; there is no vice-captaincy to hold and no manual choice of which team to play for in a clash (the higher duty always wins).
- Morale, fans and boards do not change match odds. Players do not have contracts, wages or transfer fees. A coach does not appoint the captain, and the board does not sack mid-season (only at the end).
- Offer and objective numbers come from simulation (`tests/sim_jobs.gd`, `tests/sim_cap.gd`, `tests/sim_cal.gd`), not from real-world data; they have not been playtested by people.
