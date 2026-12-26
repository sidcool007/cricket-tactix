extends SceneTree
## Module-by-module QA checks for the audit (see docs/qa/). Every line printed is a result of an assertion that ran:
##   QA <ID> PASS|FAIL <what> [detail]      and a final "QA SUMMARY n checks, m failed".
## Run with an isolated data dir:  XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/qa_modules.gd [-- section ...]
var results: Array = []
var G

func req(id: String, what: String, cond: bool, detail: String = "") -> void:
	results.append([id, cond, what, detail])

func _initialize() -> void:
	await process_frame
	G = root.get_node_or_null("Game")
	if G == null:
		print("QA FAIL Game autoload not available")
		quit(1)
		return
	var stub := Control.new()
	stub.set_script(load("res://tests/stub_main.gd"))
	G.main = stub
	var only: Array = OS.get_cmdline_user_args()
	for sec in ["cup", "daily", "career", "challenges", "settings", "data", "profile"]:
		if only.is_empty() or only.has(sec):
			G.profile = G._default_profile()
			G.discard_match()
			call("_sec_" + sec)
	var fails := 0
	for r in results:
		if not r[1]:
			fails += 1
		print("QA %s %s %s%s" % [r[0], "PASS" if r[1] else "FAIL", r[2], ("  [" + r[3] + "]") if (r[3] != "" and not r[1]) else ""])
	print("QA SUMMARY %d checks, %d failed" % [results.size(), fails])
	quit(1 if fails > 0 else 0)

func _play_out(m: CricketMatch) -> void:
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "toss":
			m.toss(true)
			if m.s.phase == "toss":
				m.elect("bat")
		elif m.s.phase == "break":
			m.continue_after_break()
		else:
			m.step_quick()

