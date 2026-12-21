# Changelog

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
