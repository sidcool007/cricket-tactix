extends SceneTree
## Do the field presets differ, and does the AI pick the better one?   godot --headless --script tests/field_presets.gd -- STATES [FORMAT]
## For STATES live positions, every preset is scored with the full probability model (Resolver.expected) for every batting intent against the bowler's
## likely deliveries: expected runs off the bat per ball and wicket chance. Reported: how far apart the presets are, which preset is best on average,
## how often each preset is the best one for a position, and how the AI's own field choice (best-only and at each difficulty) compares with the best.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var states := int(a[0]) if a.size() > 0 else 24
	var fmt: String = a[1] if a.size() > 1 else "T20"
	var ids: Array = Field.IDS
	var sum_runs := {}
	var sum_wk := {}
	var best_count := {}
	for id in ids:
		sum_runs[id] = 0.0
		sum_wk[id] = 0.0
		best_count[id] = 0
	var spread_runs := 0.0
	var spread_val := 0.0
	var n := 0
	var ai_best := 0
	var rule_best := 0
	var regret_rule := 0.0
	var ai_lvl := [0, 0, 0, 0]
	var regret_ai := 0.0
	for k in states:
		var m := SimLib.make_match(13000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 2) % 8, 1, 20, -1, fmt)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat")
		var target := 6 + (k * 7) % 80
		var g := 0
		while not m.is_over() and g < 400 and not (m.cur().balls >= target and m.cur().bowler >= 0 and not m.cur().done):
			g += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		if m.is_over() or m.cur().bowler < 0:
			continue
		var inn := m.cur()
		var prior: Array = AI.delivery_prior(m, false)
		var pd: Array = AI._intent_dist(m, false)                          # what the bowler expects the batter to do
		var val := {}
		var runs_of := {}
		for id in ids:
			var v := 0.0
			var rr := 0.0
			var wk := 0.0
			for dpair in prior:
				for ki in AI.INTENTS.size():
					var ex: Dictionary = Resolver.expected(AI._ctx_for(m, AI.INTENTS[ki], dpair[0], "stumps", "none", id), true)
					var w: float = float(dpair[1]) * float(pd[ki])
					v += w * AI.outcome_value(m, inn, ex)
					for key in ["1", "2", "3", "4", "6"]:
						rr += w * float(ex[key]) * float(key)
					wk += w * float(ex["W"])
			val[id] = v
			runs_of[id] = rr
			sum_runs[id] += rr
			sum_wk[id] += wk
		var best_id: String = ids[0]
		var worst_val: float = val[ids[0]]
		var rmin: float = runs_of[ids[0]]
		var rmax: float = runs_of[ids[0]]
		for id in ids:
			if val[id] < val[best_id]:
				best_id = id                                               # the batter's value is lowest for the bowler's best field
			worst_val = maxf(worst_val, val[id])
			rmin = minf(rmin, runs_of[id])
			rmax = maxf(rmax, runs_of[id])
		best_count[best_id] += 1
		var rule_pick: String = Field.suggest_for(m.bowler_p(inn.bowler), inn.balls / Rules.bpo(inn.rules), inn.rules)      # the quick rule: coach advice base and fallback recommendation
		if rule_pick == best_id:
			rule_best += 1
		regret_rule += float(val[rule_pick]) - float(val[best_id])
		spread_runs += rmax - rmin
		spread_val += worst_val - float(val[best_id])
		n += 1
		m.s["diff"] = 3
		var pick: String = AI.choose_field(m, true)
		if pick == best_id:
			ai_best += 1
		regret_ai += float(val[pick]) - float(val[best_id])
		for d in 4:
			m.s["diff"] = d
			var base: int = int(m.s.ball_counter)
			var hit := 0
			for j in 10:
				m.s["ball_counter"] = base + j * 13
				if AI.choose_field(m) == best_id:
					hit += 1
			m.s["ball_counter"] = base
			ai_lvl[d] += hit
	var nn := float(maxi(n, 1))
	print("FIELDS format=%s positions=%d" % [fmt, n])
	for id in ids:
		print("FIELDS %-12s expected runs off the bat a ball %.4f, wicket chance %.4f, best field in %d of %d positions" % [id, sum_runs[id] / nn, sum_wk[id] / nn, best_count[id], n])
	print("FIELDS mean spread between the best and worst preset in a position: %.4f runs a ball, %.4f in state value" % [spread_runs / nn, spread_val / nn])
	print("FIELDS the AI's best-only choice is the best preset in %d of %d positions (mean state value lost against the best preset %.4f)" % [ai_best, n, regret_ai / nn])
	print("FIELDS the quick rule Field.suggest_for (coach advice base, fallback recommendation) is the best preset in %d of %d positions (mean state value lost %.4f)" % [rule_best, n, regret_rule / nn])
	print("FIELDS the AI's seeded choice equals the best preset: Rookie %.0f%%, Pro %.0f%%, Veteran %.0f%%, Legend %.0f%%" % [10.0 * ai_lvl[0] / nn, 10.0 * ai_lvl[1] / nn, 10.0 * ai_lvl[2] / nn, 10.0 * ai_lvl[3] / nn])
	quit(0)
