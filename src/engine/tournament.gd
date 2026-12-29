class_name Tournament
extends RefCounted
## "Tactix Cup": 8 fictional teams, single round robin (7 rounds), top 4 -> semi-finals -> final.
## Other fixtures are simulated by the same engine (heuristic AI) so every table is earned.

static func create(user_team: int, diff: int, seed_v: int, o: Dictionary = {}) -> Dictionary:
	## o (optional): "rounds" league rounds (1-7, default 7), "playoff" ("semis": top four, semi-finals and a final; "final": the top two play a final),
	## "format" a Rules format id, "comp" the calendar competition this Cup is.
	var ids: Array = range(8)
	# circle-method round robin
	var rounds: Array = []
	var arr: Array = ids.duplicate()
	for r in 7:
		var fx: Array = []
		for i in 4:
			fx.append([arr[i], arr[7 - i]])
		rounds.append(fx)
		arr.insert(1, arr.pop_back())
	var nr: int = clampi(int(o.get("rounds", 7)), 1, 7)
	var t := {"v": 1, "user": user_team, "diff": diff, "seed": seed_v, "rounds": rounds.slice(0, nr), "round": 0, "results": {}, "stage": "league",
		"playoffs": [], "champion": -1, "user_log": [], "stats": {}}
	if o.has("playoff"):
		t["po"] = String(o.playoff)
	if o.has("format"):
		t["format"] = String(o.format)
	if o.has("comp"):
		t["comp"] = String(o.comp)
	return t

static func rounds_total(t: Dictionary) -> int:
	return t.rounds.size()

static func has_semis(t: Dictionary) -> bool:
	return String(t.get("po", "semis")) == "semis"

static func valid(t) -> bool:
	## An empty dictionary means "no cup yet". Anything else must have the shape the screens and the table rely on.
	if typeof(t) != TYPE_DICTIONARY:
		return false
	if t.is_empty():
		return true
	for k in ["user", "diff", "seed", "rounds", "round", "results", "stage", "playoffs", "champion"]:
		if not t.has(k):
			return false
	if typeof(t.rounds) != TYPE_ARRAY or t.rounds.size() < 1 or t.rounds.size() > 7 or typeof(t.results) != TYPE_DICTIONARY or typeof(t.playoffs) != TYPE_ARRAY:
		return false
	if typeof(t.round) != TYPE_INT or t.round < 0 or t.round > t.rounds.size() or typeof(t.user) != TYPE_INT or t.user < 0 or t.user > 7:
		return false
	if typeof(t.stage) != TYPE_STRING or not ["league", "semi", "final", "done"].has(t.stage):
		return false
	for k in t.results:
		var r = t.results[k]
		if typeof(r) != TYPE_DICTIONARY:
			return false
		if String(k).begins_with("L"):
			for f in ["a", "b", "ra_runs", "ra_balls", "rb_runs", "rb_balls", "winner"]:
				if not r.has(f):
					return false
			if typeof(r.a) != TYPE_INT or typeof(r.b) != TYPE_INT or r.a < 0 or r.a > 7 or r.b < 0 or r.b > 7:
				return false
	for fx in t.rounds:
		if typeof(fx) != TYPE_ARRAY or fx.size() != 4:
			return false
	return true

static func key(a: int, b: int, tag: String) -> String:
	return "%s:%d-%d" % [tag, a, b]

static func table(t: Dictionary) -> Array:
	var rows: Array = []
	for i in 8:
		rows.append({"team": i, "p": 0, "w": 0, "l": 0, "t": 0, "pts": 0, "rf": 0, "bf": 0, "ra": 0, "ba": 0, "nrr": 0.0})
	for k in t.results:
		if not String(k).begins_with("L"):
			continue
		var r: Dictionary = t.results[k]
		var a: Dictionary = rows[r.a]
		var b: Dictionary = rows[r.b]
		a.p += 1
		b.p += 1
		a.rf += r.ra_runs; a.bf += r.ra_balls; a.ra += r.rb_runs; a.ba += r.rb_balls
		b.rf += r.rb_runs; b.bf += r.rb_balls; b.ra += r.ra_runs; b.ba += r.ra_balls
		if r.winner == r.a:
			a.w += 1; a.pts += 2; b.l += 1
		elif r.winner == r.b:
			b.w += 1; b.pts += 2; a.l += 1
		else:
			a.t += 1; b.t += 1; a.pts += 1; b.pts += 1
	for x in rows:
		var f: float = x.rf * 6.0 / maxf(x.bf, 1.0)
		var a2: float = x.ra * 6.0 / maxf(x.ba, 1.0)
		x.nrr = (f - a2) if x.bf > 0 and x.ba > 0 else 0.0     # runs per over scored minus runs per over conceded
	# points, then net run rate, then team index so the order never depends on the sort's handling of equal rows
	rows.sort_custom(func(p, q): return p.pts > q.pts or (p.pts == q.pts and (p.nrr > q.nrr or (p.nrr == q.nrr and p.team < q.team))))
	return rows