# ================================================================================================== TACTIX CUP
func _sec_cup() -> void:
	var t0 := Tournament.create(0, 1, 77)
	# fixtures: 7 rounds x 4, every pair exactly once, nobody twice in a round
	var pairs := {}
	var twice := false
	for rd in t0.rounds:
		var seen := {}
		for f in rd:
			var k := "%d-%d" % [mini(f[0], f[1]), maxi(f[0], f[1])]
			pairs[k] = int(pairs.get(k, 0)) + 1
			if seen.has(f[0]) or seen.has(f[1]):
				twice = true
			seen[f[0]] = true
			seen[f[1]] = true
	req("Q-CUP-01", "League has 7 rounds of 4; every one of the 28 pairs meets exactly once; nobody plays twice in a round",
		t0.rounds.size() == 7 and pairs.size() == 28 and not twice and pairs.values().all(func(v): return v == 1), "pairs=%d twice=%s" % [pairs.size(), str(twice)])
	# table arithmetic against a hand-worked example
	var t := Tournament.create(0, 1, 5)
	t.results["L:0-1"] = {"a": 0, "b": 1, "winner": 0, "ra_runs": 160, "ra_balls": 120, "rb_runs": 150, "rb_balls": 120}
	t.results["L:2-3"] = {"a": 2, "b": 3, "winner": -1, "ra_runs": 140, "ra_balls": 120, "rb_runs": 140, "rb_balls": 120}
	var tb := Tournament.table(t)
	var by := {}
	for r in tb:
		by[r.team] = r
	req("Q-CUP-02", "Win = 2 points, tie = 1 each, loss = 0; played/won/lost counted",
		by[0].pts == 2 and by[0].w == 1 and by[1].pts == 0 and by[1].l == 1 and by[2].pts == 1 and by[3].pts == 1 and by[2].t == 1 and by[0].p == 1 and by[4].p == 0)
	# NRR = (runs scored / overs faced) - (runs conceded / overs bowled). 160 off 20 overs vs 150 off 20 overs = +0.50
	req("Q-CUP-03", "Net run rate is runs per over scored minus runs per over conceded (hand-worked: 160/20 - 150/20 = +0.50)",
		absf(by[0].nrr - 0.5) < 0.001 and absf(by[1].nrr + 0.5) < 0.001 and absf(by[2].nrr) < 0.001, "team0 nrr=%.4f (expected 0.5000)" % by[0].nrr)
	# all-out innings are charged the full quota of overs (standard NRR rule) and chases use the balls actually faced
	var t2 := Tournament.create(0, 1, 6)
	t2.results["L:0-1"] = {"a": 0, "b": 1, "winner": 1, "ra_runs": 100, "ra_balls": 120, "rb_runs": 101, "rb_balls": 60}
	var r2: Dictionary = {}
	for r in Tournament.table(t2):
		if r.team == 1:
			r2 = r
	req("Q-CUP-04", "NRR for a chase that finishes early uses the balls actually faced (101 off 10 overs = 10.1 rpo against 100 off 20 = 5.0 rpo: +5.10)", absf(r2.nrr - 5.1) < 0.001, "nrr=%.4f" % float(r2.nrr))
	# deterministic ordering when points and NRR are equal: untouched teams 4..7 (0 points, 0 NRR) must come out in index order
	var t3 := Tournament.create(0, 1, 7)
	t3.results["L:0-1"] = {"a": 0, "b": 1, "winner": 0, "ra_runs": 150, "ra_balls": 120, "rb_runs": 140, "rb_balls": 120}
	t3.results["L:2-3"] = {"a": 2, "b": 3, "winner": 2, "ra_runs": 150, "ra_balls": 120, "rb_runs": 140, "rb_balls": 120}
	var order: Array = []
	for r in Tournament.table(t3):
		order.append(r.team)
	req("Q-CUP-05", "Teams level on points and NRR are ordered deterministically by team index (here teams 0,2 tie, then 4,5,6,7 tie, then 1,3 tie)",
		order == [0, 2, 4, 5, 6, 7, 1, 3], str(order))
	# conservation properties over a whole simulated league
	var t4 := Tournament.create(3, 1, 99)
	var teams: Array = Content.world()
	for rd in 7:
		t4.round = rd
		for f in t4.rounds[rd]:
			t4.results[Tournament.key(f[0], f[1], "L")] = Tournament.sim_fixture(t4, f[0], f[1], "L%d" % rd, teams)
	var tab := Tournament.table(t4)
	var W := 0
	var L := 0
	var T := 0
	var P := 0
	var RF := 0
	var RA := 0
	var all7 := true
	for r in tab:
		W += r.w
		L += r.l
		T += r.t
		P += r.pts
		RF += r.rf
		RA += r.ra
		if r.p != 7:
			all7 = false
	var nrr_sum := 0.0
	for r in tab:
		nrr_sum += r.nrr
	req("Q-CUP-06", "Over a full simulated league: everyone played 7; wins = losses; points = 2 x decisive + 2 x ties; runs for = runs against",
		all7 and W == L and P == 2 * W + 2 * (T / 2) and RF == RA, "p7=%s W=%d L=%d T=%d P=%d RF=%d RA=%d" % [str(all7), W, L, T, P, RF, RA])
	req("Q-CUP-07", "Net run rates across the league sum to about zero (every run scored is a run conceded)", absf(nrr_sum) < 0.5, "sum=%.3f" % nrr_sum)
	# forfeits do not distort net run rate
	var t5 := Tournament.create(0, 1, 8)
	G.profile.tournament = t5
	var fcm: CricketMatch = G.new_match_for(0, 1, {"seed": 1, "diff": 1})
	G.cm = fcm
	var real_fx := Tournament.user_fixture(t5)
	var opp_t: int = real_fx[1] if real_fx[0] == 0 else real_fx[0]
	G.cm_ctx = {"mode": "tournament", "a": real_fx[0], "b": real_fx[1], "tag": "L"}
	G.forfeit_tournament_match()
	var rf := {}
	for r in Tournament.table(G.profile.tournament):
		rf[r.team] = r
	rf[1] = rf[opp_t]
	req("Q-CUP-08", "A forfeit is a loss for the forfeiting side (opponent gets 2 points, 1 win) and adds no runs or balls, so net run rates are untouched",
		rf[0].pts == 0 and rf[0].l == 1 and rf[1].pts == 2 and rf[1].w == 1 and rf[0].bf == 0 and rf[1].bf == 0 and rf[0].ba == 0 and rf[0].nrr == 0.0 and rf[1].nrr == 0.0,
		"forfeiter=%s opponent=%s" % [str(rf[0]), str(rf[1])])
	# a whole Cup played through the real Game API, user included
	var champions := {}
	var lifecycle_ok := true
	var detail := ""
	for seed_i in 3:
		var user: int = [0, 5, 7][seed_i]
		G.profile = G._default_profile()
		G.profile.tournament = Tournament.create(user, 1, 400 + seed_i)
		G.discard_match()
		var guard := 0
		var user_matches := 0
		while G.profile.tournament.stage != "done" and guard < 40:
			guard += 1
			var tt: Dictionary = G.profile.tournament
			var fx := Tournament.user_fixture(tt)
			if fx.is_empty():
				lifecycle_ok = false
				detail += " seed%d no fixture at stage %s round %d;" % [seed_i, tt.stage, tt.round]
				break
			G.start_tournament_match({})
			_play_out(G.cm)
			G.complete_match()
			user_matches += 1
		var tt2: Dictionary = G.profile.tournament
		if tt2.stage != "done" or tt2.champion < 0:
			lifecycle_ok = false
			detail += " seed%d did not finish (stage %s)" % [seed_i, tt2.stage]
			continue
		var league := 0
		for k in tt2.results:
			if String(k).begins_with("L"):
				league += 1
		var tab2 := Tournament.table(tt2)
		var top4: Array = [tab2[0].team, tab2[1].team, tab2[2].team, tab2[3].team]
		var semis_ok: bool = tt2.results.has(Tournament.key(top4[0], top4[3], "S1")) and tt2.results.has(Tournament.key(top4[1], top4[2], "S2"))
		var s1w: int = tt2.results[Tournament.key(top4[0], top4[3], "S1")].winner
		var s2w: int = tt2.results[Tournament.key(top4[1], top4[2], "S2")].winner
		var fkey := Tournament.key(s1w, s2w, "F")
		var final_ok: bool = tt2.results.has(fkey) and tt2.results[fkey].winner == tt2.champion
		if league != 28 or not semis_ok or not final_ok or s1w not in [top4[0], top4[3]] or s2w not in [top4[1], top4[2]]:
			lifecycle_ok = false
			detail += " seed%d league=%d semis=%s final=%s;" % [seed_i, league, str(semis_ok), str(final_ok)]
		champions[tt2.champion] = true
	req("Q-CUP-09", "A whole Cup played through the Game API ends in 'done' with a champion: 28 league results, semis are 1v4 and 2v3 of the final table, the final is between the semi winners and decides the champion",
		lifecycle_ok, detail)
	# eliminated user: forfeits all league matches, the Cup must still complete without the user
	G.profile = G._default_profile()
	G.profile.tournament = Tournament.create(2, 1, 555)
	G.discard_match()
	var g2 := 0
	while G.profile.tournament.stage == "league" and g2 < 20:
		g2 += 1
		G.start_tournament_match({})
		G.forfeit_tournament_match()
		G.discard_match()
	var tt3: Dictionary = G.profile.tournament
	req("Q-CUP-10", "A user who forfeits every league match is eliminated and the Cup still completes to a champion (no stuck state)",
		tt3.stage == "done" and tt3.champion >= 0 and tt3.champion != 2, "stage=%s champion=%d round=%d" % [tt3.stage, tt3.champion, tt3.round])
	# progress survives a save and reload of the profile
	G.profile = G._default_profile()
	G.profile.tournament = Tournament.create(1, 2, 31)
	G.start_tournament_match({})
	_play_out(G.cm)
	G.complete_match()
	var before := var_to_bytes(G.profile.tournament)
	G.save_profile()
	G.profile = G._default_profile()
	G.load_profile()
	req("Q-CUP-11", "Cup progress (results, round, stage) is identical after the profile is saved and loaded again", var_to_bytes(G.profile.tournament) == before and G.profile.tournament.round == 1)

func _sec_daily() -> void:
	pass
func _sec_career() -> void:
	pass
func _sec_challenges() -> void:
	pass
func _sec_settings() -> void:
	pass
func _sec_data() -> void:
	pass
func _sec_profile() -> void:
	pass
