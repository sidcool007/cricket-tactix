# Cricket Tactix — Design Document

Status as of 22 Dec 2026. Written to be handed to an outside reviewer (for example ChatGPT) for improvement suggestions. It says what exists, what is only planned, and where the design is weakest. Nothing here has been tested on a real phone yet.

## 1. Vision

An offline-first Android T20 cricket game where the player captains a whole team. The fantasy is "I am the captain, every ball is my decision", not "I am one batter with a timing mini-game". Presentation aims for a televised-match feel. Teams, leagues and players are fictional until licensing is cleared.

Pillars:
1. **Judgement beats reflexes.** No timing taps, no button-mashing. Decisions are tactical and have risk.
2. **Intent, not outcome.** Choices shift probabilities; they never dictate results.
3. **Always finishable.** A full match can be played ball by ball, on a stance, or simulated, so it fits a 2-minute or a 20-minute session.
4. **Fair.** The AI sees only what a human could see. Difficulty changes decision quality, never secret outcome rigging.
5. **Respectful monetisation (later).** No energy timers, loot boxes, pay-to-win or intrusive ads. Not designed yet.

## 2. Target player and session

Cricket fans in India first (mobile-first, mid-range Android, often poor connectivity), who like tactics and "what if" decisions. Landscape, one-handed thumbs reaching the bottom bar. Session lengths: a quick Sim match (about 2 minutes), a Stance match (5 to 8), a full-control match (15 to 25).

Assumptions that are not yet validated with real players: that the tactical loop is fun on its own; that Stance and Sim are used rather than seen as cheating; that offline single-player is enough for retention.

## 3. Game modes (current)

| Mode | What the player does | State |
|---|---|---|
| Full control | Picks every ball: batting intent, or bowler delivery + line + plan + field | Playable |
| Stance | Sets Attack / Balanced / Defend; the captain AI plays on and stops when a decision matters (wicket, over end, milestone, tight finish) | Playable |
| Sim | The captain AI plays the whole match | Playable |
| Career (captain, then manager), leagues, seasons, challenges | — | Planned, not built |

Format: T20 only. ODI and Test appear as "coming later" and are not selectable.

## 4. Core loop

Menu → match setup (your side, opponent, difficulty, pitch) → pick Playing XI/batting order → toss (choose bat or field) → innings (decision per ball or per stance) → innings break → second innings → result → rematch or menu. Autosave after every ball; Continue match restores the last fully resolved ball.

## 5. Batting

Exactly five intents: **1 Rotate, 2 Push, 3 Run hard, 4 Drive, 6 Slog** (descriptors: Rotate Strike, Push for Two, Find the Gap, Find the Boundary, Attack the Boundary). No zero button, no run button. Buttons are coloured on a cool-to-hot risk ladder, and the colour is never the only cue (the number and label are always shown).

Any intent can produce a dot, a different run count, a boundary, a wicket or an extra. The batter sees the field but not the delivery (the bowler chooses it hidden). The batter's own ratings and form, the bowler's skill, the field preset, the pitch and the match phase all shift the odds. Higher intents carry higher boundary odds and higher wicket and run-out risk.

## 6. Bowling and fielding

Each ball the player chooses a delivery. Only deliveries the bowler can actually bowl are offered. Pace: yorker, good length, full, short, bouncer, slower ball. Spin: stock, top-spinner, googly, flipper, slider, arm ball. Plus a line (off, stumps, leg) and a plan (control, standard, attack, mix it up). Execution quality (good, average, poor) depends on the bowler's accuracy and delivery difficulty; poor execution raises wide and no-ball odds.

Field presets: attacking, balanced, defensive, powerplay, death overs, spin attack, boundary guard. Some are restricted by phase (powerplay). The player previews a field before applying it. Custom drag-and-drop placement is **not** built.

Run-outs, catches (including dropped catches), stumpings, byes and leg-byes are resolved by the simulation, never by animation.

## 7. Match engine (authoritative)

Godot 4.4 / GDScript, in `engine/`, independent of UI.

