extends SceneTree
## Event-sequence referee and deterministic-replay check.   godot --headless --script tests/event_sequence.gd -- N [FORMAT]
## A correct final score can hide wrong cricket, so every delivery's event is compared with the state change it caused, using rules written out
## here independently of the engine:
##   - the innings runs rise by exactly the event's runs; the legal-ball count rises by one exactly when the ball is legal
##   - a wicket event raises the wicket count by one, and no more than one; nothing else changes it
##   - the bowler's balls rise by one exactly on a legal ball; the striker's balls rise on a legal ball or a no-ball, never on a wide
##   - the strike: after a legal ball with no wicket and no byes, it changes iff the runs run were odd XOR the ends changed (every over, but in the
##     Hundred every ten balls)
##   - after a no-ball the next ball is a free hit and only a run-out can dismiss; a legal ball ends it
##   - a set/over end happens exactly on a legal ball whose count is a multiple of the set length
##   - the scorecard adds up after every ball: batters' runs plus wides, no-balls, byes, leg-byes and any pre-match bucket equal the innings total; what the
##     bowlers conceded equals the total less byes and leg-byes; the partnerships add up to the total; one fall of wicket is recorded per wicket
##   - an innings ends at the right ball and the result agrees with the scorecard: a chase ends the instant the target is reached (extras included) and
##     never before; ten wickets or the last legal ball end an innings that has not reached it; equal scores go to a super over (a tie only after three);
##     the winner, the margin in runs or wickets and the balls left are recomputed from the innings alone
## and every match is played twice from the same seed with the same decisions: the state after every ball must be byte-identical (deterministic replay).
var fails: Dictionary = {}
var checks := 0
var balls_seen := 0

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
	var n := int(a[0]) if a.size() > 0 else 12
	var only: String = a[1] if a.size() > 1 else ""
	for k in n:
		for f in Rules.FORMATS:
			if only == "" or only == f:
				_pair(k, f)
	print("EVSEQ matches=%d balls=%d checks=%d" % [n * (1 if only != "" else Rules.FORMATS.size()), balls_seen, checks])
	if fails.is_empty():
		print("EVSEQ RESULT: no violations")
	for c in fails:
		print("EVSEQ VIOLATION %-60s x%d  e.g. %s" % [c, fails[c].n, fails[c].ex])
	quit(0 if fails.is_empty() else 1)

func _make(k: int, fmt: String) -> CricketMatch:
	var a := k % 8
	var b := (k * 3 + 1) % 8
	if a == b:
		b = (b + 1) % 8
	var m := SimLib.make_match(9100 + k, a, b, 1, 20, -1, fmt)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat" if k % 2 == 0 else "bowl")
	return m

func _pair(k: int, fmt: String) -> void:
	## Two copies, one decision stream (a generator seeded from k), compared after every ball; the first copy is also refereed.
	var m1 := _make(k, fmt)
	var m2 := _make(k, fmt)
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 5000 + k
	r2.seed = 5000 + k
	var guard := 0
	while not m1.is_over() and guard < 6000:
		guard += 1
		if m1.s.phase == "break":
			m1.continue_after_break()
			m2.continue_after_break()
			continue
		var snap: Array = []
		var e1 := _step(m1, r1, snap)
		var e2 := _step(m2, r2, [])
		var before: Dictionary = snap[0]
		if e1.is_empty():
			chk(e2.is_empty(), "replay: one copy refused a ball the other played", fmt)
			continue
		balls_seen += 1
		chk(var_to_bytes(m1.s) == var_to_bytes(m2.s), "replay: the state differs after the same decisions", "%s match %d ball %d" % [fmt, k, int(m1.s.ball_counter)])
		chk(var_to_bytes(e1) == var_to_bytes(e2), "replay: the event differs after the same decisions", "%s match %d ball %d" % [fmt, k, int(m1.s.ball_counter)])
		_referee(m1, before, e1, fmt, k)
	chk(m1.is_over() and m2.is_over(), "match did not finish", "%s match %d" % [fmt, k])
	if m1.is_over():
		chk(var_to_bytes(m1.s.result) == var_to_bytes(m2.s.result), "replay: the result differs", "%s match %d" % [fmt, k])

