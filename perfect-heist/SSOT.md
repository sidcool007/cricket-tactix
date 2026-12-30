# Perfect Heist — Single Source of Truth (design decisions)

Source spec: PERFECT_HEIST_GDD_Claude_Code_Spec.md v1.0 (owner-supplied; not stored in the repo). This file records the decisions made where the
GDD left choices open. Changing any rule below can change mission outcomes: update tests and `CHANGELOG.md` with it.
This game lives in `perfect-heist/` and is independent of Cricket Tactix (root `SSOT.md` / `CLAUDE.md` are unaffected).

## Stack
Godot 4.3 / GDScript. The simulation (`src/sim/`) is pure `RefCounted` scripts: no nodes, scenes, timers or wall-clock use,
so it runs headless and animation can never affect outcomes. Mission data is external JSON (`missions/`).

## Time model (decision)
Discrete ticks. Per tick the player performs exactly one primitive action: move one orthogonal tile, wait, acquire (progress),
or exit. Guards advance one patrol cell per tick.

## Fixed update order per tick
1. Resolve player action. 2. Advance guards (index order). 3. Contact check. 4. Perception + suspicion (index order, post-move
positions). 5. Objectives. 6. Record trace. 7. Terminal check (detection fails the mission even on an exit tick), `tick += 1`.

## Occupancy and contact (decision)
No shared tiles. Player entering a guard's cell, or a guard entering the player's cell (including swaps), is `contact`, an
immediate, explicitly reported failure. Player movement resolves before guard movement.

## Vision (decision)
A guard sees a cell if it is within a 90° cone on the grid (`forward > 0`, `lateral <= forward`), `forward <= vision_range`,
and Bresenham line of sight from guard to cell crosses no wall (endpoints excluded). Facing = direction of the guard's last move.
Guards never see through walls. The on-screen overlay must use `Vision.visible_cells`, the same function detection uses.

## Detection (decision)
Each guard has a suspicion meter. Seen: `+1` per tick, `+2` if Manhattan distance <= `close_range` (default 2).
Unseen: `-1` per tick (floor 0). Reaching `suspicion_threshold` (default 3) = ALERT = mission failure. States: PATROL (0),
SUSPICIOUS (>0), ALERT (>= threshold). No hidden instant detection: the close-range rule is a documented multiplier.
No randomness anywhere in the simulation.

## Plans
Structured actions: `move_to` (shortest path, fixed N,E,S,W tie-break), `wait`, `acquire` (needs `acquire_ticks` ticks on the
target), `exit` (needs the target). The validator rejects only rule violations (walls, unreachable cells, off-target acquire,
exit before target, no termination), never plans that merely differ from a reference solution.

## Mission validation
Each mission ships reference solutions (must succeed with stable tick counts), known failures (must fail with a given
cause), and is checked by `Solver` (exhaustive BFS over tick states): solvable, and solvable with each doorway banned in turn,
proving multiple approaches.

## Failure explanation
Every failure has a structured `cause` and a debrief: what failed, first sighting, detection timeline, a non-spoiler suggestion.

## Deferred (per GDD §2/§11/§17)
Cameras, doors, equipment, intelligence points, contingency tokens (needs A/B experiment), hiding, multiple characters,
replay UI, campaign, saves, procedural missions, UI/audio, Android export.
