# Perfect Heist

Offline-first tactical heist planning puzzle (Godot 4.3 / GDScript). Plan a route, watch it run, learn from why it failed.
Design source: the Perfect Heist GDD; decisions in [SSOT.md](SSOT.md).

## Status
**Milestone 1 (basic stealth) core + the headless part of Milestone 2 (plan validation, execution, trace) are implemented
and tested.** There is no UI, audio or Android build yet, so M2's "player can build a plan in an interface" and M1's "vision is
visually understandable" are **not** yet verified. See [KNOWN_ISSUES.md](KNOWN_ISSUES.md).

## Run the tests
```
GODOT=/path/to/godot-4.3 ./run_tests.sh      # or put `godot` on PATH
```
Godot 4.3 headless is all that is needed. Tools in `tools/` (`explore.gd`, `gen_reference.gd`, `try_plan.gd`) are run with
`godot --headless --path . -s res://tools/<name>.gd -- <mission_id>`.

## Layout
- `src/sim/` — `map_grid`, `pathfinding`, `vision`, `guard`, `mission`, `simulation` (authoritative engine), `plan`,
  `plan_validator`, `executor` (run + debrief), `solver` (automated mission validation).
- `missions/` — external JSON missions (`m1_gallery`).
- `tests/run_tests.gd` — unit, integration, determinism and mission tests.
