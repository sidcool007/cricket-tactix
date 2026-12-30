extends SceneTree
## Does the AI's probability model match the probabilities the resolver really produces?
##   godot --headless --script tests/ai_resolver.gd -- STATES [SAMPLES] [FORMAT]
## For STATES live mid-match positions (fixed seeds), every batting intent against the bowler's likely deliveries is evaluated three ways:
##   probs()    the AI's quick model (neutral execution, the three likeliest fielding sectors)
##   expected() the full model (all eight sectors, the batter's execution integrated out)
##   observed   SAMPLES calls of the real Resolver.resolve() with a fixed seed (wides left out, as expected() leaves them out)
## and reports the distance of each model from the observed frequencies, how often each model would pick a different best intent from the
## one the observed frequencies favour, and the value lost (regret) by following a model instead. Same seeds, same output.
var rows := 0

func _l1(a: Dictionary, b: Dictionary) -> float:
	var t := 0.0
	for k in ["dot", "1", "2", "3", "4", "6", "W"]:
		t += absf(float(a[k]) - float(b[k]))
	return t

func _observed(c: Dictionary, n: int, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out := {"dot": 0.0, "1": 0.0, "2": 0.0, "3": 0.0, "4": 0.0, "6": 0.0, "W": 0.0}
	var used := 0
	for i in n:
		var r := Resolver.resolve(c, rng)
		if r.extra == "wide":
			continue
		used += 1
		if not r.wicket.is_empty():
			out["W"] += 1.0
		elif int(r.bat_runs) == 0:
			out["dot"] += 1.0
		else:
			out[str(int(r.bat_runs))] += 1.0
	for k in out:
		out[k] /= float(maxi(used, 1))
	return out

func _argmax(v: Array) -> int:
	var bi := 0
	for i in v.size():
		if v[i] > v[bi]:
			bi = i
	return bi

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var states := int(a[0]) if a.size() > 0 else 40
	var samples := int(a[1]) if a.size() > 1 else 1500
	var fmt: String = a[2] if a.size() > 2 else "T20"
	var l1_p := 0.0
	var l1_e := 0.0
	var l1_n := 0.0
	var w_p := 0.0
	var w_e := 0.0
	var runs_p := 0.0
	var runs_e := 0.0
	var cells := 0
	var dis_p := 0
	var dis_e := 0
	var regret_p := 0.0
	var regret_e := 0.0
	var t_probs := 0
	var t_fast := 0
	var t_full := 0
	var nt := 0
	for k in states:
		var m := SimLib.make_match(7000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 2) % 8, 1, 20, -1, fmt)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat")
		var target_ball := 6 + (k * 7) % 80
		var g := 0
		while not m.is_over() and g < 400 and not (m.cur().balls >= target_ball and m.cur().bowler >= 0 and not m.cur().done):
			g += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		if m.is_over() or m.cur().bowler < 0:
			continue
		var prior: Array = AI.delivery_prior(m, false)
		var vp: Array = []
		var ve: Array = []
		var vo: Array = []
		for i in AI.INTENTS:
			var sp := 0.0
			var se := 0.0
			var so := 0.0
			for pd in prior:
				var c: Dictionary = AI._ctx_for(m, i, pd[0], "stumps", "none")
				var t0 := Time.get_ticks_usec()
				var pr: Dictionary = Resolver.probs(c)
				var t1 := Time.get_ticks_usec()
				var pf: Dictionary = Resolver.expected(c, true)
				var t2 := Time.get_ticks_usec()
				var pe: Dictionary = Resolver.expected(c)
				var t3 := Time.get_ticks_usec()
				t_probs += t1 - t0
				t_fast += t2 - t1
				t_full += t3 - t2
				nt += 1
				var po: Dictionary = _observed(c, samples, 90000 + k * 131 + i * 7)
				l1_n += _l1(po, _observed(c, samples, 190000 + k * 131 + i * 7))      # two independent samples: the distance sampling noise alone produces
				var wgt: float = pd[1]
				sp += wgt * AI.outcome_value(m, m.cur(), pr)
				se += wgt * AI.outcome_value(m, m.cur(), pf)
				so += wgt * AI.outcome_value(m, m.cur(), po)
				l1_p += _l1(pr, po)
				l1_e += _l1(pe, po)
				w_p += absf(float(pr["W"]) - float(po["W"]))
				w_e += absf(float(pe["W"]) - float(po["W"]))
				var rp := 0.0
				var re := 0.0
				var ro := 0.0
				for key in ["1", "2", "3", "4", "6"]:
					rp += float(pr[key]) * float(key)
					re += float(pe[key]) * float(key)
					ro += float(po[key]) * float(key)
				runs_p += absf(rp - ro)
				runs_e += absf(re - ro)
				cells += 1
			vp.append(sp)
			ve.append(se)
			vo.append(so)
		var bo := _argmax(vo)
		var bp := _argmax(vp)
		var be := _argmax(ve)
		if bp != bo:
			dis_p += 1
		if be != bo:
			dis_e += 1
		regret_p += float(vo[bo]) - float(vo[bp])
		regret_e += float(vo[bo]) - float(vo[be])
		rows += 1
	var nc := float(maxi(cells, 1))
	var nr := float(maxi(rows, 1))
	print("AIRES format=%s states=%d cells=%d samples_per_cell=%d" % [fmt, rows, cells, samples])
	print("AIRES distance to observed (L1 over dot/1/2/3/4/6/W): probs=%.4f  expected=%.4f" % [l1_p / nc, l1_e / nc])
	print("AIRES sampling noise floor (distance between two independent observed samples): %.4f" % (l1_n / nc))
	print("AIRES wicket probability error: probs=%.4f  expected=%.4f" % [w_p / nc, w_e / nc])
	print("AIRES expected-runs-off-the-bat error: probs=%.4f  expected=%.4f" % [runs_p / nc, runs_e / nc])
	print("AIRES best intent differs from the observed best: probs %d of %d (%.1f%%)  expected(fast) %d of %d (%.1f%%)" % [dis_p, rows, 100.0 * dis_p / nr, dis_e, rows, 100.0 * dis_e / nr])
	print("AIRES mean regret in state value of following the model: probs=%.5f  expected(fast)=%.5f" % [regret_p / nr, regret_e / nr])
	print("AIRES cost per call (microseconds): probs=%.0f  expected(fast)=%.0f  expected(full)=%.0f" % [float(t_probs) / maxf(nt, 1), float(t_fast) / maxf(nt, 1), float(t_full) / maxf(nt, 1)])
	quit(0)
