# Changelog

## M5e — Commentary feed
- Right panel now shows a rolling 3-ball commentary feed (newest ball larger; wickets red, boundaries gold) instead of a single overwritten line. UI only; engine untouched.
- Newest commentary entry shows a one-line "Why" derived only from fields the engine already records (execution quality, intent, extras, dismissal). Descriptive, not a causal model; it never feeds outcomes.

## Unreleased — M5d: home, settings, audio, tutorial

- Hero home screen (PLAY, CONTINUE MATCH, Settings); match setup is its own screen.
- Settings: master volume, sound effects, vibration, coach hint default; persisted in `user://settings.cfg`.
- Original procedurally synthesised SFX (click, bat, four, six, wicket, win); no third-party audio. Not heard on a device yet: levels are untested.
- First-run How to play card.

## Unreleased — M6a: Android debug APK in CI

- `export_presets.cfg` (arm64, no INTERNET permission), `.github/workflows/android.yml` (throwaway debug keystore, no secrets), ETC2/ASTC import enabled. APK builds in CI (about 90 s). Not tested on a device. Licence: proprietary; baseline in SSOT.md.

## Unreleased — M5c: broadcast field and HUD (per UI/UX spec)

- Ground redrawn with stands, crowd, advertising ring, floodlights, mown stripes; player tokens with initials (fielders, WK, bowler, striker, non-striker).
- Match HUD: two-line scoreboard (score, overs, CRR, target/need/RRR), dial in the top bar, batter/bowler and over/commentary as corner overlays so the field dominates.
- Verified: ui_smoke OK; screenshots at 1280x720 and 2400x1080. Not verified: device, touch, performance.

## Unreleased — M5b: UI aligned to the UI/UX final spec

- Spec palette in `ui/theme.gd` (one token set); batting intents now show the spec descriptors (Rotate Strike, Push for Two, Find the Gap, Find the Boundary, Attack the Boundary) under a large number. Still exactly 1, 2, 3, 4, 6.
- Scoreboard: target, runs needed from balls, CRR and RRR; batter strike rates.
- Pause menu (Resume, Scorecard and commentary, Restart and Exit with confirmation); overlays block the controls behind them.
- Field preview before applying a preset (Apply/Cancel). Presets come from the engine's legal list.
- Scorecard as aligned tables (R, B, 4s, 6s, SR; O, R, W, Econ), fall of wickets, and a Commentary tab built only from the event log.
- Safe-area insets applied to the match screen and overlays.
- `tools/ui_smoke.gd` also checks the five intents, overlays, confirm dialog, field preview and the commentary tab.
- Not done (see `docs/ui.md` gap list): format/venue/XI/captain setup, splash, teams/stats/settings screens, audio, custom field placement, player cards, device validation.

## Unreleased — M5: playable match UI

- Code-built Godot UI (`ui/`): menu (10 fictional nations, Rookie/Pro/Legend, pitch presets), toss, full match screen, scorecard overlay, result panel, rematch. Landscape 1280x720 base, scales to 2400x1080 and 1024x768 (checked by screenshot).
- Control dial on the match screen: Every ball / Stance / Sim. Batting shows five risk-coloured intents (1 Rotate, 2 Push, 3 Run hard, 4 Drive, 6 Slog); bowling shows only deliveries the bowler can bowl, plus line, plan and field preset. Touch targets are at least 64 px (plan row 52 px).
- Fairness: the batter sees the field but not the delivery. The optional Coach hint uses a hard AI on public information only (`CaptainAI.recommend_intent`).
- Animation is cosmetic and skippable; the engine has already resolved the ball. Autosave checkpoint each ball (`user://match_autosave.ctx`), Continue on the menu, cleared when the match ends.
- Tests: `tools/ui_smoke.gd` plays a full match through the real UI (both roles, autosave and resume, stance, sim, scorecard verify, replay equality). Added to CI. Mutation-checked (removing the autosave save is caught). `tools/ui_shot.gd` renders PNGs under xvfb; samples in `docs/screens/`.
- Not done: audio, haptics, tutorial, settings, accessibility options, replays, device testing, performance profiling.

