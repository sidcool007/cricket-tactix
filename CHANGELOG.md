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
- Visual pass: floodlit backdrop on all screens, drawn vector icons, glossy primary buttons, tinted intent tiles, animated menu ball, team-coloured score bar.
- Daily challenge with a day streak (one scenario per UTC day), first-run How to Play guide, confetti on wins and sixes, chase/innings progress strip tinted by pressure.
- Coach delivery hint is now a seeded pick among the top three options instead of the optimum.
- Safe margins: 40 px top and 56 px bottom minimum on every screen.
- Drive bot waits for screen transitions (fixes a race that stalled multi-match runs).
- Restyle: flat broadcast-graphics look (chamfered shapes, no glows or gloss, drawn menu illustration, diagonal title slab).
- Hit effects: tapering ribbon behind boundary shots and a brief hit-stop on contact for fours, sixes and wickets.
- Engine: predictability rule so repeating one attacking intent no longer works. Balance sweep results in docs/CALIBRATION.md.
- Restyle applied to every screen: splash uses the diagonal-slab logo, gold tick on screen titles, numbered challenge cards. Removed the unused stadium-art class.
- Balance: player-skill edge compressed (`skill` 0.3) after probes showed blowouts and a 100% strongest-team win rate. Innings SD 55 to 30, 100+ run margins 25% to 2%, close finishes 8% to 30%.
- Dev tooling: `--drive=cup` plays a whole Tactix Cup through the UI; `tests/spread_probe.gd`, `tests/strength_probe.gd`, `tests/margin_probe.gd`.
- Legibility floor: no text below 16 canvas px (about 9 dp on a typical phone).
- Android: first debug APK exported and signature-verified (see docs/ANDROID_BUILD.md). Not yet run on a device.
- Fixes from adversarial testing: engine refuses illegal input; toss, elect and innings-break are idempotent; bowler cannot be changed mid-over (bouncer limit could be bypassed); saves are atomic with .bak and .tmp recovery and SHA-256 checksums; a finished match can never be counted twice; Attacking field is now a real trade-off rather than a trap.
- Dev tooling: engine fuzzer, chaos (monkey) bot, field strategy sweep.
- Docs: new docs/DESIGN.md (UI, UX, interaction, accessibility, known gaps, usability plan); SSOT updated with platform and presentation rules, modes, difficulty, anti-exploit rules, calibration targets, release gates, status and new decisions; README status corrected.