static func result_from_match(m: CricketMatch, a: int, b: int, side_a: int) -> Dictionary:
	## a/b are tournament team indices; side_a is which match side is team a.
	var r: Dictionary = m.s.result
	var main_balls: int = Rules.innings_balls(m.s.main_rules)
	var res := {"a": a, "b": b, "winner": -1}
	var ra_runs := 0
	var ra_balls := 0
	var rb_runs := 0
	var rb_balls := 0
	for n in m.s.inn:                          # every innings of the match (two in limited overs, up to four in a Test); super overs are not part of the rate
		if n.so or n.synthetic:
			continue
		var balls: int = int(n.balls) if (n.end_reason != "all_out" or main_balls == 0) else main_balls
		if int(n.bat) == side_a:
			ra_runs += int(n.runs)
			ra_balls += balls
		else:
			rb_runs += int(n.runs)
			rb_balls += balls
	res["ra_runs"] = ra_runs
	res["ra_balls"] = ra_balls
	res["rb_runs"] = rb_runs
	res["rb_balls"] = rb_balls
	if r.type == "win":
		res.winner = a if r.winner == side_a else b
	res["text"] = r.text
	return res

static func sim_fixture(t: Dictionary, a: int, b: int, tag: String, teams: Array, absent_ids: Array = []) -> Dictionary:
	var ta: Dictionary = teams[a]
	var tb: Dictionary = teams[b]
	var sd: int = int(t.seed) * 131 + a * 17 + b * 5 + String(tag).hash() % 997
	var away: Array = []
	for pid in absent_ids:                            # players on duty elsewhere are not in the XI while the Cup's fixture is played without them
		for tm0 in [ta, tb]:
			for q in tm0.squad:
				if String(q.id) == String(pid) and not q.has("away"):
					q["away"] = true
					away.append(q)
	var xi: Array = [Content.default_xi(ta), Content.default_xi(tb)]
	for q in away:
		q.erase("away")
	var kp: Array = []
	for side in 2:
		var tm: Dictionary = [ta, tb][side]
		var k := 0
		for j in 11:
			if tm.squad[xi[side][j]].role == "WK":
				k = j
		kp.append(k)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := CricketMatch.create({"teams": [ta, tb], "xi": xi, "captain": [0, 0], "keeper": kp, "user": -1, "diff": t.diff,
		"rules": (Rules.make(String(t.format)) if t.has("format") else Rules.for_overs(int(t.get("overs", 20)))), "venue": Content.pick_venue(rng), "seed": sd})
	m.toss(true)
	var guard := 0
	while not m.is_over() and guard < 20000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.step_quick()
	var res := result_from_match(m, a, b, 0)
	var batting: Array = []
	for n in m.s.inn:
		if n.so:
			continue
		for i in 11:
			var bc: Dictionary = n.bc[i]
			var wc: Dictionary = n.wc[i]
			if bc.balls > 0 or wc.balls > 0:
				batting.append({"id": m.s.teams[n.bat].xi[i].id if bc.balls > 0 else "", "name": m.s.teams[n.bat].xi[i].name, "team": m.s.teams[n.bat].abbr, "runs": bc.runs, "balls": bc.balls})
				if wc.balls > 0:
					batting.append({"id": "w:" + m.s.teams[n.bowl].xi[i].id, "name": m.s.teams[n.bowl].xi[i].name, "team": m.s.teams[n.bowl].abbr, "wkts": wc.wkts, "wruns": wc.runs})
	res["lines"] = batting
	return res

static func sim_round_others(t: Dictionary, teams: Array) -> void:
	## Simulate every fixture of the current league round that does not involve the user.
	var fx: Array = t.rounds[t.round]
	for f in fx:
		if f[0] == t.user or f[1] == t.user:
			continue
		var k := key(f[0], f[1], "L")
		if not t.results.has(k):
			t.results[k] = sim_fixture(t, f[0], f[1], "L%d" % t.round, teams)

static func record(t: Dictionary, tag: String, a: int, b: int, res: Dictionary) -> void:
	t.results[key(a, b, tag)] = res