- **Delivery pipeline:** execution → extras → batter response (weights for dot/1/2/3/4/6/wicket from intent × delivery × execution × field × phase × conditions × player skill × form) → dismissal type → byes/leg-byes.
- **One structured event per ball** (innings, over, bowler, striker, delivery, intent, field, execution, extra, runs, boundary, wicket with kind and fielder, free hit, score after). Scoreboard, commentary, stats and animation only read events.
- **Rules (data, versioned):** 20 overs, powerplay and death phases, 4 overs per bowler with no consecutive overs, free hit after a no-ball, all-out, chase completion, win by runs/wickets, tie recorded. Rules, player data, pitch presets and AI tables are JSON files.
- **Determinism:** a match is a seed plus a decision log; replay rebuilds it exactly (tested). A separate RNG stream is used for the AI, so replay stays exact.
- **Persistence:** snapshot after every resolved ball, atomic write with checksum and backup. An interruption during animation restores the last fully resolved ball.
- **Invariant checks:** scorecard rebuilt from events must match the engine totals.

## 8. Player model

Not a single overall rating. Batting: technique, power, timing, placement, running, vs pace, vs spin, vs short ball, vs yorker. Bowling: style, repertoire, pace, accuracy, swing, seam, spin, control, stamina. Fielding: catching, throwing, ground fielding. Mental: temperament, pressure response, aggression, consistency. Base ability is separate from form and fitness. 10 fictional nations, 11+ players each, generated deterministically, with roles (bat, bowl, all-rounder, keeper).

Weak spots: fatigue and confidence are modelled thinly (form and fitness exist; in-match confidence and bowler fatigue effects are not); players have no personality in presentation beyond name and ratings; no portraits.

## 9. AI (local, rule-based, no API cost)

Captain AI chooses batting intent, deliveries, bowlers and fields from **public match state only**. It uses an expected-value table (`resource_v1.json`, a dynamic-programming resource table over balls and wickets left) plus situational adjustments. Three difficulties (Rookie / Pro / Legend) change decision quality, not outcome probabilities. Stance scales how much a wicket costs, so Attack, Balanced and Defend visibly differ. Tested: legality, determinism, public-information-only, situational sense, stance ordering, and strength (about 75% or better win rate against random, 60% or better against Rookie).

Optional Coach hint: a hard-level AI suggestion for the player using only what the player can see.

Weak spots: the AI is competent but not characterful (no named captain styles); bowling changes and field changes are simple; tuned against the same engine it plays on, so it may be exploitable by a human in ways not yet found.

## 10. Calibration (honest status)

110-match batch, seed 77, Pro AI: average total 150.7, 8.0 runs per over, dots 39.7%, fours 9.9%, sixes 5.4%, 0.051 wickets per ball, chase success 57.3%. Scoring is highest in the death overs (8.56), then the powerplay (8.32), then the middle (7.53). Zero invariant failures.

These numbers were fitted to approximate public ranges from memory-level sources, **not** validated against licensed ball-by-ball data. Per-phase rates sit somewhat above older source figures. The game claims no realism. Needed next: a sourced dataset, segmentation by pitch and bowler type, and a documented tuning loop.

Known engine gaps: run-out always dismisses the striker; no overthrows, super over, penalty runs, wides with extra runs; no DLS (never to be faked); bowler fatigue and weather effects are placeholders.

## 11. UI/UX

Landscape, Godot code-built UI, 1280×720 base scaling to wide screens (checked at 1280×720, 2400×1080 and 1024×768 by screenshot).

