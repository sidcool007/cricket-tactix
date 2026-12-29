# Cricket Tactix — Single Source of Truth

**Status:** Approved baseline plus decisions taken during implementation (see the decisions log). Any material change requires an explicit decision and an update to this document. Last reviewed 2026-12-24.

**Document map:** [README.md](README.md) overview and setup. [docs/DESIGN.md](docs/DESIGN.md) UI, UX and interaction design. [docs/MATCH_ENGINE.md](docs/MATCH_ENGINE.md) simulation. [docs/CALIBRATION.md](docs/CALIBRATION.md) statistical targets and balance evidence. [docs/TESTING.md](docs/TESTING.md) test strategy and results. [docs/ANDROID_BUILD.md](docs/ANDROID_BUILD.md) APK build. [docs/ASSET_REGISTER.md](docs/ASSET_REGISTER.md) asset and licence register. [CHANGELOG.md](CHANGELOG.md) history. [CLAUDE.md](CLAUDE.md) working rules.

## Product
Build a polished, offline-first Android cricket game in which the player makes meaningful cricket decisions and a credible simulation resolves the outcomes. Launch mode is single-player against AI. No online multiplayer at launch.

## Launch format and match flow
- T20 is the first complete format.
- Full match flow includes toss, XI selection, innings, scorecard, result, and persistent result.
- ODI, The Hundred and Test are implemented (0.7.0, docs/FORMATS.md) on the same rules architecture; T10 and T5 are shorter T20s. Only the first vertical slice's required scope was T20.

## Player controls
### Batting
Exactly five intents: 1, 2, 3, 4, 6. There is no zero button and no separate running button. Intent is not a guaranteed result; simulation can produce dots, other run counts, boundaries, wickets, or extras.

### Bowling
The user chooses a delivery every ball. Options depend on bowler style and repertoire. Pace examples include yorker, good length, full, short, bouncer, and slower ball. Spin options depend on type and may include stock ball, top-spinner, googly, flipper, slider, or arm ball. Optional line and tactical intent may be provided. Do not show impossible deliveries.

### Fielding
Initial presets: attacking, balanced, defensive, powerplay, death overs, spin attack, boundary protection. Custom placement is a later enhancement and must validate fielding restrictions. Running, turning, fielding, run-outs, and overthrows are simulation-resolved.

## Platform and presentation (approved)
- Android phones, **portrait only**, one-handed play. Base canvas 720x1280, scaled to taller and wider screens. Minimum 40 px top and 56 px bottom safe margins on every screen, plus OS insets.
- Minimum text size 16 canvas px (about 9 dp). Decision controls meet the 48 dp touch guideline; remaining shortfalls are tracked in docs/DESIGN.md section 13.
- Visual direction: flat "sports broadcast graphics" (slabs, chamfered corners, tabular numerals, restrained gold on dark navy). No glossy, glowing or gradient-heavy styling.
- Colour must never be the only carrier of meaning (intents have numbers and names; outcomes have labels).
- The full UI and UX specification is docs/DESIGN.md. It must be updated with any change to flows, controls or visual language.