static func auto_step(t: Dictionary, teams: Array, absent_ids: Array = []) -> Dictionary:
	## Plays the user's next fixture with the heuristic AI on both sides (the person is not there: a stand-in side, no focus) and advances the Cup.
	## Returns the recorded result ({} if the user has no fixture now, in which case the Cup is just advanced).
	var f := user_fixture(t)
	if f.is_empty():
		advance(t, teams)
		return {}
	var tag := "L"
	if t.stage != "league":
		for p in t.playoffs:
			if p[0] == f[0] and p[1] == f[1]:
				tag = String(p[2])
	var res := sim_fixture(t, f[0], f[1], "%s%d" % [tag, t.round], teams, absent_ids)
	if tag != "L" and int(res.winner) < 0:
		res.winner = f[0]
	record(t, tag, f[0], f[1], res)
	advance(t, teams)
	var g2 := 0
	while t.stage in ["semi", "final"] and not user_alive(t) and g2 < 4:
		g2 += 1
		advance(t, teams)
	return res

static func user_fixture(t: Dictionary) -> Array:
	if t.stage == "league":
		for f in t.rounds[t.round]:
			if f[0] == t.user or f[1] == t.user:
				return f
	elif t.stage in ["semi", "final"]:
		for f in t.playoffs:
			if (f[0] == t.user or f[1] == t.user) and not t.results.has(key(f[0], f[1], f[2])):
				return [f[0], f[1]]
	return []


static func advance(t: Dictionary, teams: Array) -> void:
	## Called after the user's fixture (or when eliminated) to move the competition forward.
	if t.stage == "league":
		sim_round_others(t, teams)
		t.round += 1
		if t.round >= t.rounds.size():
			var tb := table(t)
			if has_semis(t):
				var top: Array = [tb[0].team, tb[1].team, tb[2].team, tb[3].team]
				t.playoffs = [[top[0], top[3], "S1"], [top[1], top[2], "S2"]]
				t.stage = "semi"
			else:
				t.playoffs = [[tb[0].team, tb[1].team, "F"]]
				t.stage = "final"
		return
	if t.stage == "semi":
		# sim the semi the user is not in
		var done := true
		for f in t.playoffs:
			var k := key(f[0], f[1], f[2])
			if not t.results.has(k):
				if f[0] != t.user and f[1] != t.user:
					t.results[k] = sim_fixture(t, f[0], f[1], f[2], teams)
					if t.results[k].winner < 0:
						t.results[k].winner = f[0]
				else:
					done = false
		if done:
			var w: Array = []
			for f in t.playoffs:
				w.append(t.results[key(f[0], f[1], f[2])].winner)
			t.playoffs = [[w[0], w[1], "F"]]
			t.stage = "final"
		return
	if t.stage == "final":
		var f: Array = t.playoffs[0]
		var k2 := key(f[0], f[1], "F")
		if not t.results.has(k2):
			if f[0] != t.user and f[1] != t.user:
				t.results[k2] = sim_fixture(t, f[0], f[1], "F", teams)
				if t.results[k2].winner < 0:
					t.results[k2].winner = f[0]
		if t.results.has(k2):
			t.champion = t.results[k2].winner
			t.stage = "done"

static func user_alive(t: Dictionary) -> bool:
	if t.stage == "semi":
		for f in t.playoffs:
			if f[0] == t.user or f[1] == t.user:
				return true
		return false
	if t.stage == "final":
		return t.playoffs[0][0] == t.user or t.playoffs[0][1] == t.user
	return true

static func leaders(t: Dictionary) -> Dictionary:
	var runs := {}
	var wk := {}
	for k in t.results:
		var r: Dictionary = t.results[k]
		for l in r.get("lines", []):
			var pid: String = String(l.get("id", l.name)).trim_prefix("w:")      # key by player id: two players may share a name
			if l.has("runs"):
				var e: Dictionary = runs.get(pid, {"name": l.name, "team": l.team, "runs": 0})
				e.runs += l.runs
				runs[pid] = e
			elif l.has("wkts"):
				var e2: Dictionary = wk.get(pid, {"name": l.name, "team": l.team, "wkts": 0})
				e2.wkts += l.wkts
				wk[pid] = e2
	var rl: Array = runs.values()
	rl.sort_custom(func(a, b): return a.runs > b.runs)
	var wl: Array = wk.values()
	wl.sort_custom(func(a, b): return a.wkts > b.wkts)
	return {"runs": rl.slice(0, 5), "wkts": wl.slice(0, 5)}
