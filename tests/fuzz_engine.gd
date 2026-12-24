extends SceneTree
## Adversarial engine fuzzer: random matches driven with LEGAL and ILLEGAL inputs (bad intents, bogus deliveries,
## mid-over bowler changes, garbage field presets, calls in the wrong phase). Checks rules and invariants after every ball.
##   godot --headless --script tests/fuzz_engine.gd -- N
var fails: Dictionary = {}
var checks := 0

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
	var n := int(a[0]) if a.size() > 0 else 60
	for k in n:
		_one(k)
	print("FUZZ matches=%d checks=%d" % [n, checks])
	if fails.is_empty():
		print("FUZZ RESULT: no violations")
	for c in fails:
		print("FUZZ VIOLATION %-44s x%-6d e.g. %s" % [c, fails[c].n, fails[c].ex])
	quit()

func _one(k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + k
	var overs: int = [2, 3, 5, 10, 20][k % 5]
	var a := k % 8
	var b := (a + 1 + k % 7) % 8
	var m := SimLib.make_match(7000 + k, a, b, k % 4, overs, k % 2)
	m.toss(rng.randf() < 0.5)
	if m.s.phase == "toss":
		m.elect("bat" if rng.randf() < 0.5 else "bowl")
	var over_bowler: Dictionary = {}   # "inn:over" -> bowler index
	var over_bounce: Dictionary = {}
	var prev_over_bowler: Dictionary = {}
	var guard := 0
	while not m.is_over() and guard < 4000:
		guard += 1
		if m.s.phase == "break":
			# wrong-phase call must not change anything
			var bc0: int = m.s.ball_counter
			if rng.randf() < 0.3:
				m.play_ball(1, {"type": "good_length"})
				chk(int(m.s.ball_counter) == bc0, "play_ball accepted during innings break")
			m.continue_after_break()
			continue
		var inn := m.cur()
		# bowler selection
		if inn.bowler < 0:
			if rng.randf() < 0.4:
				var tryi: int = [-1, 11, 12, 99, rng.randi() % 11, rng.randi() % 11][rng.randi() % 6]
				var okset := m.set_bowler(tryi)
				if okset:
					var allowed := false
					for bb in m.available_bowlers():
						if bb.i == tryi and bb.ok:
							allowed = true
					chk(allowed, "set_bowler accepted a bowler not marked ok")
			if inn.bowler < 0:
				var oks: Array = m.available_bowlers().filter(func(x): return x.ok)
				chk(not oks.is_empty(), "no bowler available at over start")
				if oks.is_empty():
					return
				m.set_bowler(oks[rng.randi() % oks.size()].i)
		elif inn.balls % 6 != 0 and rng.randf() < 0.08:
			# mid-over change attempt: must be refused, and must not reset the bouncer count
			var ob: int = inn.over_bouncers
			var cur_b: int = inn.bowler
			var ti := (cur_b if rng.randf() < 0.5 else rng.randi() % 11)
			var got := m.set_bowler(ti)
			chk(not got, "set_bowler accepted mid-over", "balls=%d from %d to %d" % [inn.balls, cur_b, ti])
			chk(int(inn.over_bouncers) == ob and inn.bowler == cur_b, "mid-over set_bowler altered over state")
		# field
		if inn.field_stale or rng.randf() < 0.1:
			var f: String = [Field.IDS[rng.randi() % Field.IDS.size()], "banana", "", "ATTACKING"][rng.randi() % 4] if rng.randf() < 0.25 else Field.IDS[rng.randi() % Field.IDS.size()]
			m.set_field(f)
			chk(Field.IDS.has(String(inn.field)), "garbage field preset stored", String(inn.field))
			if not Field.IDS.has(String(inn.field)):
				m.set_field("balanced")
		# intent and delivery
		var intent: int = [1, 2, 3, 4, 6][rng.randi() % 5]
		var illegal_intent := false
		if rng.randf() < 0.06:
			intent = [0, 5, 7, -2, 99][rng.randi() % 5]
			illegal_intent = true
		var dvs: Array = m.deliveries(inn.bowler)
		var dv: Dictionary = {}
		var r := rng.randf()
		if r < 0.15:
			dv = {"type": "bouncer", "line": "stumps", "tactic": "attack"}
		elif r < 0.2:
			dv = {"type": ["banana", "", "googly", "flipper"][rng.randi() % 4]}
		elif r < 0.23:
			dv = {}
		else:
			var d: Dictionary = dvs[rng.randi() % dvs.size()]
			dv = {"type": d.type, "line": ["off", "stumps", "leg", "wide", "zzz"][rng.randi() % 5], "tactic": ["none", "attack", "control", "variation", "zzz"][rng.randi() % 5]}
		var bc: int = m.s.ball_counter
		var balls_before: int = inn.balls
		var over_idx: int = balls_before / 6
		var ev := m.play_ball(intent, dv)
		if illegal_intent:
			chk(int(m.s.ball_counter) == bc, "illegal intent resolved a ball", "intent=%d" % intent)
			continue
		if ev.is_empty():
			continue
		# post-ball invariants
		var key := "%d:%d" % [m.s.cur, over_idx]
		var bi: int = ev.bowler_i
		if over_bowler.has(key):
			chk(over_bowler[key] == bi, "two bowlers in one over", key)
		else:
			over_bowler[key] = bi
		if String(ev.dtype) == "bouncer" and (ev.legal or ev.extra == "noball"):
			over_bounce[key] = int(over_bounce.get(key, 0)) + 1
			chk(over_bounce[key] <= int(inn.rules.bouncers_per_over), "bouncer limit exceeded in an over", "%s n=%d" % [key, over_bounce[key]])
		chk(String(ev.line) in ["off", "stumps", "leg", "wide"], "unknown line accepted", String(ev.line))
		chk(String(ev.tactic) in ["none", "attack", "control", "variation"], "unknown tactic accepted", String(ev.tactic))
		var n2: Dictionary = m.s.inn[ev.inn - 1] if int(ev.inn) >= 1 and int(ev.inn) <= m.s.inn.size() else inn
		chk(n2.balls <= n2.rules.overs * 6, "balls exceed max overs")
		chk(n2.wkts <= n2.rules.max_wickets, "wickets exceed max")
		chk(n2.runs >= 0, "negative runs")
		if not n2.done:
			chk(n2.striker != n2.non, "striker == non-striker")
			chk(n2.bc[n2.striker].state != "out" and n2.bc[n2.non].state != "out", "dismissed batter still at crease")
		var outs := 0
		for i in 11:
			if n2.bc[i].state == "out":
				outs += 1
			chk(n2.bc[i].balls >= 0 and n2.bc[i].runs >= 0, "negative batter stats")
			chk(n2.wc[i].balls >= 0 and n2.wc[i].runs >= 0, "negative bowler stats")
			chk(n2.wc[i].balls <= n2.rules.max_bowler_overs * 6 + 6, "bowler over quota exceeded", "inn%d bowler %d balls %d" % [n2.idx, i, n2.wc[i].balls])
		chk(outs == n2.wkts, "dismissed count != wickets")
		if ev.over_end:
			var pk := "%d" % m.s.cur
			var prev: int = int(prev_over_bowler.get(pk, -1))
			if prev == bi:
				# allowed only if nobody else could bowl; count so we can review
				bad("same bowler bowled consecutive overs (informational)", "inn%d over %d" % [m.s.cur, over_idx])
			prev_over_bowler[pk] = bi
	chk(guard < 4000, "match did not terminate", "seed %d" % (7000 + k))
	chk(m.is_over(), "match not over at end of loop", "seed %d" % (7000 + k))
	chk(m.s.result.has("type"), "no result recorded")
	# every ball must have been scored consistently: totals reconcile
	for n3 in m.s.inn:
		var br := 0
		for i in 11:
			br += n3.bc[i].runs
		var ex: Dictionary = n3.extras
		chk(br + ex.w + ex.nb + ex.b + ex.lb + ex.pre == n3.runs, "batter runs + extras != total")
