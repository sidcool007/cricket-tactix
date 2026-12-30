extends SceneTree
## Adversarial fuzzer for every format (T5, T10, T20, Hundred, ODI, Test): random legal and illegal inputs, including declarations and
## follow-on choices at random moments, with rule and result invariants checked after every ball and a referee that recomputes a Test result
## from the innings alone.   godot --headless --script tests/fuzz_formats.gd -- N [FORMAT]
var fails: Dictionary = {}
var checks := 0
var stats := {"draws": 0, "ties": 0, "inn_wins": 0, "followons": 0, "declares": 0, "matches": 0}

func bad(cat: String, detail: String = "") -> void:
	if not fails.has(cat):
		fails[cat] = {"n": 0, "ex": detail}
	fails[cat].n += 1

func chk(cond: bool, cat: String, detail: String = "") -> void:
	checks += 1
	if not cond:
		bad(cat, detail)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 30
	var only: String = a[1] if a.size() > 1 else ""
	for k in n:
		for f in Rules.FORMATS:
			if only == "" or only == f:
				_one(k, f)
	print("FUZZF matches=%d checks=%d draws=%d ties=%d innings_wins=%d followons=%d declarations=%d" % [stats.matches, checks, stats.draws, stats.ties, stats.inn_wins, stats.followons, stats.declares])
	if fails.is_empty():
		print("FUZZF RESULT: no violations")
	for c in fails:
		print("FUZZF VIOLATION %-48s x%-6d e.g. %s" % [c, fails[c].n, fails[c].ex])
	quit()

