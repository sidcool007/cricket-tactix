extends SceneTree
## Distribution of innings totals and winning margins when a random-intent human plays the AI. godot --headless --script tests/margin_probe.gd -- N diff
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 60
	var diff := int(a[1]) if a.size() > 1 else 1
	var ai_tot: Array = []
	var me_tot: Array = []
	var big := 0
	for k in n:
		var m := SimLib.make_match(4000 + k, 0, 1, diff, 20, 0)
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
			if inn.bowl == 0 and inn.bowler < 0: m.set_bowler(AI.quick_bowler(m, rng))
			if inn.bowl == 0 and inn.field_stale: m.set_field(AI.quick_field(m))
			if inn.bat == 0:
				m.play_ball(AI.INTENTS[rng.randi() % 5], AI.choose_delivery(m, false, true))
			else:
				m.play_ball(AI.choose_intent(m), AI.quick_delivery(m, rng) if inn.bowl == 0 else AI.choose_delivery(m, false, true))
		for x in m.s.inn:
			if x.so: continue
			if x.bat == 0: me_tot.append(x.runs)
			else: ai_tot.append(x.runs)
		var r: Dictionary = m.s.result
		if r.get("by", "") == "runs" and int(r.margin) >= 100: big += 1
	ai_tot.sort(); me_tot.sort()
	print("AI totals min %d q1 %d med %d q3 %d max %d" % [ai_tot[0], ai_tot[ai_tot.size() / 4], ai_tot[ai_tot.size() / 2], ai_tot[ai_tot.size() * 3 / 4], ai_tot[-1]])
	print("ME totals min %d q1 %d med %d q3 %d max %d" % [me_tot[0], me_tot[me_tot.size() / 4], me_tot[me_tot.size() / 2], me_tot[me_tot.size() * 3 / 4], me_tot[-1]])
	var low := 0
	for t in ai_tot:
		if t < 80: low += 1
	print("AI innings under 80: %d of %d; wins by >=100 runs: %d of %d matches" % [low, ai_tot.size(), big, n])
	quit()
