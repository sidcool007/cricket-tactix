# Cricket Tactix

An offline-first cricket game built around **cricket judgement, not button-mashing**. A credible, deterministic match engine
resolves every ball; you make the decisions that shift the odds. No ads, no accounts, no tracking, no purchases.

Built with **Godot 4.4 / GDScript** (GL Compatibility renderer). Designed for **portrait Android phones** (720x1280 base, scales to taller and wider phone aspect ratios). All teams, players and venues are **fictional**.

## What you can play
- **Quick Match**: any two teams, T20 / T10 / T5, chosen venue or a random ground, four difficulty levels, your own XI, batting order, captain and keeper.
- **Tactix Cup**: 8 teams, 7 league rounds, top four to the semi-finals, then the final. Every other fixture is played by the same engine, so tables and leaders are earned.
- **Challenges**: 8 hand-built pressure situations (last-over chase, defend the death, collapse, super over...) with 1 to 3 stars each.
- Career stats, match history, achievements, player profiles with every skill dimension.

### Controls (the whole game)
| Batting | Bowling | Fielding |
|---|---|---|
| Five intents: **1, 2, 3, 4, 6** (rotate, push, find the gap, boundary, go big). They are intents, never guarantees: any intent can become a dot, a different run count, a boundary, a wicket or an extra. | Pick a **delivery** every ball from the bowler's real repertoire, plus **line** and **plan** (control / normal / attack). Bouncers are limited per over. Impossible deliveries are never offered. | Seven presets (attacking, balanced, defensive, powerplay, death, spin attack, boundary protection). Powerplay restrictions are enforced automatically. |

Difficulty (Rookie / Pro / Veteran / Legend) changes how well the AI captains and executes. It never changes outcome probabilities in the AI's favour.

## Run it
Requirements: [Godot 4.4.x](https://godotengine.org/download) (standard build).

```bash
godot --path . # run the game (opens at the splash screen)
godot --headless --import            # (re)build the class cache after adding class_name files
godot --headless --script tests/run_tests.gd        # engine correctness suite
godot --headless --script tests/smoke.gd            # one full AI-vs-AI match
godot --headless --script tests/calibrate.gd -- 300 quick   # batch calibration (matches, policy)
godot --headless --script tests/strategies.gd -- 40 10 2    # batting exploit check
godot --headless --script tests/bowl_strategies.gd -- 30 20 1  # bowling exploit check
```
UI automation (needs a display or `xvfb-run`): `godot --rendering-driver opengl3 -- --drive=1 --matches=1` presses real buttons through a whole match;
`tests/shot.sh <screen> out.png` renders any screen to a PNG.

## Repository layout
```
src/engine/   authoritative simulation (rules, resolver, match state machine, AI, content, tournament, save store)
src/app/      autoloads (Game state/persistence, procedural Sfx), root scene and dev hooks
src/ui/       design system (tokens, buttons, tiles, crest, field view) and screens/
tests/        correctness, calibration and exploit tooling
docs/         engine, calibration, testing, assets and recovery documentation
```
Start with [docs/MATCH_ENGINE.md](docs/MATCH_ENGINE.md). Product decisions live in [SSOT.md](SSOT.md); working rules in [CLAUDE.md](CLAUDE.md).

## Status (honest)
- Engine, AI, UI and all screens are implemented and exercised by automated tests, a UI-driven full match, and batch simulations. See [docs/TESTING.md](docs/TESTING.md) for exact results and gaps.
- **Not yet validated:** an Android build (no SDK or export templates were available where this was developed), on-device performance and thermal behaviour, touch ergonomics on real hardware, audio on real hardware, and any release profiling. `export_presets.cfg` is provided but untested.
- Statistical realism is *calibrated against stated targets*, not proven against real data. See [docs/CALIBRATION.md](docs/CALIBRATION.md).

## Rights and content
Teams, players, venues and crests are original and fictional. Fonts are Barlow (SIL OFL 1.1). All sound is synthesised at runtime. See [docs/ASSET_REGISTER.md](docs/ASSET_REGISTER.md).
