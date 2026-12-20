# Changelog

## Unreleased — M1: deterministic engine skeleton
- Added Godot 4.4.1 project, PCG32 RNG, versioned T20 rules and resolution model data.
- Added authoritative match engine, delivery resolver, event log, replay, snapshots, atomic checkpoints, event-derived scorecard with consistency checks.
- Added fictional sample squads for ten major nations (`tools/gen_sample_data.py`) and league structure placeholders.
- Added headless batch runner (`tools/sim_runner.gd`) and dependency-free test suite (≈98k assertions; mutation-checked).
- Not included: UI, AI, calibration, Android build. See `docs/match-engine.md` for limitations.
