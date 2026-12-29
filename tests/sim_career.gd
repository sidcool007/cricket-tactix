extends SceneTree
## Long-horizon career simulation. A virtual person plays many careers start to finish with the real engine (quick AI plays the user's matches),
## checking world invariants after every season and reporting how the ladder behaves.
## usage: godot --headless --script tests/sim_career.gd -- kind=captain|player seeds=6 seasons=22 [role=BAT|BOWL|AR|WK] [first=1]
## Output lines: SIMC season rows, SIMC VIOLATION lines (must be none), SIMC SUMMARY.
var violations: Array = []
var injured_in_xi := 0
var injuries_seen := 0
var team_seasons := 0
var rows: Array = []

func _arg(name: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.split("=")[1]
	return d

func _v(msg: String) -> void:
	violations.append(msg)
	print("SIMC VIOLATION ", msg)

func _check_members(c: Dictionary, tag: String) -> void:
	## A player's teams: one per level, at most three, never a club and a league team together, the person's player in exactly those squads, and the hub
	## pointing at the highest of them.
	var mem: Array = c.player.get("mem", [])
	var levels := {}
	for m in mem:
		if levels.has(int(m.level)):
			_v("%s two teams at level %d" % [tag, int(m.level)])
		levels[int(m.level)] = true
		var team: Dictionary = c.levels[int(m.level)][int(m.team_i)]
		var found := false
		for q in team.squad:
			if String(q.id) == Career.ME:
				found = true
		if not found:
			_v("%s a member team (level %d) has no player of his" % [tag, int(m.level)])
	if mem.is_empty() or mem.size() > 3:
		_v("%s %d teams" % [tag, mem.size()])
	if levels.has(0) and levels.has(2):
		_v("%s a club and a league team at once" % tag)
	var copies := 0
	for l in 4:
		for t in c.levels[l]:
			for q in t.squad:
				if String(q.id) == Career.ME:
					copies += 1
	if copies != mem.size():
		_v("%s the person's player is in %d squads but he is with %d teams" % [tag, copies, mem.size()])
	var top := Cal.primary(c)
	if int(c.level) != int(top.level):
		_v("%s the career points at level %d but his highest team is level %d" % [tag, int(c.level), int(top.level)])

func _check_world(c: Dictionary, tag: String) -> void:
	var ids := {}
	var tids := {}
	var me_copies := 0
	for l in 4:
		if c.levels[l].size() != 8:
			_v("%s level %d has %d teams" % [tag, l, c.levels[l].size()])
		for t in c.levels[l]:
			if tids.has(t.id):
				_v("%s duplicate team id %s" % [tag, t.id])
			tids[t.id] = true
			if t.squad.size() != 15:
				_v("%s team %s squad %d" % [tag, t.name, t.squad.size()])
			var xi: Array = Content.default_xi(t)
			var kp := 0
			for j in xi:
				if t.squad[j].role == "WK":
					kp = j
			var err := Content.validate_xi(t, xi, kp)
			if err != "":
				var dbg: Array = []
				for q in t.squad:
					dbg.append("%s/%s/%s/can%s/b%d/o%d/a%d" % [q.role, q.kind, "XI" if xi.has(t.squad.find(q)) else "--", str(Pl.can_bowl(q)), Pl.bowl_ovr(q), Pl.overall(q), int(q.age)])
				_v("%s team %s default XI invalid: %s  %s" % [tag, t.name, err, " ".join(dbg)])
			var fit := 0
			for q in t.squad:
				if Content.is_out(q):
					if typeof(q.inj) != TYPE_DICTIONARY or typeof(q.inj.m) != TYPE_INT or int(q.inj.m) < 1 or int(q.inj.m) > 9:
						_v("%s %s has a malformed injury %s" % [tag, q.id, str(q.inj)])
					if String(q.id) == Career.ME:
						_v("%s the person's own player was injured" % tag)
					if xi.has(t.squad.find(q)) and fit >= 0:
						injured_in_xi += 1
				else:
					fit += 1
			var surn := {}
			var wk := 0
			for p in t.squad:
				if ids.has(p.id) and String(p.id) != Career.ME:
					_v("%s duplicate player id %s" % [tag, p.id])
				ids[p.id] = true
				if String(p.id) == Career.ME:
					me_copies += 1
				surn[Career.surname(String(p.name))] = true
				if p.role == "WK":
					wk += 1
				var age := int(p.age)
				if age < 17 or age > 41:
					_v("%s %s age %d" % [tag, p.id, age])
				for k in p.a:
					var v = p.a[k]
					if typeof(v) != TYPE_INT or v < 0 or v > 100:
						_v("%s %s attribute %s = %s" % [tag, p.id, k, str(v)])
				if int(p.pot) < Pl.overall(p) or int(p.pot) > 100:
					_v("%s %s potential %d below rating %d" % [tag, p.id, int(p.pot), Pl.overall(p)])
				if Pl.can_bowl(p) and Pl.repertoire(p).is_empty():
					_v("%s %s can bowl but has no deliveries" % [tag, p.id])
			if wk < 1:
				_v("%s team %s has no keeper" % [tag, t.name])
			if surn.size() < 13:
				_v("%s team %s has only %d different surnames" % [tag, t.name, surn.size()])
	# levels stay ordered by strength
	var means: Array = []
	for l in 4:
		var m := 0.0
		for t in c.levels[l]:
			m += Career.strength(t) / 8.0
		means.append(m)
	for l in 3:
		if means[l + 1] < means[l] + 1.0:
			_v("%s league strength not ordered: %s" % [tag, str(means)])

func _find_me(c: Dictionary) -> Dictionary:
	for l in 4:
		for t in c.levels[l]:
			for p in t.squad:
				if p.id == Career.ME:
					return p
	return {}

func _init() -> void:
	var kind := _arg("kind", "captain")
	var seeds := int(_arg("seeds", "4"))
	var seasons := int(_arg("seasons", "20"))
	var role := _arg("role", "BAT")
	var first := int(_arg("first", "1"))
	var levels_hist := {0: 0, 1: 0, 2: 0, 3: 0}
	var reached_top: Array = []
	var trophies: Array = []
	var peak_ovr: Array = []
	var retire_age: Array = []
	var t0 := Time.get_ticks_msec()
	var save_kb := 0.0
	for s in seeds:
		var seed_v := 7000 + (first + s) * 131
		var team_i := (first + s) % 8
		var c := Career.create(kind, 0, team_i, seed_v, 1)
		if kind == "player":
			var spec := {"name": "Sim Player %d" % s, "role": role, "hand": "R" if s % 2 == 0 else "L", "kind": ["fast", "medium", "offspin", "legspin", "slow_left"][s % 5]}
			var me := Career.create_player(Career.user_team(c), spec, seed_v)
			Career.place_player(c, 0, team_i, me)
			c["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": spec}
		Cal.ensure_season(c)                      # what Game.start_career does: the first season has its calendar too
		_check_world(c, "s%d start" % s)
		var top_season := -1
		var peak := 0
		for season in seasons:
			if c.phase == "retired":
				break
			levels_hist[int(c.level)] += 1
			Career.sim_season(c)
			var t: Dictionary = c.t
			if t.stage != "done":
				_v("seed %d season %d did not finish (stage %s round %s results %d playoffs %s user %s fixture %s champion %s)" % [s, season + 1, t.stage, str(t.round), t.results.size(), str(t.playoffs), str(t.user), str(Tournament.user_fixture(t)), str(t.champion)])
				break
			var lvl_before := int(c.level)
			team_seasons += 1
			var sm := Career.finish_season(c)
			var wguard := 0
			while bool(sm.get("window_done", false)) and wguard < 6:          # a person with several teams has one league judged after another
				wguard += 1
				sm = Career.finish_season(c)
			var tag := "seed %d season %d" % [s, season + 1]
			_check_world(c, tag)
			if int(c.level) == 3 and top_season < 0:
				top_season = season + 1
			if int(sm.get("rank", 0)) < 1 or int(sm.get("rank", 0)) > 8:
				_v("%s rank %s" % [tag, str(sm.get("rank"))])
			if kind == "captain":
				# the virtual person signs the prospect with the highest potential
				var best := -1
				var bp := -1
				for i in c.prospects.size():
					if int(c.prospects[i].pot) > bp:
						bp = int(c.prospects[i].pot)
						best = i
				if best >= 0 and Career.sign(c, best).is_empty():
					_v("%s signing failed" % tag)
				if c.prospects.size() != 0:
					_v("%s prospects not cleared" % tag)
			else:
				var me := _find_me(c)
				if me.is_empty():
					_v("%s the person's player vanished" % tag)
					break
				peak = maxi(peak, Pl.overall(me))
				c.player["focus"] = {"BAT": "TECHNIQUE", "WK": "TECHNIQUE", "BOWL": "BOWLING", "AR": "POWER"}.get(role, "FITNESS")
				_check_members(c, tag)
			if c.phase == "offseason":
				if Standing.jobless(c):                       # a sacked coach takes the first offer (there is always one)
					if c.offers.is_empty() or Standing.accept(c, 0).is_empty():
						_v("%s sacked and could not take a job" % tag)
						break
				if not Career.start_season(c):
					_v("%s the season could not start" % tag)
					break
			rows.append("SIMC seed=%d season=%d level=%d->%d rank=%d champion=%s%s" % [s, season + 1, lvl_before, int(c.level), int(sm.rank), str(sm.champion), (" ovr=%d age=%d" % [Pl.overall(_find_me(c)), int(_find_me(c).age)]) if kind == "player" and not _find_me(c).is_empty() else ""])
		injuries_seen += int(c.get("note_seq", 0))
		reached_top.append(top_season)
		trophies.append(int(c.trophies))
		peak_ovr.append(peak)
		if kind == "player":
			var me2 := _find_me(c)
			retire_age.append(int(me2.get("age", 0)))
		save_kb = maxf(save_kb, float(var_to_bytes(c).size()) / 1024.0)
		print("SIMC career %d done: seasons=%d level=%d trophies=%d phase=%s" % [s, c.history.size(), int(c.level), int(c.trophies), c.phase])
	for r in rows:
		print(r)
	var total_seasons := 0
	for k in levels_hist:
		total_seasons += int(levels_hist[k])
	if injured_in_xi > 0:
		_v("injured players were picked in a default XI %d times" % injured_in_xi)
	print("SIMC injuries notes per season (user team): %.2f" % (float(injuries_seen) / maxf(float(team_seasons), 1.0)))
	print("SIMC SUMMARY kind=%s role=%s careers=%d seasons_played=%d level_share=%s reached_international_season=%s trophies=%s peak_ovr=%s retire_age=%s max_career_kb=%.0f wall_s=%.0f violations=%d" % [
		kind, role, seeds, total_seasons, str(levels_hist), str(reached_top), str(trophies), str(peak_ovr), str(retire_age), save_kb, (Time.get_ticks_msec() - t0) / 1000.0, violations.size()])
	quit(1 if not violations.is_empty() else 0)
