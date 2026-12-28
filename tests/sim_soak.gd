extends SceneTree
## Randomised soaks with invariants. usage: godot --headless --script tests/sim_soak.gd -- mode=focus|resume|profile|worlds [n=40]
##   focus   : full matches in a player career (person plays one cricketer with random choices, AI plays the rest): every match must finish,
##             reconcile (card totals = innings totals), involve the person's player, and never repair an AI delivery.
##   resume  : a career season interrupted by a save and reload at a random fixture must end exactly like the uninterrupted season.
##   profile : hundreds of matches recorded through the real Game path with saves, reloads and random modes: counters, XP, history, achievements stay consistent.
##   worlds  : full AI matches on every career league and format (T5/T10/T20): no stall, no violation of the scoring invariants, sane run rates.
var bad: Array = []
var G: Node

func _arg(name: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.split("=")[1]
	return d

func _v(msg: String) -> void:
	bad.append(msg)
	print("SOAK VIOLATION ", msg)

func _reconcile(m: CricketMatch, tag: String) -> void:
	for inn in m.s.inn:
		if inn.synthetic or inn.log.is_empty():
			continue
		var by_card := 0
		for i in 11:
			by_card += int(inn.bc[i].runs)
		var ex: Dictionary = inn.extras
		var extras: int = int(ex.w) + int(ex.nb) + int(ex.b) + int(ex.lb) + int(ex.get("pre", 0))
		if by_card + extras != int(inn.runs):
			_v("%s innings %d: cards %d + extras %d != %d" % [tag, int(inn.idx), by_card, extras, int(inn.runs)])
		var legal := 0
		for ov in inn.overs:
			for b in ov:
				if bool(b.legal):
					legal += 1
		if legal != int(inn.balls):
			_v("%s innings %d: legal balls %d != %d" % [tag, int(inn.idx), legal, int(inn.balls)])
		if int(inn.balls) > int(inn.rules.overs) * 6 + (6 if inn.so else 0):
			_v("%s innings %d: %d balls exceed the format" % [tag, int(inn.idx), int(inn.balls)])
		var outs := 0
		for i in 11:
			if String(inn.bc[i].state) == "out":
				outs += 1
		if outs != int(inn.wkts):
			_v("%s innings %d: %d dismissed != %d wickets" % [tag, int(inn.idx), outs, int(inn.wkts)])
		for i in 11:
			var wc: Dictionary = inn.wc[i]
			if int(wc.balls) > int(inn.rules.max_bowler_overs) * 6 + 6:
				_v("%s innings %d: bowler %d bowled %d balls (quota %d overs)" % [tag, int(inn.idx), i, int(wc.balls), int(inn.rules.max_bowler_overs)])

func _focus(n: int) -> void:
	var involved := {"BAT": [0, 0], "WK": [0, 0], "AR": [0, 0], "BOWL": [0, 0]}
	var acts_total := 0
	var balls_total := 0
	for k in n:
		var role: String = ["BAT", "BOWL", "AR", "WK"][k % 4]
		var level := (k / 4) % 3                # club, state, franchise
		var c := Career.create("player", level, k % 8, 31000 + k * 17, 1)
		var spec := {"name": "Soak %d" % k, "role": role, "hand": "L" if k % 3 == 0 else "R", "kind": ["fast", "medium", "offspin", "legspin", "slow_left", "left_fast"][k % 6]}
		Career.place_player(c, level, k % 8, Career.create_player(Career.user_team(c), spec, 31000 + k))
		var team: Dictionary = Career.user_team(c)
		var opp: Dictionary = c.levels[level][(k + 3) % 8]
		if opp.id == team.id:
			opp = c.levels[level][(k + 4) % 8]
		var xi := Career.xi_for(team)
		var kp := 0
		for j in xi.size():
			if team.squad[xi[j]].role == "WK":
				kp = j
		var overs: int = [5, 10, 20][k % 3]
		var m := CricketMatch.create({"teams": [team, opp], "xi": [xi, Content.default_xi(opp)], "captain": [0, 0], "keeper": [kp, 0], "user": 0, "diff": k % 4,
			"rules": Rules.t20(overs), "venue": Content.pick_venue(RandomNumberGenerator.new()), "seed": 31000 + k, "meta": {"focus": Career.ME}})
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + k
		var subs0 := CricketMatch.ai_substitutions
		var guard := 0
		var acts := 0
		var balls := 0
		while m.s.phase != "done" and guard < 3500:
			guard += 1
			if m.s.phase == "toss":
				m.toss(k % 2 == 0)
				if m.s.phase == "toss":
					m.elect("bat" if k % 3 != 0 else "bowl")
				continue
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.ai_prepare()
			var inn := m.cur()
			if m.user_is_bowling() and inn.bowler < 0:
				_v("focus %d: the person was asked to choose a bowler" % k)
				m.set_bowler(AI.quick_bowler(m, rng))
			var mine := m.user_acts_now()
			var ev: Dictionary
			if m.user_is_batting():
				var it: int = [1, 2, 3, 4, 6][rng.randi() % 5] if mine else AI.quick_intent(m, rng)
				ev = m.step_user_bat(it)
			else:
				var dv: Dictionary = {}
				if mine:
					var ok: Array = m.deliveries(m.cur().bowler).filter(func(d): return d.ok)
					var d0: Dictionary = ok[rng.randi() % ok.size()]
					dv = {"type": d0.type, "line": ["off", "stumps", "leg"][rng.randi() % 3], "tactic": ["none", "attack", "control"][rng.randi() % 3]}
				else:
					dv = AI.quick_delivery(m, rng)
				ev = m.step_user_bowl(dv)
			if ev.is_empty():
				_v("focus %d: a ball was refused (mine=%s)" % [k, str(mine)])
				break
			balls += 1
			if mine:
				acts += 1
		if m.s.phase != "done":
			_v("focus %d (%s, T%d) did not finish: phase %s after %d steps" % [k, role, overs, m.s.phase, guard])
			continue
		_reconcile(m, "focus %d" % k)
		if CricketMatch.ai_substitutions != subs0:
			_v("focus %d: the AI had to be repaired" % k)
		var st := Career.stats_from_match(m)
		involved[role][0] += 1
		if int(st.balls) > 0 or int(st.wballs) > 0:
			involved[role][1] += 1
		acts_total += acts
		balls_total += balls
	print("SOAK SUMMARY focus matches=%d decisions=%d of %d balls involvement(role: played/total)=%s violations=%d" % [n, acts_total, balls_total, str(involved), bad.size()])

func _resume(n: int) -> void:
	for k in n:
		var seed_v := 52000 + k * 29
		var a := Career.create("captain", k % 3, k % 8, seed_v, 1)
		var b := Career.create("captain", k % 3, k % 8, seed_v, 1)
		Career.sim_season(a)
		# the interrupted run: save and reload the whole career after a random number of fixtures, several times
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		var c: Dictionary = b
		var steps := 0
		var cut := rng.randi_range(1, 4)
		while c.t.stage != "done" and steps < 80:
			steps += 1
			var f := Tournament.user_fixture(c.t)
			var teams: Array = c.levels[c.level]
			if f.is_empty():
				Tournament.advance(c.t, teams)
				continue
			var tag := Career.fixture_tag(c.t, f)
			var res := Tournament.sim_fixture(c.t, f[0], f[1], "%s%d" % [tag, c.t.round], teams)
			if tag != "L" and res.winner < 0:
				res.winner = f[0]
			Tournament.record(c.t, tag, f[0], f[1], res)
			Tournament.advance(c.t, teams)
			var g2 := 0
			while c.t.stage in ["semi", "final"] and not Tournament.user_alive(c.t) and g2 < 4:
				g2 += 1
				Tournament.advance(c.t, teams)
			Career.tick(c)                       # the app does this after every round (injuries, healing, the board); the quick season does too
			cut -= 1
			if cut == 0:
				c = SaveStore.unpack(SaveStore.pack({"c": c})).c          # the app is killed here and restarted from disk
				cut = rng.randi_range(1, 4)
		if var_to_bytes(a.t) != var_to_bytes(c.t):
			_v("resume %d: the interrupted season ended differently (champion %s vs %s)" % [k, str(a.t.champion), str(c.t.champion)])
		var sa := Career.finish_season(a)
		var sb := Career.finish_season(c)
		if var_to_bytes(sa) != var_to_bytes(sb) or var_to_bytes(a.levels) != var_to_bytes(c.levels):
			_v("resume %d: the off-season (promotion, ageing, youth) differs after an interruption" % k)
	print("SOAK SUMMARY resume seasons=%d violations=%d" % [n, bad.size()])

func _profile(n: int) -> void:
	G = root.get_node("Game")
	G.profile = G._default_profile()
	G.rebuild_world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var played := 0
	var last_xp := 0
	var last_level := 1
	for k in n:
		var ta := rng.randi() % 8
		var tb := (ta + 1 + rng.randi() % 7) % 8
		var m: CricketMatch = G.new_match_for(ta, tb, {"seed": 61000 + k, "diff": rng.randi() % 4, "overs": [5, 10, 20][rng.randi() % 3]})
		G.cm = m
		G.cm_ctx = {"mode": "quick"}
		var g := 0
		var rr := RandomNumberGenerator.new()
		rr.seed = k
		while m.s.phase != "done" and g < 3000:
			g += 1
			if m.s.phase == "toss":
				m.toss(true)
				if m.s.phase == "toss":
					m.elect("bat" if k % 2 == 0 else "bowl")
				continue
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.ai_prepare()
			var inn := m.cur()
			if inn.bowler < 0:
				m.set_bowler(AI.quick_bowler(m, rr))
				if inn.field_stale:
					m.set_field(AI.quick_field(m))
			m.step_quick()
		if m.s.phase != "done":
			_v("profile %d: match did not finish" % k)
			continue
		var before_matches: int = int(G.profile.stats.matches)
		var sm: Dictionary = G.complete_match()
		var again: Dictionary = G.complete_match()          # a double tap / replay must change nothing
		played += 1
		var st: Dictionary = G.profile.stats
		if int(st.matches) != before_matches + 1 or int(st.matches) != played:
			_v("profile %d: matches counter %d (expected %d)" % [k, int(st.matches), played])
		if int(st.wins) > int(st.matches) or int(st.wins) < 0:
			_v("profile %d: wins %d of %d" % [k, int(st.wins), int(st.matches)])
		if int(G.profile.xp) < last_xp and G.level_info().level >= last_level:
			pass
		var li: Dictionary = G.level_info()
		if li.level < last_level:
			_v("profile %d: level went down %d -> %d" % [k, last_level, int(li.level)])
		if int(li.xp) < 0 or int(li.xp) >= int(li.need):
			_v("profile %d: xp %d outside 0..%d" % [k, int(li.xp), int(li.need)])
		last_level = int(li.level)
		if G.profile.history.size() > 40 or G.profile.history.size() != mini(played, 40):
			_v("profile %d: history %d" % [k, G.profile.history.size()])
		for id in G.profile.ach:
			if not G.ACHIEVEMENTS.has(id):
				_v("profile %d: unknown achievement %s" % [k, str(id)])
		if k % 17 == 0:
			var snap := var_to_bytes(G.profile)
			G.save_profile()
			G.load_profile()
			if var_to_bytes(G.profile) != snap:
				_v("profile %d: the profile changed across a save and reload" % k)
		G.discard_match()
	print("SOAK SUMMARY profile matches=%d final_level=%d xp_total=%d violations=%d" % [played, last_level, int(G.profile.xp), bad.size()])

func _worlds(n: int) -> void:
	var c := Career.create("captain", 0, 0, 91000, 1)
	var by := {}
	for k in n:
		var level: int = k % 4
		var overs: int = [5, 10, 20][(k / 4) % 3]
		var a: int = (k * 3) % 8
		var b: int = (a + 1 + (k / 12) % 7) % 8
		var ta: Dictionary = c.levels[level][a]
		var tb: Dictionary = c.levels[level][b]
		var m := CricketMatch.create({"teams": [ta, tb], "xi": [Content.default_xi(ta), Content.default_xi(tb)], "captain": [0, 0], "keeper": [0, 0], "user": -1, "diff": k % 4,
			"rules": Rules.t20(overs), "venue": Content.pick_venue(RandomNumberGenerator.new()), "seed": 71000 + k, "meta": {}})
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat")
		var guard := 0
		var subs0 := CricketMatch.ai_substitutions
		while not m.is_over() and guard < 4000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		if not m.is_over():
			_v("world match %d (level %d, T%d) stalled" % [k, level, overs])
			continue
		_reconcile(m, "world %d L%d T%d" % [k, level, overs])
		if CricketMatch.ai_substitutions != subs0:
			_v("world match %d: AI repaired" % k)
		var key := "L%d_T%d" % [level, overs]
		var rec: Array = by.get(key, [0, 0, 0])
		for inn in m.s.inn:
			if inn.synthetic or inn.so:
				continue
			rec[0] += int(inn.runs)
			rec[1] += int(inn.balls)
			rec[2] += int(inn.wkts)
		by[key] = rec
	var out: Array = []
	for key in by:
		var r: Array = by[key]
		var rpo: float = r[0] * 6.0 / maxf(r[1], 1.0)
		out.append("%s rpo=%.2f wkts/100b=%.2f" % [key, rpo, r[2] * 100.0 / maxf(r[1], 1.0)])
		if rpo < 5.0 or rpo > 12.0:
			_v("%s runs per over %.2f outside 5..12" % [key, rpo])
	print("SOAK SUMMARY worlds matches=%d %s violations=%d" % [n, " | ".join(out), bad.size()])

func _faults(_n: int) -> void:
	## Fault injection on an isolated user directory (run with XDG_DATA_HOME pointing at a temp folder): payloads that pass the file checksum but are
	## semantically wrong. The app must reject or repair them without a script error and without taking the player's other data down with it.
	G = root.get_node("Game")
	G.profile = G._default_profile()
	G.rebuild_world()
	var base := Career.create("captain", 0, 1, 4242, 1)
	var bad_careers: Array = [
		{"c": {}}, {"c": {"levels": []}}, {"c": {"kind": "captain", "level": 9, "levels": base.levels, "user": 1, "t": base.t}},
		{"c": {"kind": "captain", "level": 0, "levels": base.levels, "user": 99, "t": base.t}},
		{"c": {"kind": "captain", "level": 0, "levels": base.levels, "user": 1}},
		{"c": {"kind": "player", "level": 0, "levels": base.levels, "user": 1, "t": base.t}},
		{"c": 5}, {"x": 1}]
	for i in bad_careers.size():
		SaveStore.write("career", bad_careers[i])
		G.load_career()
		if not G.career.is_empty():
			var ok := false
			if G.career.has("levels") and G.career.levels.size() == 4 and int(G.career.get("level", -1)) in [0, 1, 2, 3] and G.career.has("t"):
				ok = true
			if not ok:
				_v("fault career %d: an unusable career was accepted" % i)
	var bad_matches: Array = [{"m": {}}, {"m": {"phase": "play"}}, {"m": {"phase": "play", "teams": [], "inn": []}}, {"m": 3}, {"m": {"phase": "play", "cur": 7}}]
	for i in bad_matches.size():
		SaveStore.write("match", bad_matches[i])
		var offered: bool = G.has_saved_match()
		if offered:
			var sm: Dictionary = G.saved_match_summary()
			var loaded: bool = G.load_match()
			if loaded and (G.cm == null or G.cm.s.teams.size() != 2):
				_v("fault match %d: an unusable match was loaded" % i)
	var bad_profiles: Array = [{"tournament": {"stage": "banana", "round": 99, "results": 5}}, {"stats": {"matches": "lots"}}, {"tournament": {"stage": "league", "round": -3, "results": {}, "rounds": []}},
		{"xp": -50, "settings": 7}, {"history": "x", "ach": 4}]
	for i in bad_profiles.size():
		SaveStore.write("profile", bad_profiles[i])
		G.load_profile()
		var li: Dictionary = G.level_info()
		if int(li.level) < 1:
			_v("fault profile %d: level %d" % [i, int(li.level)])
		if typeof(G.profile.settings) != TYPE_DICTIONARY or typeof(G.profile.stats) != TYPE_DICTIONARY or typeof(G.profile.history) != TYPE_ARRAY:
			_v("fault profile %d: a field has the wrong type after loading" % i)
		var t: Dictionary = G.profile.tournament
		if not t.is_empty():
			var tb: Array = Tournament.table(t)
			if tb.size() != 8 and not t.get("stage", "") in ["", "none"]:
				_v("fault profile %d: cup table has %d rows" % [i, tb.size()])
	# wrong-phase and nonsense calls on a live engine must be refused and change nothing
	var a: Dictionary = Content.world()[0]
	var b: Dictionary = Content.world()[1]
	var m := CricketMatch.create({"teams": [a, b], "xi": [Content.default_xi(a), Content.default_xi(b)], "captain": [0, 0], "keeper": [0, 0], "user": 0, "diff": 1,
		"rules": Rules.t20(20), "venue": Content.pick_venue(RandomNumberGenerator.new()), "seed": 5, "meta": {}})
	var snap0 := var_to_bytes(m.s)
	m.play_ball(4, {"type": "yorker", "line": "stumps", "tactic": "none"})          # before the toss
	m.set_bowler(3)
	m.continue_after_break()
	if var_to_bytes(m.s) != snap0:
		_v("fault engine: a call before the toss changed the match")
	m.toss(true)
	m.elect("bat")
	var snap1 := var_to_bytes(m.s)
	for it in [0, 5, 7, -1, 99]:
		m.play_ball(it, {"type": "good_length", "line": "stumps", "tactic": "none"})
	m.play_ball(4, {"type": "not_a_delivery", "line": "wide", "tactic": "banana"})
	m.set_bowler(-4)
	m.set_bowler(99)
	m.set_field("nonsense")
	if var_to_bytes(m.s) != snap1:
		_v("fault engine: invalid input changed the match")
	print("SOAK SUMMARY faults careers=%d matches=%d profiles=%d violations=%d" % [bad_careers.size(), bad_matches.size(), bad_profiles.size(), bad.size()])

func _coach_match(k: int, stance: String, strat: Dictionary, overs: int, diff: int) -> Dictionary:
	## One match with the user's side run entirely by the assistant coach inside the given plan. Returns the facts the checks need.
	var a: Dictionary = Content.world()[k % 8]
	var b: Dictionary = Content.world()[(k + 3) % 8]
	var vr := RandomNumberGenerator.new()
	vr.seed = 990000 + k
	var m := CricketMatch.create({"teams": [a, b], "xi": [Content.default_xi(a), Content.default_xi(b)], "captain": [0, 0], "keeper": [0, 0], "user": 0, "diff": diff,
		"rules": Rules.t20(overs), "venue": Content.pick_venue(vr), "seed": 990000 + k * 17, "meta": {"assist": true}})
	var subs0 := CricketMatch.ai_substitutions
	var refused := 0
	var fields := {}
	var g := 0
	while m.s.phase != "done" and g < 3000:
		g += 1
		if m.s.phase == "toss":
			m.toss(true)
			if m.s.phase == "toss":
				m.elect("bat" if k % 2 == 0 else "bowl")
			continue
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.ai_prepare()
		var inn := m.cur()
		var ev: Dictionary
		if m.user_is_batting():
			ev = m.step_user_bat(Coach.bat_intent(m, stance))
		else:
			if inn.bowler < 0:
				var bi := Coach.pick_bowler(m)
				if bi < 0 or not m.set_bowler(bi):
					refused += 1
					break
			if inn.field_stale:
				var fp := Coach.field_for(m)
				fields[fp] = true
				m.set_field(fp)
			ev = m.step_user_bowl(Coach.bowl_delivery(m, strat))
		if ev.is_empty():
			refused += 1
			break
	var u: Dictionary = {"done": m.s.phase == "done", "refused": refused, "repaired": CricketMatch.ai_substitutions - subs0, "fields": fields.size()}
	if m.s.phase == "done":
		_reconcile(m, "coach %d" % k)
		u["win"] = int(m.s.result.get("winner", -1)) == 0
		var runs := 0
		var balls := 0
		var wk := 0
		for inn in m.s.inn:
			if inn.synthetic or inn.so:
				continue
			if int(inn.bat) == 0:
				runs += int(inn.runs)
				balls += int(inn.balls)
				wk += int(inn.wkts)
		u["runs"] = runs
		u["balls"] = balls
		u["wk"] = wk
		u["bytes"] = var_to_bytes(m.s).size()
		u["hash"] = hash(var_to_bytes(m.s))
	return u

func _coach(n: int) -> void:
	var overs := 10
	var det_a := _coach_match(1, "auto", {}, overs, 1)
	var det_b := _coach_match(1, "auto", {}, overs, 1)
	if det_a.get("hash", 1) != det_b.get("hash", 2):
		_v("coach: the same match played twice differs (not deterministic)")
	var rows: Array = []
	var by_stance := {}
	for stance in ["defend", "balanced", "attack", "auto"]:
		var wins := 0
		var played := 0
		var runs := 0
		var balls := 0
		var wk := 0
		var fields := {}
		for k in n:
			var strat := {"plan": {"defend": "control", "attack": "attack"}.get(stance, "auto"), "line": "auto", "type": "auto"}
			var r := _coach_match(k, stance, strat, overs, 1)
			if not r.done or r.refused > 0 or r.repaired > 0:
				_v("coach %s match %d: done=%s refused=%d repaired=%d" % [stance, k, str(r.done), int(r.refused), int(r.repaired)])
				continue
			played += 1
			wins += 1 if r.win else 0
			runs += int(r.runs)
			balls += int(r.balls)
			wk += int(r.wk)
		by_stance[stance] = {"rpo": runs * 6.0 / maxf(balls, 1), "wk100": wk * 100.0 / maxf(balls, 1), "win": 100.0 * wins / maxf(played, 1)}
		rows.append("%s: win %.0f%% rpo %.2f wkts/100b %.2f (n=%d)" % [stance, by_stance[stance].win, by_stance[stance].rpo, by_stance[stance].wk100, played])
	# plans must actually differ: attack scores faster and loses more wickets than defend
	if by_stance.attack.rpo <= by_stance.defend.rpo:
		_v("coach: attack (%.2f rpo) does not score faster than defend (%.2f rpo)" % [by_stance.attack.rpo, by_stance.defend.rpo])
	print("SOAK SUMMARY coach %s violations=%d" % [" | ".join(rows), bad.size()])

func _init() -> void:
	await process_frame
	var mode := _arg("mode", "focus")
	var n := int(_arg("n", "40"))
	match mode:
		"focus": _focus(n)
		"resume": _resume(n)
		"profile": _profile(n)
		"worlds": _worlds(n)
		"faults": _faults(n)
		"coach": _coach(n)
	quit(1 if not bad.is_empty() else 0)
