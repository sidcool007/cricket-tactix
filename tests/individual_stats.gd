extends SceneTree
## Individual-level realism: godot --headless --script tests/individual_stats.gd -- N
## Team totals can look right while individual outcomes are silly, so this reports innings-level extremes.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 200
	for extra in args.slice(1):                          # optional calibration overrides for a sensitivity sweep: settle=3 conf_cap=4
		var kv: PackedStringArray = String(extra).split("=")
		if kv.size() == 2 and Resolver.CAL.has(kv[0]):
			Resolver.CAL[kv[0]] = float(kv[1])
	var duck_by: Array = []
	var dism_by: Array = []
	for _i in 11:
		duck_by.append(0)
		dism_by.append(0)
	var team_runs := 0
	var team_balls := 0
	var team_wkts := 0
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
			team_runs += int(inn.runs)
			team_balls += int(inn.balls)
			team_wkts += int(inn.wkts)
			var tot := 0
			var best := 0
			var slot := -1
			for bc in inn.bc:
				slot += 1
				if bc.state == "yet" or (bc.balls <= 0 and bc.state != "out"):
					continue
				bat_innings += 1
				tot += bc.runs
				best = maxi(best, bc.runs)
				max_score = maxi(max_score, bc.runs)
				if bc.state == "out":
					dismissed += 1
					dism_by[slot] += 1
					if bc.runs == 0:
						ducks += 1
						duck_by[slot] += 1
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
	var by_slot := ""
	for i in 11:
		by_slot += " %d:%.0f%%" % [i + 1, 100.0 * duck_by[i] / maxf(dism_by[i], 1)]
	print("ducks by batting position (share of that slot's dismissals):" + by_slot)
	print("TEAM runs/over %.2f  wickets/100 balls %.2f  innings average %.0f   (calibrated team bands: see docs/CALIBRATION.md)" % [6.0 * team_runs / maxf(team_balls, 1), 100.0 * team_wkts / maxf(team_balls, 1), float(team_runs) / maxf(innings, 1)])
	print("INNINGS %d  batters %d  bowler spells %d" % [innings, bat_innings, bowl_spells])
	print("ducks: %.1f%% of dismissals" % (100.0 * ducks / maxf(dismissed, 1)))
	print("50s per 100 innings %.1f   100s per 100 innings %.1f   top score %d" % [100.0 * fifties / innings, 100.0 * hundreds / innings, max_score])
	print("3+ wicket spells %.1f%%   5+ wicket spells %.2f%%   best spell %d" % [100.0 * wk3 / bowl_spells, 100.0 * wk5 / bowl_spells, max_wk])
	print("economy p10 %.1f  median %.1f  p90 %.1f  worst %.1f  best %.1f" % [econs[int(econs.size() * 0.1)], econs[econs.size() / 2], econs[int(econs.size() * 0.9)], econs[-1], econs[0]])
	print("top scorer share of innings total: median %.0f%%  p90 %.0f%%" % [100.0 * top_share[top_share.size() / 2], 100.0 * top_share[int(top_share.size() * 0.9)]])
	# Guardrails (broad, for a 240-innings sample; rough public T20 context, not a dataset): they catch a drift back to runaway hundreds or silly extremes.
	var fails: Array = []
	var h100: float = 100.0 * hundreds / maxf(innings, 1)
	if h100 > 7.0:
		fails.append("hundreds per 100 innings %.1f above 7" % h100)
	if 100.0 * ducks / maxf(dismissed, 1) > 20.0:
		fails.append("ducks above 20%% of dismissals")
	var med_econ: float = econs[econs.size() / 2]
	if med_econ < 7.0 or med_econ > 9.5:
		fails.append("median economy %.1f outside 7.0 to 9.5" % med_econ)
	if max_score > 200:
		fails.append("a score of %d" % max_score)
	if 100.0 * wk5 / maxf(bowl_spells, 1) > 1.5:
		fails.append("five-wicket spells above 1.5%")
	var rpo: float = 6.0 * team_runs / maxf(team_balls, 1)
	if rpo < 7.0 or rpo > 9.2:
		fails.append("runs per over %.2f outside 7.0 to 9.2" % rpo)
	print("INDIVIDUAL SUMMARY %d guardrail failures %s" % [fails.size(), str(fails)])
	quit(1 if fails.size() > 0 else 0)
