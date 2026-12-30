# Save integrity

## What is written and when
`SaveStore` (`src/engine/save_store.gd`) writes atomically with a SHA-256 checksum and a format version (current 2). A match is saved after every fully
resolved delivery, so an interruption during an animation restores the last resolved ball, never a half-applied visual state (Q-REC-05, Q-REC-07, and
the journeys in `tests/journey_kill.sh`). If the newest file is torn, the previous checkpoint (one ball earlier) is used (Q-REC-07).

## What a load checks
1. The file reads: magic, version and checksum (`SaveStore.read`). A file that does not is **damaged**.
2. `CricketMatch.save_problem(d)` returns the first reason a match cannot be trusted, or "". It checks the shape (keys, types, two teams of eleven,
   a known phase, an innings index in range) **and the cricket**: a player never appears twice in an XI; batting and bowling sides are the two different
   teams; no negative score, wickets or balls; wickets within the rules and equal to the number of batters out; balls within the format's limit; the two
   batters at the crease are different players, both marked in; the bowler is in the XI; the bowlers' balls add up to the innings' balls (not for synthetic
   challenge innings); a finished match has a result. `valid_save` is `save_problem(d) == ""`.
3. Tests: Q-REC-09 corrupts a real mid-innings save in 12 ways and requires each to be refused while the real save is accepted; the format fuzzer
   asserts that every position the engine reaches after every ball is accepted (240 matches, about 2.3 million checks); mutations M100 and M101 remove two
   of the checks and the test goes red.

## When a save cannot be recovered
- A damaged or impossible match file is **set aside** (`SaveStore.quarantine`, never deleted or overwritten silently), the player is told once ("could not
  be restored... set aside. Your career stats are safe."), the resume option disappears, and a new match can be started. The profile, career and Cup are
  separate files and are not touched.
- A damaged profile or career file is set aside the same way and reported; the game starts from defaults for the damaged part only (Q-LIFE-25, Q-REC).
- Nothing in this design repairs a match by guessing: a position that fails a check is refused, not patched.

## Known gaps
- Fixed in this programme: a semantically impossible match that read cleanly used to be dropped from the menu without a message (`has_saved_match`
  returned false but `check_save_health` only looked at unreadable files). It is now set aside and reported once (Q-REC-10, mutation M103).
- Checks of totals (batters' runs plus extras against the innings score) are not in `save_problem`: the extras bookkeeping counts byes as events, so an
  exact reconciliation needs the event log; planned with the event-sequence work.
- The tournament, career and profile saves have their own validators (`Career.valid`, the Cup shape checks) which are structural plus a few invariants;
  they were not extended in this round.
