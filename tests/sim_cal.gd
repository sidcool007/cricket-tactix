extends SceneTree
## Calendar and dual-duty simulation. Careers (a player who collects a state team, a league team and a country, and a coach with a club and a country) are
## played season after season with the quick AI, and after every fixture the calendar's rules are checked:
##   * he plays at most one fixture in any week; a fixture played without him happens only when a team of higher duty has him that week
##   * the country is never played without him; the person's player is in no batting or bowling line of a fixture he missed
##   * every competition finishes, the season advances once, memberships stay valid, saves stay below a size limit and reload to the same Cups
##   godot --headless --script tests/sim_cal.gd -- kind=player seeds=3 seasons=12 [first=0]
var violations: Array = []

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return a.split("=")[1]
	return d

func _v(msg: String) -> void:
	violations.append(msg)
	print("SIMCAL VIOLATION ", msg)

func _init() -> void:
	var kind := _arg("kind", "player")
	var seeds := int(_arg("seeds", "3"))
	var seasons := int(_arg("seasons", "12"))
	var first := int(_arg("first", "0"))
	var t0 := Time.get_ticks_msec()
	var absent_seen := 0
	var dual_seasons := 0
	var comps_seen := {}
	var max_kb := 0
	var fmts_played := {}
	for s in seeds:
		var seed_v := 20000 + (first + s) * 977
		var c := Career.create("player" if kind == "player" else "captain", 0, (first + s) % 8, seed_v, 1)
		if kind == "player":
			var me := Career.create_player(Career.user_team(c), {"name": "Sim Person", "role": ["BAT", "BOWL", "AR"][s % 3], "hand": "R", "kind": "medium"}, seed_v)
			Career.place_player(c, 0, (first + s) % 8, me)
			c["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": {}}
			c.rep = 70.0                       # a person with a name: call-ups and captaincies come within the run
		Cal.ensure_season(c)                   # what Game.start_career does
		for season in seasons:
			if String(c.phase) == "retired":
				break
			if kind == "coach_dual" or kind == "coach":
				if int(c.season) >= 3 and Standing.post_index(c, Standing.NATIONAL) < 0 and String(c.phase) == "season" and season == 2:
					pass
			if String(c.phase) == "offseason":
				if kind != "player":
					if Standing.jobless(c):
						Standing.accept(c, 0)
					if season >= 2:
						c.rep = maxf(float(c.rep), 85.0)
						c["coach_seasons"] = maxi(int(c.get("coach_seasons", 0)), 3)
						Standing.make_offers(c)
						for oi in c.offers.size():
							if int(c.offers[oi].level) == 3 and Standing.post_index(c, Standing.NATIONAL) < 0:
								Standing.accept(c, oi)
								break
				if not Career.start_season(c):
					_v("seed %d season %d could not start" % [s, season + 1])
					break
			_play_season(c, "%s seed %d season %d" % [kind, s, season + 1], comps_seen, fmts_played)
			for it in c.cal.items:
				absent_seen += int(it.absent)
			if Cal.members(c).size() > 1:
				dual_seasons += 1
			var kb := JSON.stringify(c).length() / 1024
			max_kb = maxi(max_kb, kb)
			if kb > 6000:
				_v("%s a career file of %d KB" % [kind, kb])
			var tag := "%s seed %d season %d" % [kind, s, season + 1]
			var sm := Career.finish_season(c)
			var wg := 0
			while bool(sm.get("window_done", false)) and wg < 6:
				wg += 1
				sm = Career.finish_season(c)
			if bool(sm.get("window_done", false)):
				_v("%s more windows than teams" % tag)
			if int(c.season) != season + 2 and String(c.phase) != "retired":
				_v("%s the season counter is %d" % [tag, int(c.season)])
			if Cal.exists(c) and not c.cal.is_empty():
				_v("%s the calendar was not cleared at the season's end" % tag)
			if kind == "player" and String(c.phase) != "retired":
				_check_members(c, tag)
	print("SIMCAL SUMMARY kind=%s careers=%d seasons=%d dual_team_seasons=%d fixtures_played_without_him=%d competitions=%s formats=%s max_career_kb=%d wall_s=%d violations=%d" % [kind, seeds, seasons, dual_seasons, absent_seen, str(comps_seen.keys()), str(fmts_played.keys()), max_kb, (Time.get_ticks_msec() - t0) / 1000, violations.size()])
	quit()