## Unreleased — M4: first calibration pass

- `intent_base` retuned and new `phase_mult` (powerplay/middle/death) in `resolution_v2.json`; AI table `resource_v1.json` regenerated. AI-vs-AI (110 matches): 150.7 avg, 8.00 rpo, 39.7% dots, 9.9% fours, 5.4% sixes, 0.051 wkts/ball, death overs highest. Was 45% dots, 8.6% fours, 8% sixes, death not highest.
- Bands and caveats in `docs/calibration.md` (approximate public sources, not validated data).
- Tests: phase test added; seam-condition test uses a larger sample; powerplay-pause assertion allows a wicket on the 6th ball.

## Unreleased — M3: captain AI and auto-play

- `engine/ai/captain_ai.gd`: local, deterministic expected-value AI (no LLM/API, zero running cost). Uses `Resolver.expected_probs()` and a runs-still-to-come table (`data/ai/resource_v1.json`, value iteration on the game's own model; regenerate with `tools/gen_resource_dp.gd` whenever `intent_base` or the model changes). Batting first maximises expected total; chasing maximises win probability.
- Fairness: AI sees only `Engine.view()` (public information: no RNG, seed or hidden batter confidence). Batter chooses intent seeing the field but not the delivery. AI uses its own RNG stream; the toss winner is drawn from it, not the engine RNG, so decision-log replay stays exact. The AI knows the published model, as an engine knows the rules.
- Difficulty (noise, lapse, softmax temperature) changes decision quality only. Stances attack/balanced/defend scale the cost of a wicket.
- `engine/ai/auto_play.gd`: Sim (whole match) and Stance mode (`play_until_interrupt`: wicket, over end, powerplay end, 50/100, tight finish, match over).
- Intent economy reshaped into a risk ladder so the best intent depends on wicket value and field.
- Measured (fixed seeds, nations alternated): hard beats random 95% (76/80), hard beats easy 84%, hard beats normal 61%.
- Known: AI-vs-AI scoring is not calibrated (about 45% dots, 8.6% fours, 8% sixes, 147.9 avg); deferred to M4.
- `tests/test_ai.gd`: legality, determinism and exact replay, no hidden information, situational judgement, stance ordering, strength and ladder, interrupt coverage. Mutation-checked.

## Unreleased — M2: player model

- Player schema v2 (`data/teams/nations_v2.json`): batting (technique, power, timing, placement, running, vs pace/spin/short/yorker), mental (temperament, pressure response, aggression, consistency), bowling (main, swing, seam, accuracy, control, variation, stamina), fielding, fitness, form. No v1 migration (pre-release).
- Pitch/conditions presets (`data/models/conditions_v1.json`); bowler plan (line and mode); batter confidence, settling-in, bowler fatigue, pressure; repetition "read" penalty.
- Resolution model v2 (`data/models/resolution_v2.json`); snapshot schema 2, older snapshots are refused, not guessed.
- Tests: `tests/test_model.gd` checks each factor moves outcomes the right way, intents stay uncertain, matchups matter, no variation dominates, spamming a delivery is punished. Two deliberate breakages (repetition term removed, matchup blend zeroed) were caught.
- Limitation: probabilities are provisional and uncalibrated. The baseline-policy batch sim gives about 8.9 runs/over and 168 per innings, higher than typical international T20; calibration is M4.

## M1: deterministic engine skeleton
- Added Godot 4.4.1 project, PCG32 RNG, versioned T20 rules and resolution model data.
- Added authoritative match engine, delivery resolver, event log, replay, snapshots, atomic checkpoints, event-derived scorecard with consistency checks.
- Added fictional sample squads for ten major nations (`tools/gen_sample_data.py`) and league structure placeholders.
- Added headless batch runner (`tools/sim_runner.gd`) and dependency-free test suite (≈98k assertions; mutation-checked).
- Not included: UI, AI, calibration, Android build. See `docs/match-engine.md` for limitations.