func _step(m: CricketMatch, rng: RandomNumberGenerator, snap: Array) -> Dictionary:
	var inn := m.cur()
	if inn.bowler < 0:
		var ok: Array = m.available_bowlers().filter(func(b): return b.ok)
		m.set_bowler(ok[rng.randi() % ok.size()].i)
	if inn.field_stale:
		m.set_field(Field.IDS[rng.randi() % Field.IDS.size()])
	snap.append(_snap(m))                               # after the bowler and field are chosen, just before the ball
	var intent: int = [1, 2, 3, 4, 6][rng.randi() % 5]
	var dvs: Array = m.deliveries(inn.bowler).filter(func(d): return d.ok)
	var d: Dictionary = dvs[rng.randi() % dvs.size()]
	return m.play_ball(intent, {"type": d.type, "line": ["off", "stumps", "leg"][rng.randi() % 3], "tactic": ["none", "attack", "control"][rng.randi() % 3]})

func _snap(m: CricketMatch) -> Dictionary:
	var inn := m.cur()
	return {"idx": int(inn.idx), "runs": int(inn.runs), "balls": int(inn.balls), "wkts": int(inn.wkts), "striker": int(inn.striker), "non": int(inn.non),
		"free_hit": bool(inn.free_hit), "bowler": int(inn.bowler), "wb": int(inn.wc[int(inn.bowler)].balls) if int(inn.bowler) >= 0 else 0,
		"sb": int(inn.bc[int(inn.striker)].balls), "bpo": Rules.bpo(inn.rules), "end": Rules.end_balls(inn.rules)}

func _referee(m: CricketMatch, b: Dictionary, ev: Dictionary, fmt: String, k: int) -> void:
	var inn: Dictionary = m.s.inn[int(ev.inn)]
	var where := "%s match %d innings %d ball %d" % [fmt, k, int(ev.inn), int(m.s.ball_counter)]
	if int(inn.idx) != int(b.idx):
		return                                            # the ball closed an innings that was followed by a new one: the sums below are for the old innings
	var legal: bool = bool(ev.legal)
	var wicket: bool = not ev.wicket.is_empty()
	chk(int(inn.runs) - int(b.runs) == int(ev.runs), "innings runs did not rise by the event's runs", where + " +%d vs %d" % [int(inn.runs) - int(b.runs), int(ev.runs)])
	chk(int(inn.balls) - int(b.balls) == (1 if legal else 0), "legal-ball count not matched to the event", where)
	chk(int(inn.wkts) - int(b.wkts) == (1 if wicket else 0), "wicket count not matched to the event", where)
	chk(int(ev.runs) >= 0, "negative runs in an event", where)
	chk(int(inn.wc[int(b.bowler)].balls) - int(b.wb) == (1 if legal else 0), "the bowler's balls not matched to the event", where)
	if String(ev.kind) != "wide":
		chk(int(inn.bc[int(b.striker)].balls) - int(b.sb) == (1 if (legal or String(ev.kind) == "noball") else 0) or wicket, "the striker's balls not matched to the event", where)
	_ending(m, b, ev, inn, fmt, where)
	var bat_sum := 0
	var bowl_sum := 0
	for i in 11:
		bat_sum += int(inn.bc[i].runs)
		bowl_sum += int(inn.wc[i].runs)
	var ex: Dictionary = inn.extras
	var ex_sum: int = int(ex.w) + int(ex.nb) + int(ex.b) + int(ex.lb) + int(ex.pre)
	chk(bat_sum + ex_sum == int(inn.runs), "batters' runs plus extras do not make the innings total", where + " %d + %d vs %d" % [bat_sum, ex_sum, int(inn.runs)])
	chk(bowl_sum == int(inn.runs) - int(ex.b) - int(ex.lb) - int(ex.pre), "what the bowlers conceded does not match the total", where + " %d vs %d" % [bowl_sum, int(inn.runs) - int(ex.b) - int(ex.lb) - int(ex.pre)])
	var part_sum: int = int(inn.part.runs)
	for pp in inn.parts:
		part_sum += int(pp.runs)
	chk(part_sum == int(inn.runs) - int(ex.pre), "partnerships do not add up to the innings total", where + " %d vs %d" % [part_sum, int(inn.runs) - int(ex.pre)])
	chk(inn.fow.size() == int(inn.wkts), "falls of wickets do not match the wickets", where)
	var over_end: bool = bool(ev.over_end)
	chk(over_end == (legal and int(inn.balls) % int(b.bpo) == 0), "a set end is not exactly a legal ball at a multiple of the set length", where)
	if over_end:
		chk(bool(ev.get("end_change", false)) == (int(inn.balls) % int(b.end) == 0), "an end change is not exactly a multiple of the end-change length", where)
	if b.free_hit and wicket:
		chk(String(ev.wicket.get("kind", "")) == "run_out", "a free hit ended in a dismissal other than a run-out", where + " " + String(ev.wicket.get("kind", "")))
	if String(ev.kind) == "noball":
		chk(bool(inn.free_hit), "no free hit after a no-ball", where)
	elif legal:
		chk(not bool(inn.free_hit), "a free hit survived a legal ball", where)
	# the strike, from the rule written out here
	var plain: bool = legal and not wicket and not bool(ev.get("bye", 0)) and not bool(ev.get("legbye", 0)) and ["dot", "run", "four", "six"].has(String(ev.kind))
	if plain and not bool(inn.done):
		var swapped: bool = int(inn.striker) != int(b.striker)
		var expect: bool = (int(ev.runs) % 2 == 1) != bool(ev.get("end_change", false))
		chk(swapped == expect, "the strike is wrong after the ball", where + " runs=%d end_change=%s swapped=%s" % [int(ev.runs), str(ev.get("end_change", false)), str(swapped)])

