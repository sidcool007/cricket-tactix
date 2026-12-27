extends SceneTree
## "Virtual playtester": measures the things a person would feel, from simulated matches and the game's own animation timings.
## Not a realism claim and not a fun score: these are guardrails that catch regressions (a match that is always over by the
## 10th over, a format that takes an hour, long boring stretches).  godot --headless --script tests/experience.gd -- [matches]
var lines: Array = []
var fails: Array = []

func band(name: String, v: float, lo: float, hi: float, unit: String = "") -> void:
	var ok := v >= lo and v <= hi
	lines.append("EXPERIENCE %s %s = %.2f%s (guardrail %.2f to %.2f)" % ["PASS" if ok else "FAIL", name, v, unit, lo, hi])
	if not ok:
		fails.append(name)

func _initialize() -> void:
	var n := 200
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		n = int(a[0])
	for extra in a.slice(1):                       # optional CAL overrides for tuning experiments: skill=0.4 offset=41
		var kv: PackedStringArray = extra.split("=")
		Resolver.CAL[kv[0]] = float(kv[1])
	var close := 0
	var chases := 0
	var alive_late := 0
	var maidens := 0
	var overs_total := 0
	var longest_dot_sum := 0.0
	var innings_n := 0
	var events := 0
	var decisions := 0
	var sample_events: Array = []
	for k in n:
		var m := SimLib.make_match(11000 + k, k % 8, (k * 3 + 1) % 8, 1, 20)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		var need_at_12 := -1
		while not m.is_over() and guard < 3000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			var inn := m.cur()
			if inn.target > 0 and not inn.so and inn.balls == inn.rules.overs * 6 - 12 and need_at_12 < 0:
				need_at_12 = inn.target - inn.runs
				if inn.wkts < inn.rules.max_wickets and need_at_12 <= 3 * 12 * 2:
					pass
			var ev := m.step_quick()
			if ev.is_empty():
				continue
			decisions += 1
			if not ev.wicket.is_empty() or ev.boundary > 0:
				events += 1
			if sample_events.size() < 1500 and k % 4 == 0:
				sample_events.append(ev)
		var res: Dictionary = m.s.result
		var real: Array = []
		for inn in m.s.inn:
			if not inn.synthetic and not inn.so:
				real.append(inn)
		for inn in real:
			innings_n += 1
			var run := 0
			var longest := 0
			for e in inn.log:
				if int(e.runs) == 0 and not bool(e.w) and bool(e.lg):
					run += 1
					longest = maxi(longest, run)
				else:
					run = 0
			longest_dot_sum += longest
			for ov in inn.overs:
				if ov.size() >= 6:
					overs_total += 1
					var r := 0
					for b in ov:
						r += int(b.runs)
					if r == 0:
						maidens += 1
		if real.size() == 2 and res.get("type", "") == "win":
			chases += 1
			var close_game: bool = (res.by == "runs" and res.margin <= 10) or (res.by == "wickets" and (res.margin <= 2 or res.get("balls_left", 99) <= 6)) 
			if close_game:
				close += 1
			if need_at_12 >= 0 and need_at_12 <= 60 and need_at_12 > 0:
				alive_late += 1
		elif res.get("type", "") == "tie":
			close += 1
			chases += 1
			alive_late += 1
	band("close finishes (runs<=10, wickets<=2 or last over)", 100.0 * close / maxf(chases, 1), 25.0, 65.0, "%")
	band("chases still live with 12 balls left (need 1-60)", 100.0 * alive_late / maxf(chases, 1), 30.0, 85.0, "%")
	band("maiden overs", 100.0 * maidens / maxf(overs_total, 1), 0.0, 12.0, "%")
	band("longest dot-ball run per innings", longest_dot_sum / maxf(innings_n, 1), 2.0, 10.0, " balls")
	band("boundaries or wickets per 6 balls", 6.0 * events / maxf(decisions, 1), 0.9, 3.0)
	for l in lines:
		print(l)
	print("EXPERIENCE SUMMARY %d guardrails failed" % fails.size())
	quit(1 if fails.size() > 0 else 0)