**Visual system:** deep navy and charcoal surfaces (#101820, #18232D, #22313D), gold primary accent (#D8B45A), cricket green, light text (#F4F6F8), danger red for wickets. Central theme tokens. Minimum touch target 64 px.

**Screens built:**
- Home: stadium backdrop, PLAY, CONTINUE MATCH (only when a save exists), Settings.
- Match setup: format cards (T20 only), team pickers (10 nations), difficulty, pitch preset.
- Playing XI: select and order players, captain and keeper, validation.
- Toss: coin, result, bat or field.
- Match screen: two-line scoreboard (score, overs, run rate; target, runs needed, required rate when chasing), stadium ground with stands and crowd, fielder tokens with initials, keeper, bowler, both batters; corner panels for batter, bowler, partnership, this-over chips, pressure bar and commentary; control dial (Every ball / Stance / Sim); bottom action bar with the five intent buttons or the bowling controls; Coach hint; Pause; Scorecard overlay (tabs for each innings); event banners (FOUR!, SIX!, WICKET!, WIDE).
- Pause menu with confirmations, field preview, result screen with Rematch, Settings (volume, sound effects, vibration, Coach default), first-run How to play card.

**Audio:** original synthesised effects (click, bat, four, six, wicket, win). No music, no commentary voice, no ambient crowd loop. Levels untested on a device.

**Animation:** top-down ball path from the bowler to the shot destination; purely cosmetic and skippable; it never decides an outcome.

**Not built yet:** Tactics panel with tabs, separate commentary panel, player cards and profiles, teams and squads screens, statistics and match history, splash/loading, kits and crests, portraits, bowler run-up or batter animation, replays and highlights, milestone celebrations, accessibility options (font scale, colour-blind-safe palette), safe-area handling, a proper tablet or portrait layout.

Mockups and a written UI spec from the owner exist and were used as the direction; the live screen follows them in structure but is more limited (no currency, ratings stars, or player portraits, because none of that exists in the game).

## 12. Technical architecture

- Godot 4.4.1, GDScript, modular monolith: `engine/` (rules, resolver, match, AI, persistence, stats), `data/` (JSON), `ui/` (screens), `tests/`, `tools/`.
- No backend, no telemetry, no ads, no analytics. Offline launch. No INTERNET permission in the debug APK.
- **Tests:** about 98.5k checks (resolver, rules, replay, persistence, AI, calibration shape), plus a full-match UI smoke test that plays a whole match through the real match screen. CI runs both. Mutation checks were used on key tests.
- **Android:** a GitHub Actions workflow builds a debug-signed arm64 APK (minimum Android 7.0, API 24). It builds; it has **not** been installed on a device. Release signing is not set up. Licence: proprietary.

## 13. What is verified and what is not

Verified: engine tests, replay equality, save and resume, AI strength tests, UI smoke test, screenshots on three aspect ratios, APK builds in CI.
Not verified: any real-device behaviour, touch ergonomics, frame rate, battery, audio levels, safe areas and notches, interrupted-app behaviour on a phone, whether the game is fun for strangers.

## 14. Roadmap

1. Device validation of the APK (touch size, text legibility, performance).
2. Tactics panel, commentary panel, player cards, teams and stats screens, splash.
3. Audio: crowd ambience, more cues; accessibility options; safe areas.
4. Calibration with a sourced dataset; fatigue, confidence, weather effects.
5. Progression: leagues, seasons, challenges, captain career, then manager career.
6. Content and licensing review before any real names, kits or marks.
7. Monetisation design (ethical model), release signing, store listing.

## 15. Risks and open design questions

1. **Retention without live-ops.** What brings a player back tomorrow in an offline single-player game? Candidates: seasons, rivalries, daily scenarios ("chase 38 off 18"), unlockable stadiums and kits, achievements. None are built.
2. **Is one tap per ball enough depth?** Five intents plus a field preset may feel shallow after 10 matches. Ideas: batter-bowler matchup hints, bowler fatigue, captain style choices, pressure moments with special decisions.
3. **Stance and Sim as a feature vs a crutch.** Risk that players Sim every match and never learn the game.
4. **Perceived randomness.** Intent is not outcome; will players read bad luck as unfair? How much feedback explains "why did that wicket happen"?
5. **Difficulty and onboarding.** Rookie/Pro/Legend change AI quality only. Is the first match approachable for casual fans who do not know field-setting terms?
6. **Cricket authenticity vs speed.** Commentary is template-based; no real names; credibility depends on convincing variety.
7. **Monetisation that respects the rules above** (no energy, loot boxes, pay-to-win). Options: paid cosmetics, season pass, one-time premium unlock, rewarded ads (the last needs approval).
8. **Licensing.** Real players, leagues and kits need rights; the current plan is fictional content only.
9. **Performance on low-end phones** with a code-drawn field and many small draw calls: unprofiled.
10. **Accessibility.** The risk ladder uses colour plus labels, but there is no colour-blind palette, font scaling or screen reader support.

## 16. Specific asks for the reviewer

- Critique the core loop and suggest what makes it more compelling per ball without adding timing skill.
- Propose a retention and progression design for an offline game that avoids dark patterns.
- Review the batting and bowling decision model for missing meaningful choices.
- Suggest how to present "why it happened" after each ball so luck feels fair.
- Suggest UX improvements for one-handed landscape play and for first-time players.
- Point out cricket-realism gaps in the engine rules and the calibration approach.
- Suggest a testing plan with real players (what to measure in the first 10 minutes).
