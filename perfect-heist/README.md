# Perfect Heist

Offline-first tactical heist planning puzzle (Godot 4.3 / GDScript). Plan a route, watch it run, learn from why it failed.
Design source: the Perfect Heist GDD; decisions in [SSOT.md](SSOT.md).

## Status
Milestones 1-3 of the GDD are implemented in a playable prototype: tick-based stealth simulation with guards that freeze, investigate and resume patrol, planner UI with execution
playback and debrief, cameras, doors, keycards, a noisemaker, and four solver-validated missions. 192 headless tests pass. UI was checked by
rendered screenshots (`docs/screenshots/`), **not** by human playtesting, so enjoyment/readability are unproven. Not built:
intelligence points, contingency experiment (M4), audio, campaign/saves, Android export. See [KNOWN_ISSUES.md](KNOWN_ISSUES.md).

![Planned route, Back Office](docs/screenshots/3_planned.png)
![Failure debrief, The Vault](docs/screenshots/6_fail.png)

## Play
Open `perfect-heist/` in Godot 4.3 and run. Tap the map to add moves, use the action buttons, drag the slider to study patrols,
press EXECUTE PLAN.

## Run the tests
```
GODOT=/path/to/godot-4.3 ./run_tests.sh      # or put `godot` on PATH
```
Godot 4.3 headless is all that is needed. `tools/analyze.gd <mission_id>` runs the solver, alternatives and reference plans for a mission (use it to author missions);
`tools/shot.gd` renders screenshots (needs `xvfb-run` and `--rendering-driver opengl3`).

## Layout
- `src/sim/` — `map_grid`, `pathfinding`, `vision`, `guard`, `camera`, `mission`, `simulation` (authoritative engine), `plan`,
  `plan_validator`, `executor` (run + debrief), `solver` (automated mission validation).
- `src/app/` planner + preview controllers; `src/ui/` board renderer and main screen.
- `missions/` — external JSON missions (`m1_gallery`, `m2_back_office`, `m3_vault`, `m4_loading_dock`).
- `tests/run_tests.gd` — unit, integration, determinism and mission tests.
