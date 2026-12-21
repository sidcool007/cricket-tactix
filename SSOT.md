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
**2026-12-20 (owner delegated technical choices; recorded here):**
- **Stack:** Godot 4.4.1 + GDScript, free tooling, no Android Studio in the authoring workflow. See `docs/decisions/0001-stack.md`.
- **Content for now:** national teams use real country names with entirely **fictional players**; leagues use **original placeholder names** that mirror the structure of the major T20 leagues (`data/competitions/leagues_v1.json`). No real player, club, league or board names, logos or kits until a rights assessment is complete. Squad data is separate from player identity so real data can be swapped in later.
- **First-slice teams:** any two of ten sample nations (India, Australia, England, Pakistan, South Africa, New Zealand, West Indies, Sri Lanka, Bangladesh, Afghanistan).
- **Testing:** dependency-free in-repo runner.

## Engagement principles (healthy "one more match", no dark patterns)
- A full T20 should be finishable in about 10–15 minutes, with skippable animation, so a session never feels long.
- Every ball is a real decision with visible tension: required rate, pressure moments, last-over drama.
- Honest, instant feedback ("why that worked") that teaches cricket judgement without exposing hidden state.
- Seeded **Scenario and Daily Challenge** modes (e.g. "14 needed off 6, 2 wickets in hand"): the deterministic engine makes these offline, fair and shareable. Post-slice.
- Progression through career, seasons, form, rivalries and milestones; cosmetics only. No energy timers, loot boxes or pay-to-win (as in CLAUDE.md).
- Highlights and replays generated from the event log; shareable scorecards.

## Decisions (owner-approved, Dec 2026)
- Play-mode dial per match: Full control, Stance (plays on until changed or stopped; pauses on wicket, over end, powerplay end, milestone, tight finish) and Sim. Career wrappers (captain, then manager) follow the first slice; a single-batter career is out of the first wave.
- Opposition, Stance and Sim AI is local, rule-based expected-value code: no LLM or API calls and no running cost. It sees public information only and knows the published model; difficulty changes decision quality, never outcomes.

## Decisions (owner delegated, 2026-12-21)
- Licence: proprietary, all rights reserved (`LICENSE`); revisit if open-sourcing is wanted.
- Android baseline: landscape only, arm64-v8a, minimum API 24 (Android 7.0; Godot 4.4 floor), target mid-range phones from about 2019. Debug APKs from CI (`android.yml`, throwaway debug keystore, no secrets, no INTERNET permission). Release signing needs the owner's keystore and is not set up.
