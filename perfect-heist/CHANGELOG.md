# Changelog — Perfect Heist

## 0.1.0 — Milestone 1 core
- Tick-based deterministic simulation: map grid, BFS pathfinding, cone + Bresenham line-of-sight vision, looping guard
  patrols, suspicion-meter detection, contact rule, fixed update order.
- Structured plans, rule-based plan validator with explanatory errors, executor producing events, replay trace and debrief.
- Exhaustive solver used as a mission validator (solvable; solvable with either doorway banned).
- Mission `m1_gallery` with 3 reference solutions and 1 known-failure plan.
- 80 headless tests. Design fix during build: first guard patrol let the naive shortest path win; patrol and vision were
  retuned until the naive path failed while all intended approaches stayed solvable.