func _one(k: int, fmt: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4200 + k * 31 + fmt.hash() % 1000
	var seed_v := 8000 + k
	var a := k % 8
	var b := (a + 1 + k % 7) % 8
	var user: int = [0, 1, -1][k % 3]
	var m := SimLib.make_match(seed_v, a, b, k % 4, 20, user, fmt)
	var test := Rules.is_test(m.s.rules)
	var B := Rules.bpo(m.s.rules)
	m.toss(rng.randf() < 0.5)
	if m.s.phase == "toss":
		m.elect("bat" if rng.randf() < 0.5 else "bowl")
	var over_bowler: Dictionary = {}
	var guard := 0
	var limit: int = 30000 if test else 6000
	var declared_by_user := 0
	while not m.is_over() and guard < limit:
		guard += 1
		if m.s.phase == "break":
			var bc0: int = m.s.ball_counter
			if rng.randf() < 0.3:
				m.play_ball(1, {"type": "good"})
				chk(int(m.s.ball_counter) == bc0, "play_ball accepted during innings break", fmt)
			if m.s.has("pending_followon"):
				chk(m.s.user == int(m.s.pending_followon.leader), "follow-on offered to a side the person does not control", fmt)
				m.continue_after_break()
				chk(m.s.phase == "break" and m.s.has("pending_followon"), "break continued before the follow-on choice", fmt)
				m.follow_on(rng.randf() < 0.5)
				stats.followons += 1
				chk(not m.follow_on(true), "follow-on answered twice", fmt)
			m.continue_after_break()
			continue
		var inn := m.cur()
		# the person's own declaration, at random, and refused when not allowed
		if test and rng.randf() < 0.004:
			var can: bool = m.can_declare()
			var did := m.declare() if inn.bat == m.s.user or rng.randf() < 0.2 else false
			chk(not did or can, "declare accepted when can_declare is false", fmt)
			if did:
				stats.declares += 1
				declared_by_user += 1
				chk(inn.done and inn.end_reason == "declared", "declared innings not closed", fmt)
				continue
		if inn.bowler < 0:
			if rng.randf() < 0.3:
				var tryi: int = [-1, 11, 99, rng.randi() % 11, rng.randi() % 11][rng.randi() % 5]
				var okset := m.set_bowler(tryi)
				if okset:
					var allowed := false
					for bb in m.available_bowlers():
						if bb.i == tryi and bb.ok:
							allowed = true
					chk(allowed, "set_bowler accepted a bowler not marked ok", fmt)
			if inn.bowler < 0:
				var oks: Array = m.available_bowlers().filter(func(x): return x.ok)
				chk(not oks.is_empty(), "no bowler available at over start", fmt)
				if oks.is_empty():
					return
				m.set_bowler(oks[rng.randi() % oks.size()].i)
		if inn.field_stale or rng.randf() < 0.05:
			m.set_field(Field.IDS[rng.randi() % Field.IDS.size()])
		var intent: int = [1, 2, 3, 4, 6][rng.randi() % 5]
		var dvs: Array = m.deliveries(inn.bowler)
		var d: Dictionary = dvs[rng.randi() % dvs.size()]
		var dv := {"type": d.type, "line": ["off", "stumps", "leg"][rng.randi() % 3], "tactic": ["none", "attack", "control", "variation"][rng.randi() % 4]}
		if not d.ok:
			dv = AI.choose_delivery(m, false, true)
		var balls_before: int = inn.balls
		var ev := m.play_ball(intent, dv)
		if ev.is_empty():
			continue
		var over_idx: int = balls_before / B
		var key := "%d:%d" % [m.s.cur, over_idx]
		var bi: int = ev.bowler_i
		if over_bowler.has(key):
			chk(over_bowler[key] == bi, "two bowlers in one over", fmt + " " + key)
		else:
			over_bowler[key] = bi
		var n2: Dictionary = m.s.inn[int(ev.inn)] if int(ev.inn) >= 0 and int(ev.inn) < m.s.inn.size() else inn
		if not test:
			chk(n2.balls <= n2.rules.overs * Rules.bpo(n2.rules), "balls exceed max overs", fmt)
		chk(n2.wkts <= n2.rules.max_wickets, "wickets exceed max", fmt)
		chk(CricketMatch.save_problem(m.s) == "", "a position the engine reached is refused by the save check", fmt + " " + CricketMatch.save_problem(m.s))
		chk(n2.runs >= 0, "negative runs", fmt)
		if not n2.done:
			chk(n2.striker != n2.non, "striker == non-striker", fmt)
			chk(n2.bc[n2.striker].state != "out" and n2.bc[n2.non].state != "out", "dismissed batter at the crease", fmt)
		var outs := 0
		for i in 11:
			if n2.bc[i].state == "out":
				outs += 1
			chk(n2.bc[i].balls >= 0 and n2.bc[i].runs >= 0 and n2.wc[i].balls >= 0 and n2.wc[i].runs >= 0, "negative stats", fmt)
			if not test:
				chk(n2.wc[i].balls <= Rules.quota_balls(n2.rules) + B, "bowler quota exceeded", "%s inn%d bowler %d balls %d" % [fmt, n2.idx, i, n2.wc[i].balls])
		chk(outs == n2.wkts, "dismissed count != wickets", fmt)
		if test:
			chk(m.balls_total() <= Rules.test_total_balls(m.s.rules) + B, "Test ran past the last day", "%d" % m.balls_total())
			chk(m.s.inn.size() <= 4, "a Test with more than four innings", "%d" % m.s.inn.size())
		if ev.over_end and not Rules.bpo(n2.rules) == B:
			bad("over length changed inside a match", fmt)
	chk(guard < limit, "match did not terminate", "%s seed %d" % [fmt, seed_v])
	chk(m.is_over(), "match not over at end of loop", fmt)
	chk(m.s.result.has("type"), "no result recorded", fmt)
	stats.matches += 1
	for n3 in m.s.inn:
		var br := 0
		for i in 11:
			br += n3.bc[i].runs
		var ex: Dictionary = n3.extras
		chk(br + ex.w + ex.nb + ex.b + ex.lb + ex.pre == n3.runs, "batter runs + extras != total", fmt)
	if test:
		_referee(m, fmt)

func _referee(m: CricketMatch, fmt: String) -> void:
	## Recompute a Test result from the innings alone.
	var res: Dictionary = m.s.result
	var inn: Array = m.s.inn
	var tot := [0, 0]
	var count := [0, 0]
	for n in inn:
		tot[int(n.bat)] += int(n.runs)
		count[int(n.bat)] += 1
	# batting order: innings 0 and 1 are different sides; the third is either of them (the follow-on side again) and the fourth the other
	if inn.size() >= 2:
		chk(inn[0].bat != inn[1].bat, "first two innings by the same side", fmt)
	if inn.size() >= 3:
		var followed: bool = inn[2].bat == inn[1].bat
		stats["fo"] = int(stats.get("fo", 0)) + (1 if followed else 0)
		if followed:
			chk(int(tot[inn[0].bat]) - int(inn[1].runs) >= int(m.s.rules.follow_on), "follow-on enforced with too small a lead", fmt)
	if inn.size() == 4:
		chk(inn[3].bat != inn[2].bat, "last two innings by the same side", fmt)
	match String(res.type):
		"draw":
			stats.draws += 1
			chk(m.balls_total() >= Rules.test_total_balls(m.s.rules) - Rules.bpo(m.s.rules) or m.balls_total() >= Rules.test_total_balls(m.s.rules), "draw before the time was up", "%d of %d" % [m.balls_total(), Rules.test_total_balls(m.s.rules)])
		"tie":
			stats.ties += 1
			chk(inn.size() == 4 and int(tot[0]) == int(tot[1]), "tie with unequal totals", "%s" % str(tot))
		"win":
			var w: int = int(res.winner)
			var l: int = 1 - w
			match String(res.by):
				"innings":
					stats.inn_wins += 1
					chk(inn.size() == 3 and int(count[w]) == 1 and int(count[l]) == 2, "innings win with the wrong innings count", "%s" % str(count))
					chk(int(res.margin) == int(tot[w]) - int(tot[l]) and int(res.margin) > 0, "innings margin wrong", "%d vs %s" % [int(res.margin), str(tot)])
				"runs":
					chk(inn.size() == 4 and int(tot[w]) - int(tot[l]) == int(res.margin) and int(res.margin) > 0, "runs margin wrong", "%d vs %s" % [int(res.margin), str(tot)])
				"wickets":
					chk(inn.size() == 4 and inn[3].bat == w and int(tot[w]) > int(tot[l]), "wickets win without passing the total", str(tot))
					chk(int(res.margin) == int(m.s.rules.max_wickets) - int(inn[3].wkts), "wickets margin wrong", fmt)
		_:
			bad("unknown result type", String(res.type))
