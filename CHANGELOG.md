# Changelog

## Unreleased
- Godot 4.4 project: deterministic T20/T10/T5 engine, delivery pipeline, fielding presets, extras, dismissals, super over, save/restore checkpoints.
- AI captain and batter/bowler decision model with four difficulty levels; Sim Over uses the same difficulty-bound heuristics as background fixtures.
- Fictional content: 8 teams, procedural squads, 6 venues, 5 pitch types.
- Modes: Quick Match, Tactix Cup (league and playoffs), 8 Challenges with stars, achievements, career stats and history.
- Full portrait (720x1280) phone UI: match screen, setup wizard, teams, stats, settings, tournament, challenges, result, overlays.
- Calibration pass: `CAL.fit` (0.5) and `CAL.death` (8.0) added after the bowling-exploit check showed a single delivery policy dominating.
- Dev tooling: batch calibration, exploit checks, UI-driven full-match bot (`--drive`), screenshot hook.
- Known: no Android build or on-device validation has been done. See docs/TESTING.md.
