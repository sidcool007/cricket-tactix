extends SceneTree
## Individual-level realism: godot --headless --script tests/individual_stats.gd -- N
## Team totals can look right while individual outcomes are silly, so this reports innings-level extremes.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 200
	var innings := 0
	var bat_innings := 0       # one entry per batter who faced a ball
	var ducks := 0
	var dismissed := 0
	var fifties := 0
	var hundreds := 0
	var max_score := 0
	var bowl_spells := 0
	var wk3 := 0
	var wk5 := 0
	var max_wk := 0
	var econs: Array = []
	var top_share: Array = []
	for k in n:
		var a := k % 8
		var b := (k * 3 + 1) % 8
		if a == b: b = (b + 1) % 8
		var m := SimLib.make_match(5000 + k, a, b, 1)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 2000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		for inn in m.s.inn:
			if inn.so:
				continue
			innings += 1
			var tot := 0
			var best := 0
			for bc in inn.bc:
				if bc.state == "yet" or (bc.balls <= 0 and bc.state != "out"):
					continue
				bat_innings += 1
				tot += bc.runs
				best = maxi(best, bc.runs)
				max_score = maxi(max_score, bc.runs)
				if bc.state == "out":
					dismissed += 1
					if bc.runs == 0: ducks += 1
				if bc.runs >= 100: hundreds += 1
				elif bc.runs >= 50: fifties += 1
			if tot > 0:
				top_share.append(float(best) / float(tot))
			for wc in inn.wc:
				if wc.balls < 6:
					continue
				bowl_spells += 1
				max_wk = maxi(max_wk, wc.wkts)
				if wc.wkts >= 5: wk5 += 1
				elif wc.wkts >= 3: wk3 += 1
				econs.append(float(wc.runs) * 6.0 / float(wc.balls))
	econs.sort()
	top_share.sort()
	print("INNINGS %d  batters %d  bowler spells %d" % [innings, bat_innings, bowl_spells])
	print("ducks: %.1f%% of dismissals" % (100.0 * ducks / maxf(dismissed, 1)))
	print("50s per 100 innings %.1f   100s per 100 innings %.1f   top score %d" % [100.0 * fifties / innings, 100.0 * hundreds / innings, max_score])
	print("3+ wicket spells %.1f%%   5+ wicket spells %.2f%%   best spell %d" % [100.0 * wk3 / bowl_spells, 100.0 * wk5 / bowl_spells, max_wk])
	print("economy p10 %.1f  median %.1f  p90 %.1f  worst %.1f  best %.1f" % [econs[int(econs.size() * 0.1)], econs[econs.size() / 2], econs[int(econs.size() * 0.9)], econs[-1], econs[0]])
	print("top scorer share of innings total: median %.0f%%  p90 %.0f%%" % [100.0 * top_share[top_share.size() / 2], 100.0 * top_share[int(top_share.size() * 0.9)]])
	quit()
