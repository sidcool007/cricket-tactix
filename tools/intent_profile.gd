extends SceneTree
## Prints expected runs/ball and wicket probability per batting intent for a generic
## mid-quality batter vs bowler, balanced field. Used to keep the intent trade-offs
## meaningful (see docs/match-engine.md). Run: godot --headless --script res://tools/intent_profile.gd
const Data = preload("res://engine/core/data.gd")
const Resolver = preload("res://engine/resolve/resolver.gd")
const RUNS := [0, 1, 2, 3, 4, 6, 0]
func _init() -> void:
	var model := Data.model()
	var nat := Data.nations()
	var bat_by := {}
	for p in nat.ind.players: bat_by[p.id] = p
	var bowl_by := {}
	for p in nat.aus.players: bowl_by[p.id] = p
	var order: Array = []
	for id in nat.ind.xi: order.append(bat_by[id])
	var bowlers: Array = []
	for id in nat.aus.xi:
		if bowl_by[id].bowling.style != "none": bowlers.append(bowl_by[id])
	bowlers.sort_custom(func(a, b): return a.bowling.main > b.bowling.main)
	var fielders: Array = []
	for id in nat.aus.xi: fielders.append(bowl_by[id])
	for label in [["top order (#2)", 1], ["middle (#5)", 4], ["tail (#9)", 8]]:
		for bw in [bowlers[0], bowlers[bowlers.size() / 2], bowlers[bowlers.size() - 1]]:
			var row := "%-14s bowler main %2d acc %2d |" % [label[0], bw.bowling.main, bw.bowling.accuracy]
			for intent in [1, 2, 3, 4, 6]:
				var er := 0.0
				var ew := 0.0
				for d in bw.bowling.repertoire:
					var ctx := {"bowler": bw, "striker": order[label[1]], "delivery": d, "intent": intent, "field": "balanced", "line": "stump", "mode": "standard", "free_hit": false, "fielders": fielders, "keeper_id": "", "cond": Data.conditions("balanced"), "bstate": {"balls": 12, "conf": 50}, "spell_balls": 6, "pressure": 0.0, "predict": 0.0, "field_avg": {"ground": 58.0, "throwing": 58.0}}
					var p: Array = Resolver.expected_probs(model, ctx)
					for k in 7: er += p[k] * RUNS[k]
					ew += p[6]
				er /= bw.bowling.repertoire.size(); ew /= bw.bowling.repertoire.size()
				row += " %d: %.2f/%.3f" % [intent, er, ew]
			print(row)
	quit()
