extends SceneTree
## Exploit check: fixed-intent strategies versus a state-aware policy, against the AI bowler.
## godot --headless --script tests/strategies.gd -- N overs diff

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 40
	var overs := int(a[1]) if a.size() > 1 else 10
	var diff := int(a[2]) if a.size() > 2 else 2
	var strategies := ["always1", "always2", "always3", "always4", "always6", "random", "smart"]
	for st in strategies:
		var wins := 0
		var runs := 0
		var wk := 0
		var t0 := Time.get_ticks_msec()
		for k in n:
			var m := SimLib.make_match(9000 + k, 0, 1, diff, overs, 0)
			m.toss(true)
			if m.s.phase == "toss": m.elect("bat" if k % 2 == 0 else "bowl")
			var rng := RandomNumberGenerator.new()
			rng.seed = k
			var guard := 0
			while not m.is_over() and guard < 2000:
				guard += 1
				if m.s.phase == "break":
					m.continue_after_break()
					continue
				m.ai_prepare()
				var inn := m.cur()
				if inn.bowl == 0 and inn.bowler < 0:
					m.set_bowler(AI.quick_bowler(m, rng))
				if inn.bowl == 0 and inn.field_stale:
					m.set_field(AI.quick_field(m))
				if inn.bat == 0:
					var it := 1
					match st:
						"always1": it = 1
						"always2": it = 2
						"always3": it = 3
						"always4": it = 4
						"always6": it = 6
						"random": it = AI.INTENTS[rng.randi() % 5]
						"smart": it = AI.choose_intent(m, true)
					m.play_ball(it, AI.choose_delivery(m, false, true))
				else:
					var dv := AI.quick_delivery(m, rng) if inn.bowl == 0 else AI.choose_delivery(m, false, true)
					m.play_ball(AI.choose_intent(m), dv)
			if m.s.result.get("winner", -1) == 0: wins += 1
			elif m.s.result.get("type", "") == "tie": wins += 0
			runs += m.s.inn[0 if m.s.inn[0].bat == 0 else 1].runs
			wk += m.s.inn[0 if m.s.inn[0].bat == 0 else 1].wkts
		print("%-8s win%% %.0f  avg runs %.1f  avg wkts %.1f  (%d ms)" % [st, wins * 100.0 / n, float(runs) / n, float(wk) / n, Time.get_ticks_msec() - t0])
	quit()
