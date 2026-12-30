# Changelog — Perfect Heist

## 0.4.0 — Equipment
- Noisemaker (`throw`), validator/solver/planner/UI support, mission `m4_loading_dock` (solvable with and without it). 192 tests.

## 0.3.0 — Guard state machine, A* solver
- Guards now freeze while they see you, and investigate (walk to last-seen cell, search 2 ticks, return to patrol) when they
  lose sight with suspicion left. Deterministic, always terminates. Board shows `!` / `?` glyphs.
- Rule change invalidated old reference plans (m1 needed 36 ticks, was 29); reference solutions regenerated from the solver and
  m3 given a second, panel-based approach. m1 naive plan now fails as `detected` rather than `contact`.
- Solver rewritten from BFS to A*: m1 solves in ~1k states instead of >150k (the old search could not finish once guards had
  more states); proves static unsolvability instantly. Result reports `exhausted`.
- Test I wrote first was vacuous (guard faced away); caught by asserting its precondition and fixed.
- 175 tests.

## 0.2.0 — Milestone 3 content + playable UI
- Cameras (rotation, blind phases, panel disable), doors, locked doors and keycards; key-aware pathfinding/validation.
- Missions `m2_back_office` and `m3_vault`, each with reference solutions, known failures and alternative-approach checks.
  Design fix: m3's first camera made the panel mandatory; added a blind phase so timing also works.
- Solver ~13x faster (clone no longer rebuilds patrol paths); solver/test data now per mission (`alt_bans`).
- Godot UI: board renderer with vision overlays, planner (tap-to-route + actions), patrol scrubber, execution playback, debrief.
- Fixes found by running it: debrief format-string bug for camera detections; trace seek past the end; dropdown not syncing.
- 160 tests (was 80), incl. planner, preview-vs-sim agreement and a UI smoke test.

## 0.1.0 — Milestone 1 core
- Tick-based deterministic simulation: map grid, BFS pathfinding, cone + Bresenham line-of-sight vision, looping guard
  patrols, suspicion-meter detection, contact rule, fixed update order.
- Structured plans, rule-based plan validator with explanatory errors, executor producing events, replay trace and debrief.
- Exhaustive solver used as a mission validator (solvable; solvable with either doorway banned).
- Mission `m1_gallery` with 3 reference solutions and 1 known-failure plan.
- 80 headless tests. Design fix during build: first guard patrol let the naive shortest path win; patrol and vision were
  retuned until the naive path failed while all intended approaches stayed solvable.
