extends SceneTree
## Long-horizon simulation of the coach's job: boards, fans, squad spirit, offers, sackings, one club and one country at a time.
## A virtual coach plays whole careers with the real engine (the quick AI plays his matches) under a policy and the invariants are checked every season.
## usage: godot --headless --script tests/sim_jobs.gd -- policy=ambitious|loyal|rover seeds=8 seasons=24 [first=1]
## Output: SIMJ rows, SIMJ VIOLATION lines (must be none), SIMJ SUMMARY.
var violations: Array = []

func _arg(name: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.split("=")[1]
	return d

func _v(msg: String) -> void:
	violations.append(msg)
	print("SIMJ VIOLATION ", msg)

func _check(c: Dictionary, tag: String) -> void:
	if not Career.valid(c):
		_v("%s career fails Career.valid" % tag)
	if c.posts.size() > 2:
		_v("%s %d posts" % [tag, c.posts.size()])
	var slots := {}
	var ids := {}
	for p in c.posts:
		var s := Standing.slot_of(int(p.level))
		if slots.has(s):
			_v("%s two posts in slot %s" % [tag, s])
		slots[s] = true
		if ids.has(p.team):
			_v("%s team %s held twice" % [tag, p.team])
		ids[p.team] = true
		var ref := Standing.team_ref(c, String(p.team))
		if ref.is_empty():
			_v("%s post team %s does not exist" % [tag, p.team])
		elif int(ref[0]) != int(p.level):
			_v("%s post level %d but team is in level %d" % [tag, int(p.level), int(ref[0])])
		for k in ["conf", "fans", "spirit"]:
			if float(p[k]) < 0.0 or float(p[k]) > 100.0:
				_v("%s %s %s out of range" % [tag, p.team, k])
	if float(c.rep) < 0.0 or float(c.rep) > 100.0:
		_v("%s reputation %s" % [tag, str(c.rep)])
	if String(c.phase) == "offseason":
		if not c.windows.is_empty():
			_v("%s windows left over in the off-season" % tag)
		if c.posts.is_empty() and c.offers.is_empty():
			_v("%s jobless with no offer: stuck" % tag)
		var seen := {}
		for o in c.offers:
			if ids.has(o.team):
				_v("%s offered a job he already has: %s" % [tag, o.team])
			if seen.has(o.team):
				_v("%s duplicate offer %s" % [tag, o.team])
			seen[o.team] = true
			if int(o.level) == 3 and (float(c.rep) < Standing.REP_REQ[3] or int(c.get("coach_seasons", 0)) < Standing.COUNTRY_MIN_SEASONS or slots.has(Standing.NATIONAL)):
				_v("%s national offer to rep %.1f seasons %d" % [tag, float(c.rep), int(c.get("coach_seasons", 0))])
			if int(o.level) < 3 and float(c.rep) < Standing.REP_REQ[int(o.level)] and not c.posts.is_empty():
				_v("%s offered level %d with reputation %.1f" % [tag, int(o.level), float(c.rep)])
	for l in 4:
		if c.levels[l].size() != 8:
			_v("%s level %d has %d teams" % [tag, l, c.levels[l].size()])
	var tids := {}
	for l2 in 4:
		for t in c.levels[l2]:
			if tids.has(t.id):
				_v("%s duplicate team %s" % [tag, t.id])
			tids[t.id] = true

func _init() -> void:
	var policy := _arg("policy", "ambitious")
	var seeds := int(_arg("seeds", "6"))
	var seasons := int(_arg("seasons", "20"))
	var first := int(_arg("first", "1"))
	var t0 := Time.get_ticks_msec()
	var sacked := 0
	var careers_dual := 0
	var careers_nat := 0
	var first_state: Array = []
	var first_nat: Array = []
	var verdicts := {"exceeded": 0, "met": 0, "missed": 0, "failed": 0}
	var offers_total := 0
	var seasons_played := 0
	var jobless_seasons := 0
	var max_rep := 0.0
	var reps: Array = []
	for s in seeds:
		var seed_v := 9100 + (first + s) * 211
		var c := Career.create("captain", 0, (first + s) % 8, seed_v, 1)
		Cal.ensure_season(c)
		_check(c, "s%d start" % s)
		var got_state := -1
		var got_nat := -1
		var dual := false
		for season in seasons:
			var tag := "seed %d season %d" % [s, season + 1]
			if String(c.phase) == "retired":
				break
			if Standing.jobless(c):
				jobless_seasons += 1
				if c.offers.is_empty():
					_v("%s jobless and no offer" % tag)
					break
				Standing.accept(c, 0)
			if not Career.start_season(c):
				_v("%s could not start a season (posts %d)" % [tag, c.posts.size()])
				break
			if c.posts.size() == 2:
				dual = true
			var sums := Career.sim_whole_season(c)
			seasons_played += 1
			if String(c.phase) != "offseason":
				_v("%s season did not end in the off-season (phase %s, %d summaries)" % [tag, String(c.phase), sums.size()])
				break
			for sm in sums:
				if sm.has("board") and not sm.board.is_empty():
					verdicts[String(sm.board.verdict)] += 1
					if bool(sm.board.sacked):
						sacked += 1
						if int(sm.board.conf) > Standing.SACK_AT:
							_v("%s sacked with confidence %d" % [tag, int(sm.board.conf)])
					elif int(sm.board.conf) <= Standing.SACK_AT:
						_v("%s kept with confidence %d" % [tag, int(sm.board.conf)])
			_check(c, tag)
			max_rep = maxf(max_rep, float(c.rep))
			offers_total += c.offers.size()
			for o in c.offers:
				if int(o.level) >= 1 and got_state < 0:
					got_state = season + 1
				if int(o.level) == 3 and got_nat < 0:
					got_nat = season + 1
			# the virtual coach's decisions
			var dom := Standing.post_index(c, Standing.DOMESTIC)
			var take := -1
			for i in c.offers.size():
				var o: Dictionary = c.offers[i]
				if policy == "loyal":
					if int(o.level) == 3:
						take = i
				elif policy == "rover":
					take = i if (take < 0 or int(o.level) > int(c.offers[take].level)) else take
				else:
					if int(o.level) == 3 or dom < 0 or int(o.level) > int(c.posts[dom].level):
						take = i if (take < 0 or int(o.level) > int(c.offers[take].level)) else take
			if take >= 0:
				var r := Standing.accept(c, take)
				if r.is_empty():
					_v("%s accept failed" % tag)
				_check(c, tag + " after accept")
			if Standing.post_index(c, Standing.NATIONAL) >= 0:
				got_nat = got_nat if got_nat >= 0 else season + 1
		reps.append(roundi(float(c.rep)))
		if dual:
			careers_dual += 1
		if got_nat >= 0:
			careers_nat += 1
		first_state.append(got_state)
		first_nat.append(got_nat)
		if not Career.valid(c):
			_v("seed %d final career invalid" % s)
		var bytes := var_to_bytes(c).size()
		if bytes > 600000:
			_v("seed %d save is %d bytes" % [s, bytes])
		print("SIMJ career %d: season=%d rep=%.0f posts=%d trophies=%d log=%s" % [s, int(c.season), float(c.rep), c.posts.size(), int(c.trophies), str(c.log.back() if not c.log.is_empty() else "")])
	print("SIMJ SUMMARY policy=%s careers=%d seasons=%d sacked=%d jobless_seasons=%d dual_careers=%d national_careers=%d first_state_offer=%s first_national_offer=%s verdicts=%s offers=%d final_rep=%s max_rep=%.0f wall_s=%.0f violations=%d" % [
		policy, seeds, seasons_played, sacked, jobless_seasons, careers_dual, careers_nat, str(first_state), str(first_nat), str(verdicts), offers_total, str(reps), max_rep, (Time.get_ticks_msec() - t0) / 1000.0, violations.size()])
	quit(1 if not violations.is_empty() else 0)
