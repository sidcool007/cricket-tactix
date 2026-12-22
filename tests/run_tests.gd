extends SceneTree
## Engine correctness tests. Run: godot --headless --script tests/run_tests.gd
var fails := 0
var checks := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", msg)

func _init() -> void:
	test_invariants()
	test_determinism_and_save()
	test_repertoire_and_rules()
	test_free_hit_and_extras()
	test_powerplay_field()
	test_super_over_and_result()
	test_daily_and_read_rule()
	print("\n%d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)

func test_daily_and_read_rule() -> void:
	print("Daily streak and predictability rule")
	ok(Streak.live(10, 4, 10) == 4, "streak alive on same day")
	ok(Streak.live(10, 4, 11) == 4, "streak alive next day")
	ok(Streak.live(10, 4, 12) == 0, "streak lapses after a missed day")
	ok(Streak.after_win(-1, 0, 100) == 1, "first win starts a streak")
	ok(Streak.after_win(99, 3, 100) == 4, "consecutive day extends")
	ok(Streak.after_win(100, 3, 100) == 3, "second win the same day does not extend")
	ok(Streak.after_win(90, 7, 100) == 1, "gap resets to one")
	# repeating an attacking intent raises the bowling side's skill bonus; ones and variety do not
	var m := SimLib.make_match(5, 0, 1, 1, 20)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m.set_bowler(AI.quick_bowler(m, rng))
	if m.cur().field_stale:
		m.set_field(AI.quick_field(m))
	var dv: Dictionary = AI.quick_delivery(m, rng)
	ok(float(m.ball_ctx(4, dv).read_pen) == 0.0, "no read bonus on a fresh innings")
	for i in 3:
		m.play_ball(4, AI.quick_delivery(m, rng))
	ok(float(m.ball_ctx(4, dv).read_pen) > 0.0, "repeating intent 4 gives the bowlers a read")
	ok(float(m.ball_ctx(1, dv).read_pen) == 0.0, "intent 1 is never read")
	ok(float(m.ball_ctx(6, dv).read_pen) == 0.0, "switching intent clears the read")

func run_match(seed_v: int, a: int, b: int, diff: int = 1, overs: int = 20, collect: Array = []) -> CricketMatch:
	var m := SimLib.make_match(seed_v, a, b, diff, overs)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat" if seed_v % 2 == 0 else "bowl")
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		collect.append(m.step_quick())
	return m

func test_invariants() -> void:
	print("Scorecard invariants")
	for k in 60:
		var evs: Array = []
		var m := run_match(100 + k, k % 8, (k * 5 + 3) % 8 if (k * 5 + 3) % 8 != k % 8 else (k + 1) % 8, k % 4, [20, 10, 5][k % 3], evs)
		ok(m.is_over(), "match %d finished" % k)
		for n in m.s.inn:
			var bat_runs := 0
			var wk := 0
			for i in 11:
				bat_runs += n.bc[i].runs
			var ex: Dictionary = n.extras
			ok(bat_runs + ex.w + ex.nb + ex.b + ex.lb + ex.pre == n.runs, "m%d inn%d batter runs + extras == total (%d+%d vs %d)" % [k, n.idx, bat_runs, ex.w + ex.nb + ex.b + ex.lb, n.runs])
			var bowl_runs := 0
			var bowl_balls := 0
			var bw := 0
			for i in 11:
				bowl_runs += n.wc[i].runs
				bowl_balls += n.wc[i].balls
				bw += n.wc[i].wkts
				ok(n.wc[i].balls <= n.rules.max_bowler_overs * 6 + 6, "bowler quota respected")
			ok(bowl_runs == n.runs - ex.b - ex.lb - ex.pre, "bowler runs match innings (m%d inn%d: %d vs %d)" % [k, n.idx, bowl_runs, n.runs - ex.b - ex.lb])
			ok(bowl_balls == n.balls, "bowler balls == legal balls")
			var out_count := 0
			var runouts := 0
			for i in 11:
				if n.bc[i].state == "out":
					out_count += 1
					if String(n.bc[i].how).begins_with("run out"):
						runouts += 1
			ok(out_count == n.wkts, "dismissed batters == wickets")
			ok(bw == n.wkts - runouts, "bowler wickets exclude run-outs")
			ok(n.wkts <= n.rules.max_wickets, "wickets <= max")
			ok(n.balls <= n.rules.overs * 6, "balls <= max")
			ok(n.fow.size() == n.wkts, "FOW size")
			if n.target > 0 and n.end_reason == "overs":
				ok(n.runs < n.target, "chase not complete if overs end by overs")
		var r: Dictionary = m.s.result
		ok(r.has("type"), "result present")
		if r.type == "win" and m.s.inn.size() == 2:
			var f: Dictionary = m.s.inn[0]
			var s2: Dictionary = m.s.inn[1]
			if r.by == "runs":
				ok(f.runs - s2.runs == r.margin and s2.runs < s2.target, "win by runs margin")
			else:
				ok(s2.runs >= s2.target, "chase target reached")
		for ev in evs:
			ok(ev.runs >= 0, "non-negative runs")

func test_determinism_and_save() -> void:
	print("Determinism and save/restore")
	var a := run_match(777, 1, 2)
	var b := run_match(777, 1, 2)
	ok(var_to_bytes(a.s) == var_to_bytes(b.s), "same seed => identical match state")
	# interrupt mid-innings, round-trip through bytes, resume
	var m := SimLib.make_match(4242, 0, 3, 2)
	m.toss(false)
	if m.s.phase == "toss": m.elect("bat")
	var n := 0
	while n < 77:
		m.step_quick()
		n += 1
	var snap := var_to_bytes(m.s)
	var m2 := CricketMatch.from_save(bytes_to_var(snap))
	while not m.is_over():
		if m.s.phase == "break":
			m.continue_after_break()
			m2.continue_after_break()
			continue
		m.step_quick()
		m2.step_quick()
	ok(var_to_bytes(m.s) == var_to_bytes(m2.s), "resumed match is identical to uninterrupted match")
	ok(SaveStore.roundtrip_ok(m.s), "SaveStore checksum roundtrip")

func test_repertoire_and_rules() -> void:
	print("Repertoire and bowling rules")
	var w := Content.world()
	for t in w:
		for p in t.squad:
			var rep := Pl.repertoire(p)
			if not Pl.can_bowl(p):
				ok(rep.is_empty(), "non-bowler has no deliveries")
				continue
			ok(rep.size() >= 3 or Pl.is_spin(p), "%s has options" % p.name)
			for d in rep:
				if Pl.is_spin(p):
					ok(d in ["stock", "topspinner", "googly", "flipper", "slider", "arm_ball"], "spinner delivery valid")
					ok(d != "googly" or p.kind == "legspin", "only leg-spinners bowl googlies")
					ok(d != "flipper" or p.kind == "legspin", "flipper only for leg-spin")
				else:
					ok(d in ["yorker", "good", "full", "short", "bouncer", "slower"], "pace delivery valid")
	var m := SimLib.make_match(9, 0, 1, 1)
	m.toss(true)
	if m.s.phase == "toss": m.elect("bat")
	m.ai_prepare()
	var inn := m.cur()
	ok(inn.bowler >= 0, "AI chose a bowler")
	# bouncer limit
	var bi: int = inn.bowler
	var bouncer_ok := false
	for d in m.deliveries(bi):
		if d.type == "bouncer": bouncer_ok = true
	if bouncer_ok:
		inn.over_bouncers = 2
		var still := false
		for d in m.deliveries(bi):
			if d.type == "bouncer" and d.ok: still = true
		ok(not still, "bouncer disabled after limit")
	# over completion: after 6 legal balls bowler resets and strike rotates correctly
	inn.over_bouncers = 0
	var st0: int = inn.striker
	var legal := 0
	var swaps := 0
	while legal < 6:
		var ev := m.step_quick()
		if ev.legal: legal += 1
		if ev.over_end: break
	ok(inn.bowler == -1 and inn.last_bowler == bi, "bowler cleared at end of over, last bowler recorded")
	ok(inn.balls == 6 and inn.overs.size() == 2, "overs list advanced")

func test_free_hit_and_extras() -> void:
	print("Free hit and extras")
	var fh := 0
	var viol := 0
	var wides := 0
	var nbs := 0
	for k in 40:
		var evs: Array = []
		run_match(300 + k, k % 8, (k + 3) % 8, 1, 20, evs)
		var prev_nb := false
		for ev in evs:
			if ev.free_hit:
				fh += 1
				if not ev.wicket.is_empty() and ev.wicket.kind != "run_out":
					viol += 1
			if ev.extra == "wide": wides += 1; ok(not ev.legal, "wide is not a legal ball")
			if ev.extra == "noball": nbs += 1; ok(not ev.legal, "no-ball is not a legal ball")
	ok(fh > 0, "free hits occurred (%d)" % fh)
	ok(viol == 0, "no non-run-out dismissals on free hits")
	ok(wides > 20 and nbs > 0, "extras occur (w=%d nb=%d)" % [wides, nbs])

func test_powerplay_field() -> void:
	print("Fielding restrictions")
	var rules := Rules.t20()
	for id in Field.IDS:
		var pp := Field.positions(id, true, rules)
		ok(Field.outside_count(pp) <= 2, "%s legal in powerplay" % id)
		var np := Field.positions(id, false, rules)
		ok(Field.outside_count(np) <= 5, "%s legal outside powerplay" % id)
		ok(pp.size() == 9, "nine fielders")

func test_super_over_and_result() -> void:
	print("Ties and super overs")
	var found_tie := false
	for k in 400:
		var m := SimLib.make_match(5000 + k, k % 8, (k + 1) % 8, 1, 5)
		m.toss(true)
		if m.s.phase == "toss": m.elect("bat")
		var guard := 0
		while not m.is_over() and guard < 2000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		if m.s.inn.size() > 2:
			found_tie = true
			ok(m.s.inn[2].so and m.s.inn[2].rules.overs == 1, "super over is 1 over")
			ok(m.s.inn[2].rules.max_wickets == 2, "super over has 2 wickets")
			ok(m.s.result.type == "win" or m.s.super_n >= 3, "super over resolves the match or ends tied after 3")
			break
	ok(found_tie, "a tied match reached a super over")
