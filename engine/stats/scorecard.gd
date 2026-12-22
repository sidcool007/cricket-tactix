extends RefCounted
## Scorecard derived purely from the event log. Because the engine's running
## totals are computed independently, verify() is a strong consistency check.


static func build(events: Array, innings: int) -> Dictionary:
	var bat := {}      # id -> {runs, balls, fours, sixes, out}
	var order: Array = []
	var bowl := {}     # id -> {balls, runs, wkts, wides, no_balls}
	var ex := {"wides": 0, "no_balls": 0, "byes": 0, "leg_byes": 0}
	var fow: Array = []
	var total := 0
	var wk := 0
	var legal := 0
	for e in events:
		if e.innings != innings:
			continue
		for id in [e.striker, e.non_striker]:
			if not bat.has(id):
				bat[id] = {"runs": 0, "balls": 0, "fours": 0, "sixes": 0, "out": ""}
				order.append(id)
		if not bowl.has(e.bowler):
			bowl[e.bowler] = {"balls": 0, "runs": 0, "wkts": 0, "wides": 0, "no_balls": 0}
		var b: Dictionary = bat[e.striker]
		var w: Dictionary = bowl[e.bowler]
		total += e.total_runs
		b.runs += e.bat_runs
		if e.extra != "wide":
			b.balls += 1
		if e.boundary == "4":
			b.fours += 1
		elif e.boundary == "6":
			b.sixes += 1
		w.runs += e.bat_runs + (e.extra_runs if e.extra in ["wide", "no_ball"] else 0)
		if e.legal:
			w.balls += 1
			legal += 1
		match e.extra:
			"wide":
				ex.wides += e.extra_runs
				w.wides += 1
			"no_ball":
				ex.no_balls += e.extra_runs
				w.no_balls += 1
			"bye":
				ex.byes += e.extra_runs
			"leg_bye":
				ex.leg_byes += e.extra_runs
		if e.wicket != null:
			wk += 1
			bat[e.wicket.batter].out = e.wicket.kind
			if e.wicket.kind != "run_out":
				w.wkts += 1
			fow.append({"wkt": wk, "runs": total, "batter": e.wicket.batter, "balls": legal})
	var extras_total: int = ex.wides + ex.no_balls + ex.byes + ex.leg_byes
	return {"batters": bat, "order": order, "bowlers": bowl, "extras": ex, "extras_total": extras_total,
		"total": total, "wkts": wk, "legal_balls": legal, "fow": fow}


## Returns a list of human-readable problems; empty means consistent.
static func verify(engine) -> Array:
	var problems: Array = []
	var scores: Array = engine.innings_scores
	for i in scores.size():
		var sc: Dictionary = build(engine.events, i)
		var exp: Dictionary = scores[i]
		if sc.total != exp.runs:
			problems.append("inn %d: scorecard total %d != state %d" % [i, sc.total, exp.runs])
		var bat_sum := 0
		for id in sc.batters:
			bat_sum += sc.batters[id].runs
		if bat_sum + sc.extras_total != sc.total:
			problems.append("inn %d: batter runs + extras != total" % i)
		var bowl_runs := 0
		var bowl_balls := 0
		var bowl_wkts := 0
		for id in sc.bowlers:
			bowl_runs += sc.bowlers[id].runs
			bowl_balls += sc.bowlers[id].balls
			bowl_wkts += sc.bowlers[id].wkts
		if bowl_runs != sc.total - sc.extras.byes - sc.extras.leg_byes:
			problems.append("inn %d: bowler runs inconsistent" % i)
		if bowl_balls != exp.balls or sc.legal_balls != exp.balls:
			problems.append("inn %d: legal balls inconsistent" % i)
		var run_outs := 0
		for f in sc.fow:
			if sc.batters[f.batter].out == "run_out":
				run_outs += 1
		if bowl_wkts + run_outs != sc.wkts or sc.wkts != exp.wkts:
			problems.append("inn %d: wickets inconsistent" % i)
		if exp.balls > int(engine.rules.overs) * int(engine.rules.balls_per_over):
			problems.append("inn %d: more than max legal balls" % i)
		if exp.wkts > int(engine.rules.max_wickets):
			problems.append("inn %d: too many wickets" % i)
		for id in sc.bowlers:
			if sc.bowlers[id].balls > int(engine.rules.max_overs_per_bowler) * int(engine.rules.balls_per_over):
				problems.append("inn %d: bowler %s exceeded max overs" % [i, id])
	if engine.is_complete() and engine.result.is_empty():
		problems.append("complete match without result")
	return problems
