extends SceneTree
## Exploit check for fielding: one fixed field preset for the whole innings vs the AI's adaptive choice, same bowling mix.
## godot --headless --script tests/field_strategies.gd -- N overs diff
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 30
	var overs := int(a[1]) if a.size() > 1 else 20
	var diff := int(a[2]) if a.size() > 2 else 2
	var list: Array = ["adaptive_ai", "choose_field", "attacking", "balanced", "defensive", "powerplay", "death", "spin_attack", "boundary"]
	if OS.get_environment("FIELDS") != "":
		list = OS.get_environment("FIELDS").split(",")
	for st in list:
		var conceded := 0
		var wk := 0
		var wins := 0
		var inns := 0
		for k in n:
			var m := SimLib.make_match(9000 + k, 0, 1, diff, overs, 0)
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
					if st == "adaptive_ai":
						if inn.field_stale: m.set_field(AI.quick_field(m))          # the quick rule Field.suggest_for (what background fixtures use)
					elif st == "choose_field":
						if inn.field_stale: m.set_field(AI.choose_field(m))         # the full AI's choice (value model, difficulty-dependent)
					else:
						m.set_field(st)
					m.play_ball(AI.choose_intent(m), AI.quick_delivery(m, rng))
				else:
					m.play_ball(AI.choose_intent(m, true), AI.choose_delivery(m, false, true))
			for x in m.s.inn:
				if x.bowl == 0 and not x.so:
					conceded += x.runs
					wk += x.wkts
					inns += 1
			if m.s.result.get("winner", -1) == 0: wins += 1
		print("FIELD %-11s concede %.1f  wkts %.1f  win%% %.0f" % [st, float(conceded) / maxi(inns, 1), float(wk) / maxi(inns, 1), wins * 100.0 / n])
	quit()
