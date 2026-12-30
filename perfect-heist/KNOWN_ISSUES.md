# Known issues and open decisions — Perfect Heist

## Not verified (no evidence yet)
- Planning enjoyment, readability of guard vision, retry motivation: need a UI and human playtests (GDD §23, §24).
- Android performance/export: nothing built for Android yet.

## Limitations
- Solver: ~45k states / ~2.5 s for m3 (2 guards + camera); much larger missions will need pruning or reference-only checks.
- Bresenham LOS is not symmetric (guard→cell is authoritative); diagonal corner cases follow Bresenham, not "permissive" LOS.
- Guards do not yet react to suspicion (no INVESTIGATE/SEARCH/PURSUE); ALERT ends the mission. Full state machine is a later milestone.
- Two guards alerting in the same tick: only the first (index order) is reported as the cause; both detection events are logged.
- `move_to` uses a fixed shortest path; routes needing a specific longer path must be expressed with intermediate waypoints.
- Replay: execution playback with pause/step/speed exists; no event-by-event jump list or guard-state inspector yet.
- UI is desktop/landscape mouse-driven; touch ergonomics, portrait layout and Android export are untested. Board is small on wide maps.
- No audio, no equipment/intelligence systems, no saves or campaign screen (mission picker is a dropdown).

## Open design decisions
- Whether contingency tokens (GDD §11) ship: requires the A/B experiment in Milestone 4.
- Whether close-range doubling (+2) is understandable to players; revisit after playtests.
