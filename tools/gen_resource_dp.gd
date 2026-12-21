extends SceneTree
## Builds data/ai/resource_v1.json by value iteration on the game's own model, so a wicket's
## cost reflects batting depth and the intent trade-off (not observational selection bias).
## Run: godot --headless --script res://tools/gen_resource_dp.gd > data/ai/resource_v1.json
## State: balls left (0..120) x wickets lost (0..9). One generic mid-quality bowler per phase,
## batters taken by batting-order position from the first sample nation (order-position mean).
const Data = preload("res://engine/core/data.gd")
const Resolver = preload("res://engine/resolve/resolver.gd")
const RUNS := [0, 1, 2, 3, 4, 6, 0]
const INTENTS := [1, 2, 3, 4, 6]

func _init() -> void:
	var rules := Data.rules()
	var model := Data.model()
	var nat := Data.nations()
	var bat_team: Dictionary = nat.ind
	var bowl_team: Dictionary = nat.aus
	var by_id := {}
	for p in bat_team.players:
		by_id[p.id] = p
	var order: Array = []
	for id in bat_team.xi:
		order.append(by_id[id])
	var bowl_by := {}
	for p in bowl_team.players:
		bowl_by[p.id] = p
	var bowlers: Array = []
	for id in bowl_team.xi:
		if bowl_by[id].bowling.style != "none":
			bowlers.append(bowl_by[id])
	bowlers.sort_custom(func(a, b): return a.bowling.main > b.bowling.main)
	var generic = bowlers[bowlers.size() / 2]
	var fielders: Array = []
	var ground := 0.0
	var throwing := 0.0
	var keeper := ""
	for id in bowl_team.xi:
		var p = bowl_by[id]
		fielders.append(p)
		ground += float(p.fielding.ground)
		throwing += float(p.fielding.throwing)
		if p.keeper: keeper = id
	var cond := Data.conditions("balanced")
	var V := []
	for b in 121:
		V.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	for b in range(1, 121):
		var balls_done := 120 - b
		var ov := balls_done / 6
		var field := "powerplay" if ov < int(rules.powerplay_overs) else ("death_overs" if ov >= int(rules.death_start_over) else "balanced")
		for w in 10:
			var best := -1e9
			for intent in INTENTS:
				# average the two batters at the crease (order positions w and w+1) and the bowler's repertoire
				var tot := 0.0
				var n := 0
				for pos in [w, mini(w + 1, 10)]:
					var s = order[pos]
					for d in generic.bowling.repertoire:
						var ctx := {"bowler": generic, "striker": s, "delivery": d, "intent": intent, "field": field,
							"line": "stump", "mode": "standard", "free_hit": false, "fielders": fielders, "keeper_id": keeper,
							"cond": cond, "bstate": {"balls": 12, "conf": 50}, "spell_balls": 6, "pressure": 0.0, "predict": 0.0,
							"field_avg": {"ground": ground / fielders.size(), "throwing": throwing / fielders.size()}}
						var p: Array = Resolver.expected_probs(model, ctx)
						var ev := 0.0
						for k in 7:
							var nxt: float = V[b - 1][w + 1] if (k == 6 and w + 1 < 10) else (0.0 if k == 6 else V[b - 1][w])
							ev += float(p[k]) * (RUNS[k] + nxt)
						tot += ev
						n += 1
				best = maxf(best, tot / float(n))
			V[b][w] = best
	var S := []
	for b in 121:
		var row := []
		for w in 11:
			row.append(snappedf(6.5 * sqrt(float(b) / 6.0) * (1.0 - 0.04 * w) if w < 10 else 0.0, 0.01))
		S.append(row)
	# store per over (0..20) to keep the file small: balls = o*6
	var R := []
	var Ss := []
	for o in 21:
		var r := []
		var sr := []
		for w in 11:
			r.append(snappedf(V[o * 6][w] if w < 10 else 0.0, 0.01))
			sr.append(S[o * 6][w])
		R.append(r)
		Ss.append(sr)
	print(JSON.stringify({"version": 2, "note": "value iteration on resolution_v2 by tools/gen_resource_dp.gd; provisional", "R": R, "S": Ss}))
	quit()
