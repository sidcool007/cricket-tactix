# Match engine

The engine (`src/engine/`) is plain GDScript with no dependency on nodes, rendering, audio or timing. It can run headless (all tests do).
UI and animation consume the **event** returned by each ball; they cannot change state.

## State
`CricketMatch.s` is a plain `Dictionary` (serialisable with `var_to_bytes`): teams/XI, venue, rules, toss, innings array, phase
(`toss` → `play` → `break` → `play` → `done`), result, ball counter, per-player match form and the user's recent intent history.
Each innings holds score, wickets, legal balls, striker/non-striker, bowler, per-batter and per-bowler cards, extras, fall of wickets,
partnership, overs log, field preset, free-hit flag and dot streak. Scenario matches carry earlier runs as a labelled `extras.pre` bucket so
scorecard invariants still hold.

## Delivery pipeline (`play_ball`)
1. **Context** (`ball_ctx`): batter, bowler, intent, delivery, line, plan, form, confidence, pressure (dot streak, required rate, wickets), bowler fatigue and morale,
   repetition penalty, venue (pitch, swing, dew, outfield), innings fraction, field coverage per batter-relative sector.
2. **RNG**: seeded from `(match seed, innings, ball counter)`. Resuming from a save therefore reproduces the same future.
3. **Bowler execution** (spread) → wide / no-ball roll (line and difficulty affect spread).
4. **Sector** sampling from the intent's base shot map, line, and field.
5. **Outcome weights** from the intent table, modified by skill edge `(bat_eff − bow_eff − offset)/50 × skill + delivery fit×fit + (rep_pen − read_pen)/50`, pressure, field strength, pitch and phase.
6. **Resolution**: dot / 1 / 2 / 3 / 4 / 6 / wicket, plus byes, leg-byes and overthrows. Wicket kind and fielder are sampled from sector, delivery and field (bowled, caught, LBW, run-out, stumped, hit-wicket).
7. **Apply** (`_apply`): updates cards, strike rotation (odd runs, end of over), fall of wickets, free hit, milestones, innings end, result.
8. **Event** dictionary returned: innings, over/ball label, bowler, batter, intent, delivery, quality, extra, runs, boundary, wicket details, sector/angle/distance, flags, running score, commentary text.

## Rules (`rules.gd`)
Versioned dictionaries. T20 / T10 / T5 variants share one structure: overs, powerplay overs, max bowler overs (⌈overs/5⌉), 2 outside the circle in powerplay (5 after), bouncers per over (2), free hit, super over. Powerplay legalisation moves excess outside fielders in automatically.
Ties go to a super over (1 over, 2 wickets, repeated up to three times, then a tie). **No DLS or rain rules are implemented**, and none are claimed.

## AI (`ai.gd`, `difficulty.gd`)
- Value model: resources-by-wickets table (DLS-*shaped* but explicitly **not** DLS), projected score in the first innings, win probability in the chase.
- Decisions: 1-ply expectimax over the resolver's own outcome probabilities, softmax by temperature (`tau`), a blunder rate, and a "read" of the human's observed intent history (visible information only).
- Levels: Rookie / Pro / Veteran / Legend change `tau`, blunder rate, read strength and execution spread only. Outcome tables are identical for everyone.
- Coach hints reuse the same evaluation and are limited to Rookie and Pro.
- `quick_*` heuristics drive background fixtures (tournament) at ~40 ms per match.

## Persistence
`SaveStore` writes `magic | version | length | hash | var_to_bytes(payload)` to a temp file and renames atomically. A checkpoint is written after **every resolved ball, before its animation starts**, so a kill during animation restores the last fully resolved delivery. Corrupt or foreign files are rejected and treated as "no save". See `tests/run_tests.gd` for round-trip and mid-match resume tests.

## Known engine limitations
- Batting order is fixed at selection (no mid-innings promotion), no night-watchman logic.
- No substitutes, concussion subs, rain, DLS, or custom field placement (presets only).
- Run-out and overthrow modelling is statistical (no ball-in-flight geometry).

## Predictability ("read") rule
If the batting side plays the same intent for consecutive balls, the bowling side gains a skill bonus on the next one: 2.4 points per extra repeat beyond the first, capped at three repeats, scaled by intent (1: none, 2: 0.5, 3: 0.8, 4 and 6: 1.0). It is symmetric for human and AI batters, uses only information both sides can see (the ball history) and is deterministic. Purpose: remove "spam one button" as a viable strategy.
