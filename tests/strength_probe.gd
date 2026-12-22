extends SceneTree
## Does team strength still matter? Win rate of the strongest team (index 0) against the weakest (index 7), heuristics vs heuristics.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 200
	var ti := int(a[1]) if a.size() > 1 else 0
	var bi := int(a[2]) if a.size() > 2 else 7
	var wins := 0
	var dec := 0
	for k in n:
		var hi := k % 2 == 0
		var m := SimLib.make_match(8000 + k, ti if hi else bi, bi if hi else ti, 1, 20, 0)
		m.toss(true)
		if m.s.phase == "toss": m.elect("bat" if k % 4 < 2 else "bowl")
		var g := 0
		while not m.is_over() and g < 3000:
			g += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		var w: int = m.s.result.get("winner", -1)
		if w >= 0:
			dec += 1
			if (w == 0) == hi: wins += 1
	print("team %d beats team %d: %d%% of %d decided" % [ti, bi, wins * 100 / maxi(dec, 1), dec])
	quit()
