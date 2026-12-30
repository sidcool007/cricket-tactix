# Known issues and open decisions — Perfect Heist

## Not verified (no evidence yet)
- Planning enjoyment, readability of guard vision, retry motivation: need a UI and human playtests (GDD §23, §24).
- Android performance/export: nothing built for Android yet.

## Limitations
- Solver state space grows quickly (≈9k states on 16×9 with one guard); larger missions will need pruning or reference-only checks.
- Bresenham LOS is not symmetric (guard→cell is authoritative); diagonal corner cases follow Bresenham, not "permissive" LOS.
- Guards do not yet react to suspicion (no INVESTIGATE/SEARCH/PURSUE); ALERT ends the mission. Full state machine is a later milestone.
- Two guards alerting in the same tick: only the first (index order) is reported as the cause; both detection events are logged.
- `move_to` uses a fixed shortest path; routes needing a specific longer path must be expressed with intermediate waypoints.
- Replay is a data trace only; no player/step-through UI.

## Open design decisions
- Whether contingency tokens (GDD §11) ship: requires the A/B experiment in Milestone 4.
- Whether close-range doubling (+2) is understandable to players; revisit after playtests.
