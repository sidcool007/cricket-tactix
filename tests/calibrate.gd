extends SceneTree
## Batch calibration: godot --headless --script tests/calibrate.gd -- N [mode]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 200
	var mode: String = args[1] if args.size() > 1 else "quick"
	for a in args.slice(2):
		var kv: PackedStringArray = a.split("=")
		Resolver.CAL[kv[0]] = float(kv[1])
	var agg := {"inn1": 0.0, "inn2": 0.0, "w1": 0.0, "w2": 0.0, "balls": 0, "runs": 0, "dots": 0, "fours": 0, "sixes": 0, "wk": 0, "wides": 0, "nb": 0, "byes": 0, "chase_wins": 0, "allout": 0, "ties": 0, "ro": 0, "lbw": 0, "bowled": 0, "caught": 0, "stumped": 0, "ct_b": 0, "pp_r": 0, "pp_b": 0, "mid_r": 0, "mid_b": 0, "dth_r": 0, "dth_b": 0, "over_max": 0}
	var by_intent := {}
	for i in [1, 2, 3, 4, 6]:
		by_intent[i] = {"b": 0, "r": 0, "w": 0, "d": 0}
	var t0 := Time.get_ticks_msec()
	for k in n:
		var a := k % 8
		var b := (k * 3 + 1) % 8
		if a == b: b = (b + 1) % 8
		var m := SimLib.make_match(1000 + k, a, b, 1)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 2000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			var ev: Dictionary
			if mode == "quick":
				ev = m.step_quick()
			else:
				ev = m.step_ai()
			if ev.inn > 1: continue
			var inn := m.cur()
			var ii: int = ev.intent
			if ev.legal:
				agg.balls += 1
				var ov: int = ev.over
				var r2: int = ev.runs
				if ov < 6: agg.pp_r += r2; agg.pp_b += 1
				elif ov >= 16: agg.dth_r += r2; agg.dth_b += 1
				else: agg.mid_r += r2; agg.mid_b += 1
				by_intent[ii].b += 1
				by_intent[ii].r += ev.bat_runs
				if ev.runs == 0 and ev.wicket.is_empty(): agg.dots += 1; by_intent[ii].d += 1
			if ev.boundary == 4: agg.fours += 1
			if ev.boundary == 6: agg.sixes += 1
			if ev.extra == "wide": agg.wides += 1
			if ev.extra == "noball": agg.nb += 1
			if not ev.wicket.is_empty():
				agg.wk += 1
				by_intent[ii].w += 1
				match ev.wicket.kind:
					"run_out": agg.ro += 1
					"lbw": agg.lbw += 1
					"bowled": agg.bowled += 1
					"stumped": agg.stumped += 1
					_: agg.caught += 1
		agg.inn1 += m.s.inn[0].runs
		agg.w1 += m.s.inn[0].wkts
		agg.inn2 += m.s.inn[1].runs
		agg.w2 += m.s.inn[1].wkts
		if m.s.result.get("type", "") == "win" and m.s.result.winner == m.s.inn[1].bat and m.s.inn.size() == 2:
			agg.chase_wins += 1
		if m.s.inn.size() > 2: agg.ties += 1
		if m.s.inn[0].end_reason == "all_out": agg.allout += 1
	var dt := Time.get_ticks_msec() - t0
	print("matches=%d time=%dms (%.1f ms/match)" % [n, dt, float(dt) / n])
	print("avg inn1 %.1f/%.1f  inn2 %.1f/%.1f" % [agg.inn1 / n, agg.w1 / n, agg.inn2 / n, agg.w2 / n])
	var b2: float = agg.balls
	print("runs/over %.2f  dot%% %.1f  4s/inn %.1f  6s/inn %.1f  boundary%% %.1f" % [(agg.pp_r + agg.mid_r + agg.dth_r) * 6.0 / b2, agg.dots * 100.0 / b2, agg.fours / (n * 2.0), agg.sixes / (n * 2.0), (agg.fours + agg.sixes) * 100.0 / b2])
	print("wkts/inn %.2f  wides/inn %.1f  nb/inn %.2f  chase win %.1f%%  inn1 all-out %.1f%%  ties %d" % [agg.wk / (n * 2.0), agg.wides / (n * 2.0), agg.nb / (n * 2.0), agg.chase_wins * 100.0 / n, agg.allout * 100.0 / n, agg.ties])
	print("PP rpo %.2f  mid rpo %.2f  death rpo %.2f" % [agg.pp_r * 6.0 / maxf(agg.pp_b, 1), agg.mid_r * 6.0 / maxf(agg.mid_b, 1), agg.dth_r * 6.0 / maxf(agg.dth_b, 1)])
	print("dismissals: caught %d bowled %d lbw %d stumped %d runout %d" % [agg.caught, agg.bowled, agg.lbw, agg.stumped, agg.ro])
	for i in [1, 2, 3, 4, 6]:
		var x: Dictionary = by_intent[i]
		print("intent %d: n=%d rpb(bat) %.2f  W%% %.1f  dot%% %.1f" % [i, x.b, x.r / maxf(x.b, 1), x.w * 100.0 / maxf(x.b, 1), x.d * 100.0 / maxf(x.b, 1)])
	quit()
