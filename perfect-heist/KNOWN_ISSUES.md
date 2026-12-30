# Known issues and open decisions — Perfect Heist

## Not verified (no evidence yet)
- Planning enjoyment, readability of guard vision, retry motivation: need a UI and human playtests (GDD §23, §24).
- Android performance/export: nothing built for Android yet.

## Limitations
- Solver: A* is fast on solvable missions (m3 ~18k states) but proving a non-trivial mission *unsolvable* still means exhausting the space and may hit the state cap (`exhausted` is false then; treat as unknown).
- Bresenham LOS is not symmetric (guard→cell is authoritative); diagonal corner cases follow Bresenham, not "permissive" LOS.
- Guards freeze/investigate but there is no PURSUE/SEARCH-area phase, alert propagation between guards, or hearing; ALERT ends the mission.
- Freeze-on-sight makes any sighting costly; missions were retuned only via the solver, not human feel. Difficulty is unvalidated.
- Two guards alerting in the same tick: only the first (index order) is reported as the cause; both detection events are logged.
- `move_to` uses a fixed shortest path; routes needing a specific longer path must be expressed with intermediate waypoints.
- Replay: execution playback with pause/step/speed exists; no event-by-event jump list or guard-state inspector yet.
- UI is desktop/landscape mouse-driven; touch ergonomics, portrait layout and Android export are untested. Board is small on wide maps.
- No audio, no intelligence-points system (equipment is only the noisemaker), no saves or campaign screen (mission picker is a dropdown).

## Open design decisions
- Whether contingency tokens (GDD §11) ship: requires the A/B experiment in Milestone 4.
- Whether close-range doubling (+2) is understandable to players; revisit after playtests.