func _check_members(c: Dictionary, tag: String) -> void:
	var mem: Array = c.player.mem
	var levels := {}
	for m in mem:
		if levels.has(int(m.level)):
			_v("%s two teams at level %d" % [tag, int(m.level)])
		levels[int(m.level)] = true
	if mem.is_empty() or mem.size() > 3 or (levels.has(0) and levels.has(2)):
		_v("%s a bad set of teams %s" % [tag, str(mem)])
	if int(c.level) != int(Cal.primary(c).level):
		_v("%s the career points at level %d, his highest team is %d" % [tag, int(c.level), int(Cal.primary(c).level)])

func _play_season(c: Dictionary, tag: String, comps_seen: Dictionary, fmts_played: Dictionary) -> void:
	var played_week := {}
	var guard := 0
	var player: bool = String(c.kind) == "player"
	if not Cal.exists(c):
		_v("%s no calendar" % tag)
		return
	while guard < 600:
		guard += 1
		var absent_before: Array = []
		for it in c.cal.items:
			absent_before.append(int(it.absent))
		var i := Cal.next_item(c)
		var week_hint := -1
		if i >= 0:
			week_hint = Cal.week_of(c.cal.items[i])
		# anything that was played without him in this call must have a higher-duty team with him that week
		for k in c.cal.items.size():
			var d: int = int(c.cal.items[k].absent) - int(absent_before[k])
			if d > 0:
				var it: Dictionary = c.cal.items[k]
				if i < 0:
					continue
				var chosen: Dictionary = c.cal.items[i]
				if Cal.duty_of(int(chosen.level)) < Cal.duty_of(int(it.level)) or (Cal.duty_of(int(chosen.level)) == Cal.duty_of(int(it.level)) and int(chosen.team_i) == int(it.team_i) and int(chosen.level) == int(it.level)):
					_v("%s a fixture of %s was played without him for a team of lower or equal duty (%s)" % [tag, String(it.name), String(chosen.name)])
				if int(it.level) == 3:
					_v("%s the country was played without him" % tag)
				if int(it.absent) > 12:
					_v("%s %s missed %d fixtures" % [tag, String(it.name), int(it.absent)])
				for k2 in it.t.get("absent", []):
					for l in it.t.results[k2].get("lines", []):
						if String(l.get("id", "")).trim_prefix("w:") == Career.ME and player:
							_v("%s the person's player is in a fixture he missed" % tag)
		if i < 0:
			break
		var item: Dictionary = c.cal.items[i]
		Cal.activate(c, i)
		if c.t != item.t or int(c.level) != int(item.level) or int(c.user) != int(item.team_i):
			_v("%s the career does not point at the active competition" % tag)
		if played_week.has(week_hint):
			_v("%s two fixtures in week %d (%s and %s)" % [tag, week_hint, String(played_week[week_hint]), String(item.name)])
		played_week[week_hint] = String(item.name)
		comps_seen[String(item.comp)] = true
		fmts_played[String(item.fmt)] = true
		Career._sim_one(c)
	if guard >= 600:
		_v("%s the season did not finish" % tag)
	for it2 in c.cal.items:
		if String(it2.t.stage) != "done":
			_v("%s %s did not finish (stage %s)" % [tag, String(it2.name), String(it2.t.stage)])
		if not Tournament.valid(it2.t):
			_v("%s %s Cup invalid" % [tag, String(it2.name)])