## Modes and content in the current build
- **Quick Match:** T20, T10, T5 (ODI and Test are shown as unavailable), four difficulty levels, chosen or random venue, user XI, batting order, captain, keeper.
- **Tactix Cup:** 8 fictional teams, 7-round league, top four to semi-finals, final. Abandoning a cup match is a forfeit and counts as a loss.
- **Challenges:** 8 scenarios with 1 to 3 stars, plus a **Daily Challenge** (one scenario per UTC day, day streak).
- **Career (two kinds):** a ladder of four leagues of eight teams (Club T10, State, Franchise, International), each season a Cup on that league's teams; players age, develop and retire and academy youngsters arrive. *Coach Career*: you run a club and, later, a country (one of each at a time); boards set objectives, fans and players have expectations, reputation brings offers and a poor season gets you sacked; finish top two to go up, sign one of three academy prospects each year. *Player Career*: create your own cricketer; you decide only his batting and bowling (the team plays the other balls); his season figures decide call-ups and drops; training focus each off-season; retirement at 40; the captaincy is earned (age, tenure, matches, temperament, reputation, the board's choice) and kept by meeting expectations. A season is a 40-week calendar of competitions in six formats; a person with several teams can only be with one in a week (the higher duty wins, the other plays without him); coaches and captains can lift fans, squad and board with morale actions. Details: docs/CAREER.md, docs/JOBS.md, docs/CALENDAR.md and docs/FORMATS.md.
- **Odds shown to the player:** each shot shows the runs a ball and the chance of a wicket; ODDS lists every outcome; delivery tiles and the bowler picker show the same for bowling. They are the resolver's own arithmetic (docs/CALIBRATION.md).
- **Roster editor:** team names, codes and player names can be edited and copied/pasted as a text file, on the player's own device (built-in content stays fictional).
- Career stats, last 40 matches, best bowling figures, 19 achievements, player cards with every skill dimension, resume of an interrupted match.
- Content is entirely fictional and invented (name pools rewritten so no real cricketer's name can form): 8 national-style teams plus 24 league teams, procedural players with age and potential, 6 venues, 5 pitch types.

## Difficulty (approved)
Rookie, Pro, Veteran, Legend. Difficulty changes AI decision quality (choice randomness, blunder rate, how well it reads the player's history) and execution consistency only. It never changes outcome probabilities in the AI's favour. Coach hints are available on Rookie and Pro only and may use only information visible to the human.

## Anti-exploit rules (approved)
- Repeating the same batting intent or the same delivery is penalised, symmetrically for human and AI, so no single repeated choice may be a winning strategy. Verified by the exploit sweeps in docs/CALIBRATION.md; re-run them after any balance change.
- The engine refuses illegal input (wrong phase, no bowler, intent outside 1/2/3/4/6, mid-over bowler change, bouncer over the limit) and must stay deterministic for a given seed.
- A finished match is counted exactly once. Interrupted saves must recover the last fully resolved delivery.
- Seeds are random per match; restarting a match never replays known outcomes.

## Calibration targets (T20, AI vs AI, evidence in docs/CALIBRATION.md)
About 8 runs per over, about 40% dot balls, about 17% boundary balls, about 6 wickets per innings, innings totals with a standard deviation near 30 runs, 2% or fewer matches decided by 100+ runs, roughly 30% close finishes, chase success close to 50%. These are model targets, **not** validated against real match data.

## First vertical slice acceptance
Two national teams; complete playable T20; toss; XI selection; batting intents; bowler-specific delivery choices; field presets; AI; ball resolution; presentation/animation; scorecard; persistent result.

## Simulation integrity
The match engine is the sole authority for match outcomes. Resolve deliveries into structured events. UI, animation, sound, and rendering consume events and cannot mutate outcomes. Animation timing and frame rate cannot influence results. Use deterministic RNG seeds for reproducible testing.

## AI
AI uses match state, player matchups, observed history, conditions, field, innings phase, tactical objective, and player characteristics. Difficulty affects decision quality and execution consistency, not hidden result rigging. No access to hidden information unavailable to a human.

## Player data
Use multidimensional skill attributes. Separate stable player identity from season-specific team/squad registration. Separate base skill from temporary form, fitness, fatigue, confidence, and match state.

## Content and rights
National teams, real players, competitions, and franchise leagues are desired content over time. The IPL franchise baseline includes Mumbai Indians, Chennai Super Kings, Royal Challengers Bengaluru, Kolkata Knight Riders, Rajasthan Royals, Sunrisers Hyderabad, Delhi Capitals, Punjab Kings, Gujarat Titans, and Lucknow Super Giants. No real-world name, likeness, trademark, logo, kit, or competition branding should be shipped commercially without a documented rights assessment and required permissions.

## Architecture
Inspect the repository before selecting or changing technology. Godot 4/GDScript is a candidate baseline, not a pre-approved migration. Prefer offline-first, data-driven, versioned rules and a modular monolith. Do not add backend services or paid dependencies without demonstrated need and approval.

## Validation
Build deterministic unit/invariant tests and batch simulations. Track scoring, dots, boundaries, wickets, extras, strike rate, economy, partnerships, innings totals, chase success, and phase-specific distributions. Do not claim realism without evidence. Do not claim official DLS unless a validated and authorised implementation exists.

## Quality bar and release gates
A release candidate requires, with evidence recorded in docs/TESTING.md: all engine tests passing; fuzz and monkey (chaos) runs clean; exploit sweeps still showing no dominant fixed strategy; an APK installed and played on at least one physical mid-range Android phone (frame rate, touch targets, safe areas, audio, pause and resume, low storage); and a usability pass against the criteria in docs/DESIGN.md section 13. No performance or device-compatibility claim is made before that.

## Current status (2026-12-27)
Implemented and tested in the Godot 4.7.1 build: everything under "First vertical slice acceptance", plus the modes above. A debug APK (debug-signed, not a release build) is installed, launched and exercised on Android emulators API 10, 14, 15 and 16 in CI (cold start, save/resume across a process kill, pause/resume, 3-button back, chaos stress). Engine, rules, Cup, Challenges, Daily, career, recovery, scoreboard accuracy, commentary, setup and architecture are covered by executable checks (`tests/all.sh`, `tests/qa_modules.gd`, `tests/journeys.sh`, `tests/journey_kill.sh`) whose archived results are in `docs/qa/evidence/`; the requirement-to-test matrix is generated from those results (`docs/qa/TRACEABILITY_MATRIX.md`).
Minimum text size is 20 px on the 720 px canvas (about 10 dp; field markers 16 px) and touch targets are at least 84 px (audit threshold 82 px).
Open items (nothing here is claimed as done): **no physical device has been used** (touch feel, haptics, audio output, battery, thermal behaviour and real GPU frame rate are untested), usability testing, real-data calibration, rights-cleared content, release signing.

## Explicitly deferred
Online multiplayer, backend infrastructure, monetisation, exhaustive real-player databases, every league/competition, custom field editor, career mode, auctions, and additional formats are not first-slice requirements.

## Decisions log
| Date | Decision | Reason |
|---|---|---|
| 2026-12-22 | Stack: Godot 4.4 / GDScript, GL Compatibility renderer, pure-GDScript engine separate from UI. | The repository held only documents; Godot was the proposed baseline and suits a 2D offline Android game. |
| 2026-12-24 | Engine upgraded from Godot 4.4.1 to 4.7.1. | Emulator CI on 4.4.1 failed on Android 10 (engine re-initialisation crash, SIGILL) and Android 16 (canvas shader link failure) while 14 and 15 passed. The studio's Traybound project passes the same four emulators on 4.7.1; all 12,266 engine checks and the UI drives pass unchanged on 4.7.1. |
| 2026-12-22 | **Portrait phone orientation** (720x1280 base, `canvas_items`/`expand` stretch). | Owner confirmed the game is for portrait Android phones. The supplied mock-ups were landscape and were adapted. |
| 2026-12-22 | Launch content is **fictional** (8 teams, procedural players, 6 venues). Real teams, players and leagues stay out until rights are cleared. | Rights and licensing rules above. |
| 2026-12-27 | Career modes (Captain and Player), odds shown to the player, roster editor, mismatch weight so ratings matter more, invented name pools. | Player-perspective audit: opaque odds, thin content, no long-term hook; real names/leagues need rights the project does not have, so the editor lets players type their own. | 
| 2026-12-22 | Added Tactix Cup (8-team league plus playoffs) and 8 Challenge scenarios on top of Quick Match. | Replay value beyond a single match; all modes use the same engine. |
| 2026-12-22 | Four AI difficulty levels (Rookie, Pro, Veteran, Legend) change AI decision quality and execution only. Coach hints on Rookie and Pro only. | "No secret outcome rigging" rule. |
| 2026-12-23 | Predictability rule: repeating a batting intent adds a bowling bonus (none for intent 1, growing with the intent's risk and the length of the repeat); repeating a delivery adds a batting bonus. Symmetric for human and AI. | Always-4 scored nearly as well as smart play at Veteran (a loophole). |
| 2026-12-23 | Skill edge compressed (`skill` 0.3, `offset` 43). | Innings SD was 55 and a quarter of matches were decided by 100+ runs; the strongest team beat the weakest 100% of the time. |
| 2026-12-23 | Visual direction changed from glossy and glowing to flat broadcast graphics (chamfered slabs, no glow). | Owner feedback that the first design looked "AI-like". |
| 2026-12-23 | Daily Challenge and day streak added; no currencies, timers or purchases. | Retention without dark patterns. |
| 2026-12-24 | Minimum text size 16 canvas px enforced centrally. | Captions at 12 to 13 px were about 7 dp. |
| 2026-12-24 | Engine inputs validated; toss, elect and innings break idempotent; bowler fixed for the whole over; saves atomic with backup and SHA-256; match recording idempotent. | Adversarial testing found a bouncer-limit bypass, double-tap match corruption, a save-loss window and a double-count path. |
| 2026-12-24 | Attacking field gets a deep fielder; `close` catcher coefficient 2.2; `w` 0.58. | Attacking field was strictly worse than Balanced. |
| 2026-12-24 | Debug APK built with distro SDK tools because the Google SDK host was unreachable. It is debug-signed only; no release key exists. | Build environment limits; see docs/ANDROID_BUILD.md. |
