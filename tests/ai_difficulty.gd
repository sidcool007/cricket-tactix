extends SceneTree
## Difficulty must change how well the AI decides and how consistently it executes, never the odds themselves.
##   godot --headless --script tests/ai_difficulty.gd -- STATES [DRAWS] [FORMAT]
## Part 1, decision quality on identical states: for STATES live positions, each of the four levels chooses a batting intent DRAWS times (the choice
##   is seeded from the ball counter, so each draw is a different seed); the value lost against the best intent under the full probability model is
##   the regret. Bowling delivery and field choices are scored by how often they equal the best-only choice.
## Part 2, no hidden channel: the context handed to the resolver for the same ball must be identical across levels except for the one documented
##   execution multiplier (AI bowlers only); nothing else may differ. Then the size of that channel is measured.
var bad: Array = []
var checks := 0

func chk(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		bad.append(what)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var states := int(a[0]) if a.size() > 0 else 24
	var draws := int(a[1]) if a.size() > 1 else 60
	var fmt: String = a[2] if a.size() > 2 else "T20"
	var regret := [0.0, 0.0, 0.0, 0.0]
	var top1 := [0, 0, 0, 0]
	var n_int := 0
	var dl_same := [0, 0, 0, 0]
	var fld_same := [0, 0, 0, 0]
	var n_dec := 0
	var runs_pb := [0.0, 0.0, 0.0, 0.0]
	var wkt_pb := [0.0, 0.0, 0.0, 0.0]
	var n_ctx := 0
	for k in states:
		var m := SimLib.make_match(11000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 2) % 8, 1, 20, -1, fmt)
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
		var base_counter: int = int(m.s.ball_counter)
		var prior: Array = AI.delivery_prior(m, false)
		var vals: Array = AI.intent_values(m, prior)
		var best: float = vals.max()
		var best_d: Dictionary = {}
		var best_f := ""
		m.s["diff"] = 3
		best_d = AI.choose_delivery(m, true)
		best_f = AI.choose_field(m, true)
		n_int += 1
		n_dec += 1
		# part 1
		for d in 4:
			m.s["diff"] = d
			for j in draws:
				m.s["ball_counter"] = base_counter + j * 7
				var it: int = AI.choose_intent(m)
				var idx: int = AI.INTENTS.find(it)
				regret[d] += best - float(vals[idx])
				if is_equal_approx(float(vals[idx]), best):
					top1[d] += 1
			for j in 12:
				m.s["ball_counter"] = base_counter + j * 11
				var dd: Dictionary = AI.choose_delivery(m)
				if dd.type == best_d.type and dd.line == best_d.line:
					dl_same[d] += 1
				if AI.choose_field(m) == best_f:
					fld_same[d] += 1
		m.s["ball_counter"] = base_counter
		# part 2: the resolver's context for one and the same ball, by level, with the AI bowling (user batting) and with the AI batting (user bowling)
		for user_side in [int(inn.bat), int(inn.bowl)]:
			m.s["user"] = user_side
			var ctxs: Array = []
			for d in 4:
				m.s["diff"] = d
				ctxs.append(m.ball_ctx(4, {"type": "good", "line": "stumps", "tactic": "none"}))
			for d in range(1, 4):
				var diff_keys: Array = []
				for key in ctxs[0]:
					if var_to_bytes(ctxs[0][key]) != var_to_bytes(ctxs[d][key]):
						diff_keys.append(key)
				chk(diff_keys.is_empty() or (diff_keys == ["exec_mult"] and user_side == int(inn.bat)), "%s state %d level %d: the resolver context differs in %s (user %s)" % [fmt, k, d, str(diff_keys), "batting" if user_side == int(inn.bat) else "bowling"])
			if user_side == int(inn.bat):
				for d in 4:
					var ex: Dictionary = Resolver.expected(ctxs[d], true)
					var rr := 0.0
					for key in ["1", "2", "3", "4", "6"]:
						rr += float(ex[key]) * float(key)
					runs_pb[d] += rr
					wkt_pb[d] += float(ex["W"])
				n_ctx += 1
	var nn := float(maxi(n_int, 1))      # positions measured
	print("AIDIFF format=%s positions=%d, %d intent draws and 12 delivery and field draws per level and position" % [fmt, n_int, draws])
	for d in 4:
		print("AIDIFF %-8s batting-intent regret %.5f, best intent chosen %.1f%%; best delivery chosen %.1f%%, best field chosen %.1f%% (%d decisions)" % [Difficulty.get_level(d).name, regret[d] / (nn * draws), 100.0 * top1[d] / (nn * draws), 100.0 * dl_same[d] / maxf(n_dec * 12.0, 1.0), 100.0 * fld_same[d] / maxf(n_dec * 12.0, 1.0), n_dec * 12])
	var nc := float(maxi(n_ctx, 1))
	for d in 4:
		print("AIDIFF %-8s the human batter faces: %.4f expected runs a ball, %.4f wicket chance (from the AI bowler's execution multiplier %.2f alone)" % [Difficulty.get_level(d).name, runs_pb[d] / nc, wkt_pb[d] / nc, float(Difficulty.get_level(d).exec)])
	print("AIDIFF context checks=%d" % checks)
	if bad.is_empty():
		print("AIDIFF RESULT: no hidden channel")
	for b in bad:
		print("AIDIFF VIOLATION " + b)
	quit(0 if bad.is_empty() else 1)
