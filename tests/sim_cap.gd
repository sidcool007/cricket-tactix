extends SceneTree
## Long-horizon simulation of a player's road to the captaincy: reputation, eligibility, the board's offers, expectations to keep the role.
## usage: godot --headless --script tests/sim_cap.gd -- role=BAT|BOWL|AR|WK seeds=8 seasons=24 [first=1] [accept=1]
## Output: SIMC2 rows, SIMC2 VIOLATION lines (must be none), SIMC2 SUMMARY.
var violations: Array = []

func _arg(name: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.split("=")[1]
	return d

func _v(msg: String) -> void:
	violations.append(msg)
	print("SIMC2 VIOLATION ", msg)

func _me(c: Dictionary) -> Dictionary:
	for q in Career.user_team(c).squad:
		if String(q.id) == Career.ME:
			return q
	return {}

func _member_ids(c: Dictionary) -> Dictionary:
	var ids := {}
	for m in Cal.members(c):
		ids[String(m.team)] = true
	return ids

func _check(c: Dictionary, tag: String) -> void:
	var member_ids := _member_ids(c)
	if not Career.valid(c):
		_v("%s career fails Career.valid" % tag)
	var slots := {}
	for cp in c.caps:
		if slots.has(cp.slot):
			_v("%s two captaincies in slot %s" % [tag, cp.slot])
		slots[cp.slot] = true
		if float(cp.conf) < 0.0 or float(cp.conf) > 100.0:
			_v("%s captain confidence %s" % [tag, str(cp.conf)])
		if not member_ids.has(String(cp.team)) and String(c.phase) != "retired":
			_v("%s captain of %s but he is not with that team (his teams: %s)" % [tag, cp.team, str(member_ids.keys())])
		if cp.slot != Standing.captain_slot(int(Standing.team_ref(c, String(cp.team))[0])):
			_v("%s captaincy slot %s does not match the team's league" % [tag, cp.slot])
	if float(c.rep) < 0.0 or float(c.rep) > 100.0:
		_v("%s reputation %s" % [tag, str(c.rep)])
	var off: Dictionary = c.cap_offer
	if not off.is_empty():
		if not member_ids.has(String(off.team)):
			_v("%s captaincy offered for a team he is not in" % tag)
		var me := _me(c)
		if int(me.age) < Standing.CAP_AGE or float(c.rep) < Standing.CAP_REP[int(off.level)]:
			_v("%s offered the captaincy under the standard (age %d rep %.1f)" % [tag, int(me.age), float(c.rep)])
		if Standing.cap_slot_holder(c, String(off.slot)) >= 0:
			_v("%s offered a captaincy for a slot he already holds" % tag)

func _init() -> void:
	var role := _arg("role", "BAT")
	var seeds := int(_arg("seeds", "6"))
	var seasons := int(_arg("seasons", "24"))
	var first := int(_arg("first", "1"))
	var accept := _arg("accept", "1") == "1"
	var t0 := Time.get_ticks_msec()
	var first_cap: Array = []
	var stripped := 0
	var captain_seasons := 0
	var seasons_played := 0
	var offers := 0
	var levels_cap := {0: 0, 1: 0, 2: 0, 3: 0}
	var reps: Array = []
	for s in seeds:
		var seed_v := 11000 + (first + s) * 173
		var team_i := (first + s) % 8
		var c := Career.create("player", 0, team_i, seed_v, 1)
		var spec := {"name": "Cap Sim %d" % s, "role": role, "hand": "R", "kind": ["fast", "medium", "offspin", "legspin", "slow_left"][s % 5]}
		var me := Career.create_player(Career.user_team(c), spec, seed_v)
		Career.place_player(c, 0, team_i, me)
		c["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": spec}
		Cal.ensure_season(c)
		var got := -1
		for season in seasons:
			var tag := "seed %d season %d" % [s, season + 1]
			if String(c.phase) == "retired":
				break
			if String(c.phase) == "offseason":
				if not c.cap_offer.is_empty():
					offers += 1
					if accept:
						if not Standing.accept_cap(c):
							_v("%s accept_cap failed" % tag)
						elif got < 0:
							got = season
				Career.start_season(c)
			Career.sim_season(c)
			var sm := Career.finish_season(c)
			seasons_played += 1
			if Standing.is_captain(c) or sm.has("captain"):
				captain_seasons += 1
				levels_cap[int(sm.level)] += 1
			if sm.has("captain") and bool(sm.captain.stripped):
				stripped += 1
				if int(sm.captain.conf) > Standing.SACK_AT:
					_v("%s stripped with confidence %d" % [tag, int(sm.captain.conf)])
			c.player["focus"] = {"BAT": "TECHNIQUE", "WK": "TECHNIQUE", "BOWL": "BOWLING", "AR": "POWER"}.get(role, "FITNESS")
			_check(c, tag)
		reps.append(roundi(float(c.rep)))
		first_cap.append(got + 1)
		if not Career.valid(c):
			_v("seed %d final career invalid" % s)
		print("SIMC2 career %d: season=%d rep=%.0f level=%d caps=%d hist=%s" % [s, int(c.season), float(c.rep), int(c.level), c.caps.size(), str(c.cap_hist.back() if not c.cap_hist.is_empty() else "")])
	print("SIMC2 SUMMARY role=%s careers=%d seasons=%d offers=%d first_captaincy_season=%s stripped=%d captain_seasons=%d captain_seasons_by_level=%s final_rep=%s wall_s=%.0f violations=%d" % [
		role, seeds, seasons_played, offers, str(first_cap), stripped, captain_seasons, str(levels_cap), str(reps), (Time.get_ticks_msec() - t0) / 1000.0, violations.size()])
	quit(1 if not violations.is_empty() else 0)
