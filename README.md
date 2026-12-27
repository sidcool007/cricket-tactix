# Cricket Tactix

An offline-first cricket game built around **cricket judgement, not button-mashing**. A credible, deterministic match engine
resolves every ball; you make the decisions that shift the odds. No ads, no accounts, no tracking, no purchases.

Built with **Godot 4.7 / GDScript** (GL Compatibility renderer). Designed for **portrait Android phones** (720x1280 base, scales to taller and wider phone aspect ratios). All teams, players and venues are **fictional**.

## What you can play
- **Quick Match**: any two teams, T20 / T10 / T5, chosen venue or a random ground, four difficulty levels, your own XI, batting order, captain and keeper.
- **Tactix Cup**: 8 teams, 7 league rounds, top four to the semi-finals, then the final. Every other fixture is played by the same engine, so tables and leaders are earned.
- **Challenges**: 8 hand-built pressure situations (last-over chase, defend the death, collapse, super over...) with 1 to 3 stars each.
- Career stats, match history, achievements, player profiles with every skill dimension.
- **Career modes** (Captain and Player) over four leagues with ageing, retirement, youth and promotion ([docs/CAREER.md](docs/CAREER.md)); real odds shown for every shot and delivery; a roster editor for your own team and player names.

### Controls (the whole game)
| Batting | Bowling | Fielding |
|---|---|---|
| Five intents: **1, 2, 3, 4, 6** (rotate, push, find the gap, boundary, go big). They are intents, never guarantees: any intent can become a dot, a different run count, a boundary, a wicket or an extra. | Pick a **delivery** every ball from the bowler's real repertoire, plus **line** and **plan** (control / normal / attack). Bouncers are limited per over. Impossible deliveries are never offered. | Seven presets (attacking, balanced, defensive, powerplay, death, spin attack, boundary protection). Powerplay restrictions are enforced automatically. |

Difficulty (Rookie / Pro / Veteran / Legend) changes how well the AI captains and executes. It never changes outcome probabilities in the AI's favour.

## Run it
Requirements: [Godot 4.7.x](https://godotengine.org/download) (standard build).

```bash
godot --path . # run the game (opens at the splash screen)
godot --headless --import            # (re)build the class cache after adding class_name files
godot --headless --script tests/run_tests.gd        # engine correctness suite
godot --headless --script tests/smoke.gd            # one full AI-vs-AI match
godot --headless --script tests/calibrate.gd -- 300 quick   # batch calibration (matches, policy)
godot --headless --script tests/strategies.gd -- 40 10 2    # batting exploit check
godot --headless --script tests/bowl_strategies.gd -- 30 20 1  # bowling exploit check
godot --headless --script tests/field_strategies.gd -- 30 20 2  # fielding exploit check
godot --headless --script tests/fuzz_engine.gd -- 150         # adversarial engine fuzzer
godot --headless --path . -- --drive=chaos --matches=5000 --scale=8  # UI monkey tester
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
Start with [docs/DESIGN.md](docs/DESIGN.md) (UI and UX) and [docs/MATCH_ENGINE.md](docs/MATCH_ENGINE.md) (simulation). Product decisions live in [SSOT.md](SSOT.md); working rules in [CLAUDE.md](CLAUDE.md).

## Status (honest)
- Engine, AI, UI and all screens are implemented and exercised by automated tests, an engine fuzzer, a UI monkey tester, a UI-driven full match and cup, and batch simulations. See [docs/TESTING.md](docs/TESTING.md).
- A **debug APK is built in CI and locally** (`com.nerdfoxgames.crickettactix`, VIBRATE only) and passes install, self-played match, restart persistence and a 3,000-event touch storm on **Android 10, 14, 15 and 16 emulators** (GitHub Actions, docs/TESTING.md). It has **never run on a physical phone**: frame rate, battery, and how the sound and vibration feel are unverified. See [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md).
- **Quality evidence trail (0.3.5):** [docs/qa/FINAL_QA_REPORT.md](docs/qa/FINAL_QA_REPORT.md) (sign-off recommendation, results, limits), [docs/qa/DEFECT_REGISTER.md](docs/qa/DEFECT_REGISTER.md), [docs/qa/TRACEABILITY_MATRIX.md](docs/qa/TRACEABILITY_MATRIX.md) (generated from executed results) and the archived raw outputs in `docs/qa/evidence/`. Reproduce with `tests/qa_full.sh <label>`. **No physical phone has been used yet.**
- Statistical realism is *calibrated against stated targets*, not proven against real data. See [docs/CALIBRATION.md](docs/CALIBRATION.md).
- Known design gaps and the usability test plan: [docs/DESIGN.md](docs/DESIGN.md) section 13.

## Rights and content
Teams, players, venues and crests are original and fictional. Fonts are Barlow (SIL OFL 1.1). All sound is original, rendered by `tools/make_audio.py` into `assets/audio/`. See [docs/ASSET_REGISTER.md](docs/ASSET_REGISTER.md).
