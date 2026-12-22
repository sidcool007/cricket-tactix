# Cricket Tactix — Single Source of Truth

**Status:** Initial product baseline. Any material change requires an explicit decision and an update to this document.

## Product
Build a polished, offline-first Android cricket game in which the player makes meaningful cricket decisions and a credible simulation resolves the outcomes. Launch mode is single-player against AI. No online multiplayer at launch.

## Launch format and match flow
- T20 is the first complete format.
- Full match flow includes toss, XI selection, innings, scorecard, result, and persistent result.
- ODI and Test are future formats; architecture should allow them without implementing them in the first vertical slice.

## Player controls
### Batting
Exactly five intents: 1, 2, 3, 4, 6. There is no zero button and no separate running button. Intent is not a guaranteed result; simulation can produce dots, other run counts, boundaries, wickets, or extras.

### Bowling
The user chooses a delivery every ball. Options depend on bowler style and repertoire. Pace examples include yorker, good length, full, short, bouncer, and slower ball. Spin options depend on type and may include stock ball, top-spinner, googly, flipper, slider, or arm ball. Optional line and tactical intent may be provided. Do not show impossible deliveries.

### Fielding
Initial presets: attacking, balanced, defensive, powerplay, death overs, spin attack, boundary protection. Custom placement is a later enhancement and must validate fielding restrictions. Running, turning, fielding, run-outs, and overthrows are simulation-resolved.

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

## Explicitly deferred
Online multiplayer, backend infrastructure, monetisation, exhaustive real-player databases, every league/competition, custom field editor, career mode, auctions, and additional formats are not first-slice requirements.

## Decisions log
| Date | Decision | Reason |
|---|---|---|
| 2026-12-22 | Stack: Godot 4.4 / GDScript, GL Compatibility renderer, pure-GDScript engine separate from UI. | The repository held only documents; Godot was the proposed baseline and suits a 2D offline Android game. |
| 2026-12-22 | **Portrait phone orientation** (720x1280 base, `canvas_items`/`expand` stretch). | Owner confirmed the game is for portrait Android phones. The supplied mock-ups were landscape and were adapted. |
| 2026-12-22 | Launch content is **fictional** (8 teams, procedural players, 6 venues). Real teams, players and leagues stay out until rights are cleared. | Rights and licensing rules above. |
| 2026-12-22 | Added Tactix Cup (8-team league plus playoffs) and 8 Challenge scenarios on top of Quick Match. | Replay value beyond a single match; all modes use the same engine. |
| 2026-12-22 | Four AI difficulty levels (Rookie, Pro, Veteran, Legend) change AI decision quality and execution only. Coach hints on Rookie and Pro only. | "No secret outcome rigging" rule. |
