# Match engine (M1)

Authoritative, UI-independent. Source: `engine/`. Rules: `data/rules/t20_v1.json`. Resolution weights: `data/models/resolution_v1.json`.

## Flow
`do_toss(winner, choice)` → `start_innings()` → per over `set_bowler(id)` → per ball `play_ball(delivery, intent, field)` → events. Invalid input returns `{"error": ...}` and changes nothing.

Allowed choices come from the engine, never the UI: `legal_bowlers()`, `legal_deliveries(bowler)`, `legal_field_presets()`. Intents are exactly 1, 2, 3, 4, 6.

## Delivery pipeline (`engine/resolve/resolver.gd`)
1. **Execution** (good/average/poor) from bowler accuracy × delivery difficulty.
2. **Extras:** wide, no-ball (poor execution raises wide odds). A wide ends the resolution.
3. **Batter response:** weights for dot/1/2/3/4/6/wicket = intent base × delivery × execution × field preset, then skill adjustments (batter power/timing/technique vs the bowler's skill and accuracy, plus form).
4. **Dismissal:** kind weighted by delivery (bowled, lbw, caught, caught-behind, stumped, run-out, hit-wicket); run-out risk scales with intent. Catches can be dropped (fielder catching). No-ball/free hit: only run-out.
5. **Byes / leg-byes** on otherwise dead legal balls.
An intent is never a promised outcome; every outcome has non-zero probability only where the table allows it.

## Event (one dictionary per delivery)
`innings, over, ball_in_over, phase, legal, bowler, striker, non_striker, delivery, intent, field, execution, extra, bat_runs, extra_runs, total_runs, boundary, free_hit, wicket{kind,batter,fielder}, dropped_catch, score_after{runs,wkts,balls}, innings_end`. Scoreboard, commentary, stats and animation read events; none can change them.

## Determinism and recovery
Match = seed + `decisions` log. `MatchEngine.replay()` rebuilds it exactly. `to_dict()/from_dict()` snapshots resolve to the last fully applied delivery; `engine/persistence/checkpoint.gd` writes atomically with checksum and `.bak` fallback.

## Implemented rules
Legal-ball counting, strike change (odd runs, over end, run-outs), over/bowler limits (4 overs, no consecutive), powerplay/death phases with field-preset restrictions, free hit, all-out, overs complete, chase completion, win by runs/wickets, tie recorded.

## Known limitations (do not treat as done)
- Probabilities are **uncalibrated placeholders**. Sample output (300 sims, baseline policy): ~160 avg total, ~8.4 rpo, ~5.5% wickets/ball, 36% dots. These are diagnostics, not evidence of realism. Target ranges still need sourced, licensed data (M4).
- Not yet: super over, penalty runs, overthrows, wides with extra runs, leg-side stumpings on wides, retired/substitute, DLS (never to be faked), line input, bowler fatigue/conditions, real AI (the baseline policy is a harness tool only).
- Run-out always dismisses the striker; non-crossing catches are not modelled.
- Cross-platform float determinism unverified on ARM hardware.

## Player model (M2)
Delivery quality blends bowler skill, accuracy, conditions (swing, seam, turn, bounce, dew) and fatigue; batter quality blends skill, confidence, settling-in, pressure response and matchup (vs short, vs yorker). Line and mode shift wides, dismissal type and risk. If the bowler repeats a delivery, batters read it (`predict`); variation mode reduces that. The stock good-length ball is the safe default; variations win through matchups, conditions and unpredictability, not on raw averages. All numbers are provisional until M4 calibration.


## Captain AI (M3)

- Input: `MatchEngine.view()` only (public state). Output: delivery/line/mode/field plan and batting intent through normal engine inputs, so every AI decision is in the decision log.
- Method: expected value over `Resolver.expected_probs()` (execution marginalised), next-state value from `data/ai/resource_v1.json` (runs still to come by overs left and wickets; built by value iteration). Chasing converts to a logistic win probability around the target.
- Intent choice is softmax over expected values scaled to their spread; the bowler stage-searches delivery, then mode and line, then field.
- Difficulty: easy {noise 2.5, lapse 0.25, temp 0.8}, normal {0.8, 0.08, 0.30}, hard {0.08, 0.01, 0.12}. No outcome rigging.
- Regenerate the table after any `intent_base` or model change: `godot --headless --path . --script res://tools/gen_resource_dp.gd 2>&1 | tail -1 > /tmp/dp.json && cp /tmp/dp.json data/ai/resource_v1.json`.
- Limits: scoring calibration pending (M4); run-out always dismisses the striker; no overthrows, super over, penalties or DLS.