func _ending(m: CricketMatch, b: Dictionary, ev: Dictionary, inn: Dictionary, fmt: String, where: String) -> void:
	if String(ev.get("innings_end", "")) == "" or Rules.is_test(inn.rules):
		return
	var reason := String(inn.end_reason)
	var total: int = Rules.innings_balls(inn.rules)
	if int(inn.target) == 0:
		chk(reason == "all_out" or reason == "overs", "a first innings ended for another reason", where + " " + reason)
		chk(reason != "all_out" or int(inn.wkts) >= int(inn.rules.max_wickets), "all out without ten wickets", where)
		chk(reason != "overs" or int(inn.balls) == total, "innings ended on overs before the last legal ball", where)
		chk(m.s.phase == "break", "no innings break after the first innings", where)
		return
	var tgt: int = int(inn.target)
	if int(inn.runs) >= tgt:
		chk(int(b.runs) < tgt, "the chase went on after the target was reached", where)
		chk(m.s.phase == "done" and m.s.result.get("type", "") == "win" and int(m.s.result.winner) == int(inn.bat) and m.s.result.by == "wickets", "target reached but the chasing side was not given the win", where)
		if m.s.phase == "done":
			chk(int(m.s.result.margin) == int(inn.rules.max_wickets) - int(inn.wkts) and int(m.s.result.balls_left) == total - int(inn.balls), "winning margin disagrees with the scorecard", where)
	else:
		chk(reason == "all_out" or reason == "overs", "a chase that fell short ended for another reason", where + " " + reason)
		chk(reason != "overs" or int(inn.balls) == total, "chase ended on overs before the last legal ball", where)
		if int(inn.runs) == tgt - 1:
			chk(m.s.phase == "break" and bool(m.s.get("pending_super", false)) or (m.s.phase == "done" and m.s.result.get("type", "") == "tie" and int(m.s.super_n) >= 3), "equal scores did not go to a super over (or a tie before three)", where)
		else:
			chk(m.s.phase == "done" and m.s.result.get("type", "") == "win" and int(m.s.result.winner) == int(inn.bowl) and m.s.result.by == "runs" and int(m.s.result.margin) == tgt - 1 - int(inn.runs), "defending side not given the win by the right margin", where + " " + str(m.s.result))
