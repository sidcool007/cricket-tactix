extends SceneTree
## Exploit check for the bowling side: fixed delivery policies versus the AI batter (and a smart bowler baseline).
## godot --headless --script tests/bowl_strategies.gd -- N overs diff

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 30
	var overs := int(a[1]) if a.size() > 1 else 20
	var diff := int(a[2]) if a.size() > 2 else 1
	for st in ["random", "good", "yorker", "short", "slower", "quick_ai", "hint"]:
		var conceded := 0
		var wk := 0
		var wins := 0
		var inns := 0
		var t0 := Time.get_ticks_msec()
		for k in n:
			var m := SimLib.make_match(7000 + k, 0, 1, diff, overs, 0)
			m.toss(true)
			if m.s.phase == "toss": m.elect("bat" if k % 2 == 0 else "bowl")
			var rng := RandomNumberGenerator.new()
			rng.seed = k
			var guard := 0
			while not m.is_over() and guard < 3000:
				guard += 1
				if m.s.phase == "break":
					m.continue_after_break()
					continue
				m.ai_prepare()
				var inn := m.cur()
				if inn.bowl == 0:
					if inn.bowler < 0: m.set_bowler(AI.quick_bowler(m, rng))
					if inn.field_stale: m.set_field(AI.quick_field(m))
					var reps: Array = m.deliveries(inn.bowler).filter(func(d): return d.ok).map(func(d): return d.type)
					var ty: String = reps[0]
					var dv := {"type": ty, "line": "stumps", "tactic": "none"}
					match st:
						"random": dv.type = reps[rng.randi() % reps.size()]
						"good": dv.type = "good" if reps.has("good") else ("stock" if reps.has("stock") else reps[0])
						"yorker": dv.type = "yorker" if reps.has("yorker") else reps[0]
						"short": dv.type = "short" if reps.has("short") else reps[0]
						"slower": dv.type = "slower" if reps.has("slower") else reps[0]
						"quick_ai": dv = AI.quick_delivery(m, rng)
						"hint":
							var h := AI.hint_delivery(m)
							dv = {"type": h.type, "line": h.line, "tactic": h.tactic}
					m.play_ball(AI.choose_intent(m), dv)
				else:
					m.play_ball(AI.choose_intent(m, true), AI.choose_delivery(m, false, true))
			for x in m.s.inn:
				if x.bowl == 0 and not x.so:
					conceded += x.runs
					wk += x.wkts
					inns += 1
			if m.s.result.get("winner", -1) == 0: wins += 1
		print("%-9s concede %.1f  wkts %.1f  win%% %.0f  (%d ms)" % [st, float(conceded) / maxi(inns, 1), float(wk) / maxi(inns, 1), wins * 100.0 / n, Time.get_ticks_msec() - t0])
	quit()
