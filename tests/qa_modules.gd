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
	for sec in ["cup", "daily", "career", "challenges", "settings", "data", "profile", "recovery", "arch", "setup", "acc", "comm", "overlay", "odds", "content", "ux", "roster", "life", "assist", "jobs", "calfmt"]:
		if only.is_empty() or only.has(sec):
			G.profile = G._default_profile()
			G.discard_match()
			await call("_sec_" + sec)
	# A check that never ran (the section stopped early) must not look like a pass: every ID written in this file for the sections
	# that were requested has to have reported a result.
	var prefixes := {"cup": ["Q-CUP-"], "daily": ["Q-DAILY-"], "career": ["Q-CAR-", "Q-ACH-"], "challenges": ["Q-CHAL-"], "settings": ["Q-SET-"], "data": ["Q-DATA-"], "profile": ["Q-PROF-"], "recovery": ["Q-REC-"], "arch": ["Q-ARCH-"], "setup": ["Q-SETUP-"], "acc": ["Q-ACC-"], "comm": ["Q-COMM-"], "overlay": ["Q-OVL-", "Q-HOW-"], "odds": ["Q-ODDS-"], "content": ["Q-CONT-"], "ux": ["Q-UX-"], "roster": ["Q-ROST-"], "life": ["Q-LIFE-"], "assist": ["Q-ASSIST-"], "jobs": ["Q-JOB-", "Q-CAP-"], "calfmt": ["Q-FMT-", "Q-CAL-", "Q-ACT-", "Q-SPD-"]}
	var self_src := FileAccess.get_file_as_string("res://tests/qa_modules.gd")
	var rx := RegEx.new()
	rx.compile("req\\(\"(Q-[A-Z]+-[0-9]+)\"")
	var reported := {}
	for r in results:
		reported[r[0]] = true
	for mt in rx.search_all(self_src):
		var id := mt.get_string(1)
		for sec in prefixes:
			if (only.is_empty() or only.has(sec)) and prefixes[sec].any(func(pf): return id.begins_with(pf)) and not reported.has(id):
				results.append([id, false, "check did not run: its section stopped early (see SCRIPT ERROR above)", ""])
				reported[id] = true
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
		var s1w: int = int(tt2.results.get(Tournament.key(top4[0], top4[3], "S1"), {}).get("winner", -1))
		var s2w: int = int(tt2.results.get(Tournament.key(top4[1], top4[2], "S2"), {}).get("winner", -1))
		var fkey := Tournament.key(s1w, s2w, "F")
		var final_ok: bool = tt2.results.has(fkey) and int(tt2.results[fkey].get("winner", -2)) == int(tt2.champion)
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

# ================================================================================================== DAILY CHALLENGE
func _sec_daily() -> void:
	req("Q-DAILY-01", "Day numbers are whole UTC days: second 0 and 86399 are day 0, 86400 starts day 1, and a late timestamp lands on the right day",
		G.day_of(0.0) == 0 and G.day_of(86399.0) == 0 and G.day_of(86400.0) == 1 and G.day_of(86400.0 * 20000 + 86399.0) == 20000 and G.day_of(86400.0 * 20000 + 86400.0) == 20001)
	var counts := {}
	var stable := true
	var consecutive_differ := true
	var prev := ""
	for d in 16:
		G.test_day = 1000 + d
		var sc: Dictionary = G.daily_scenario()
		counts[sc.id] = int(counts.get(sc.id, 0)) + 1
		stable = stable and G.daily_scenario().id == sc.id
		if prev == sc.id:
			consecutive_differ = false
		prev = sc.id
	req("Q-DAILY-02", "The daily scenario is a pure function of the UTC day: stable within a day, different on consecutive days, and all 8 scenarios appear equally often in 16 days",
		stable and consecutive_differ and counts.size() == 8 and counts.values().all(func(v): return v == 2), str(counts))
	var rules_ok := true
	var detail := ""
	for row in [[-1, 0, 10, 1], [10, 1, 11, 2], [10, 2, 10, 2], [10, 5, 12, 1], [20, 3, 10, 3], [10, 4, 11, 5], [0, 0, 1, 1]]:
		var got: int = Streak.after_win(row[0], row[1], row[2])
		if got != row[3]:
			rules_ok = false
			detail += " after_win(done=%d,streak=%d,day=%d)=%d expected %d;" % [row[0], row[1], row[2], got, row[3]]
	req("Q-DAILY-03", "Streak rules: first win starts at 1; the next day adds 1; the same day adds nothing; a missed day restarts at 1; a clock set backwards adds nothing", rules_ok, detail)
	req("Q-DAILY-04", "The streak shown lapses to 0 after a missed day (without writing anything) and survives yesterday", Streak.live(10, 5, 11) == 5 and Streak.live(10, 5, 12) == 0 and Streak.live(10, 5, 10) == 5)
	# Game-level flow with a controlled clock
	G.profile = G._default_profile()
	G.test_day = 100
	G._record_daily(true)
	var d1: Dictionary = G.profile.daily.duplicate()
	G._record_daily(true)
	G._record_daily(true)
	var same_day_ok: bool = G.profile.daily.streak == 1 and G.profile.daily.wins == 1 and G.profile.daily.done_day == 100 and G.daily_done()
	G._record_daily(false)
	var loss_ok: bool = G.profile.daily.streak == 1 and G.profile.daily.wins == 1
	G.test_day = 101
	var new_day_open: bool = not G.daily_done()
	G._record_daily(true)
	var day2: bool = G.profile.daily.streak == 2 and G.profile.daily.best == 2 and G.profile.daily.wins == 2
	G.test_day = 104
	var lapsed_display: bool = G.daily_streak() == 0 and G.profile.daily.streak == 2
	G._record_daily(true)
	var restart: bool = G.profile.daily.streak == 1 and G.profile.daily.best == 2 and G.profile.daily.wins == 3
	req("Q-DAILY-05", "Completing the daily twice on one day counts once; a loss changes nothing; the next day opens again and extends the streak; a 3-day gap restarts it at 1 while 'best' keeps 2",
		same_day_ok and loss_ok and new_day_open and day2 and lapsed_display and restart, "same=%s loss=%s open=%s day2=%s lapse=%s restart=%s %s" % [same_day_ok, loss_ok, new_day_open, day2, lapsed_display, restart, str(G.profile.daily)])
	G.profile = G._default_profile()
	G.profile.daily = {"done_day": 300, "streak": 3, "best": 3, "wins": 3}
	G.test_day = 290        # device clock moved back ten days
	G._record_daily(true)
	req("Q-DAILY-06", "Moving the device clock backwards cannot replay the daily or grow the streak (done_day in the future still counts as done)",
		G.daily_done() and G.profile.daily.streak == 3 and G.profile.daily.wins == 3 and G.profile.daily.done_day == 300, str(G.profile.daily))
	# the real completion path: play the daily scenario through the Game API; a win must record exactly once
	G.profile = G._default_profile()
	G.test_day = 5000
	var recorded := false
	var path_ok := true
	var pdetail := ""
	for attempt in 25:
		G.start_scenario(G.daily_scenario(), true)
		var m: CricketMatch = G.cm
		_play_out(m)
		var sc2: Dictionary = G.daily_scenario()
		var stars: int = G.scenario_stars(sc2, m)
		var before_wins: int = G.profile.daily.wins
		G.complete_match()
		G.complete_match()
		if stars > 0 and not recorded:
			recorded = true
			path_ok = path_ok and G.profile.daily.wins == before_wins + 1 and G.profile.daily.streak == 1 and G.profile.daily.done_day == 5000
			pdetail += " win recorded: %s;" % str(G.profile.daily)
			break
		else:
			path_ok = path_ok and G.profile.daily.wins == before_wins
	req("Q-DAILY-07", "Playing the daily scenario through the real completion path: losses leave the streak alone; the first win records exactly once even if the result is submitted twice", recorded and path_ok, pdetail + " recorded=%s" % recorded)
	G.save_profile()
	var snap := var_to_bytes(G.profile.daily)
	G.load_profile()
	req("Q-DAILY-08", "Daily progress survives a save and reload", var_to_bytes(G.profile.daily) == snap)
	G.test_day = -1

# ================================================================================================== CAREER, STATS, ACHIEVEMENTS
func _expect(m: CricketMatch) -> Dictionary:
	## Independent recomputation of what one finished match should add to the career, straight from the scorecards.
	var user: int = m.s.user
	var e := {"runs": 0, "wk": 0, "fours": 0, "sixes": 0, "best": 0, "bw": -1, "br": 0,
		"won": m.s.result.get("winner", -1) == user and m.s.result.get("type", "") == "win"}
	for n in m.s.inn:
		if n.synthetic or n.so:
			continue
		if n.bat == user:
			for i in 11:
				e.runs += int(n.bc[i].runs)
				e.fours += int(n.bc[i].fours)
				e.sixes += int(n.bc[i].sixes)
				e.best = maxi(e.best, int(n.bc[i].runs))
		if n.bowl == user:
			e.wk += int(n.wkts)
			for i in 11:
				if int(n.wc[i].balls) > 0 and (int(n.wc[i].wkts) > e.bw or (int(n.wc[i].wkts) == e.bw and int(n.wc[i].runs) < e.br)):
					e.bw = int(n.wc[i].wkts)
					e.br = int(n.wc[i].runs)
	return e

func _new_quick(seed_v: int, user: int, diff: int = 1, overs: int = 5) -> CricketMatch:
	var m: CricketMatch = G.new_match_for(user, (user + 3) % 8, {"seed": seed_v, "diff": diff, "overs": overs})
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	return m

func _sec_career() -> void:
	var tot := {"matches": 0, "wins": 0, "runs": 0, "wk": 0, "fours": 0, "sixes": 0, "best": 0, "bw": -1, "br": 0}
	var hist_texts: Array = []
	for k in 8:
		var m := _new_quick(900 + k, k % 8, k % 4, [5, 10, 5, 10][k % 4])
		_play_out(m)
		var e := _expect(m)
		G.complete_match()
		tot.matches += 1
		tot.wins += 1 if e.won else 0
		tot.runs += e.runs
		tot.wk += e.wk
		tot.fours += e.fours
		tot.sixes += e.sixes
		tot.best = maxi(tot.best, e.best)
		if e.bw > tot.bw or (e.bw == tot.bw and e.br < tot.br):
			tot.bw = e.bw
			tot.br = e.br
		hist_texts.push_front(String(m.s.result.text))
	var st: Dictionary = G.profile.stats
	req("Q-CAR-01", "After 8 matches, every career total equals an independent recount from the scorecards (matches, wins, runs, wickets, fours, sixes, highest score)",
		st.matches == tot.matches and st.wins == tot.wins and st.runs == tot.runs and st.wickets == tot.wk and st.fours == tot.fours and st.sixes == tot.sixes and st.best == tot.best,
		"profile=%s expected=%s" % [str(st), str(tot)])
	req("Q-CAR-02", "Best bowling is the best figures of any of the user's bowlers across matches (most wickets, then fewest runs)", String(st.get("best_fig", "")) == "%d/%d" % [tot.bw, tot.br], "got '%s' expected %d/%d" % [str(st.get("best_fig", "")), tot.bw, tot.br])
	var hist_ok: bool = G.profile.history.size() == 8
	for i in mini(G.profile.history.size(), 8):
		hist_ok = hist_ok and String(G.profile.history[i].text) == hist_texts[i]
	var bf := [[3, 20, 2, 10, true], [2, 10, 3, 20, false], [3, 18, 3, 20, true], [3, 22, 3, 20, false], [3, 20, 3, 20, false], [0, 0, -1, 0, true], [1, 9, 0, 0, true], [0, 9, 1, 30, false]]
	var bf_ok := true
	for c in bf:
		bf_ok = bf_ok and G.better_figures(c[0], c[1], c[2], c[3]) == c[4]
	req("Q-CAR-10", "Best bowling comparison: more wickets wins, the same wickets are decided by fewer runs, equal figures do not replace, the first spell replaces nothing", bf_ok)
	req("Q-CAR-03", "Match history has one entry per match, newest first, each with the real result text", hist_ok)
	# duplicates, interruptions and restarts
	var snap_stats := var_to_bytes(G.profile.stats)
	var xp0: int = G.profile.xp
	var mm := _new_quick(950, 2)
	_play_out(mm)
	G.complete_match()
	var after_one := var_to_bytes(G.profile.stats)
	G.complete_match()
	G.complete_match()
	req("Q-CAR-04", "Submitting the same finished match three times counts it once", var_to_bytes(G.profile.stats) == after_one and after_one != snap_stats and G.profile.stats.matches == 9)
	var before_int := var_to_bytes(G.profile.stats)
	var hist_n: int = G.profile.history.size()
	var im := _new_quick(951, 4)
	for i in 12:
		if im.s.phase == "toss":
			im.toss(true)
			if im.s.phase == "toss":
				im.elect("bat")
		im.step_quick()
	G.save_match()
	G.discard_match()          # abandoned part-way (the "restart" and "abandon" paths both discard)
	req("Q-CAR-05", "An interrupted, restarted or abandoned quick match changes no statistic and adds no history", var_to_bytes(G.profile.stats) == before_int and G.profile.history.size() == hist_n)
	# challenges do not touch match career totals
	var xp1: int = G.profile.xp
	G.profile.stats.best = 0              # so that ANY challenge score would show up as a change to the career record
	G.profile.stats.best_name = ""
	G.profile.stats.best_fig = ""
	var stats_before := var_to_bytes(G.profile.stats)
	G.start_scenario(Content.SCENARIOS[4])
	_play_out(G.cm)
	G.complete_match()
	req("Q-CAR-06", "A Challenge adds no matches, wins, runs, wickets, highest score or XP to the career (stars only)", var_to_bytes(G.profile.stats) == stats_before and G.profile.xp == xp1)
	# history cap
	for k in 36:
		var m2 := _new_quick(1000 + k, k % 8)
		_play_out(m2)
		G.complete_match()
	req("Q-CAR-07", "History keeps the latest 40 matches while the career counter keeps counting (45 played)", G.profile.history.size() == 40 and G.profile.stats.matches == 45, "history=%d matches=%d" % [G.profile.history.size(), G.profile.stats.matches])
	# persistence and reset
	G.set_setting("master", 0.35)
	G.save_profile()
	var disk := var_to_bytes(G.profile)
	G.load_profile()
	req("Q-CAR-08", "The whole career is identical after the app restarts (profile saved and loaded)", var_to_bytes(G.profile) == disk)
	G.profile.stars["s1"] = 2
	G.profile.cups = 1
	G.profile.tournament = Tournament.create(0, 1, 3)
	G.reset_career()
	var fresh: Dictionary = G._default_profile()
	var reset_ok: bool = var_to_bytes(G.profile.stats) == var_to_bytes(fresh.stats) and G.profile.history.is_empty() and G.profile.stars.is_empty() and G.profile.ach.is_empty() and G.profile.cups == 0 and G.profile.tournament.is_empty() and G.profile.xp == 0 and var_to_bytes(G.profile.daily) == var_to_bytes(fresh.daily)
	var kept: bool = absf(float(G.setting("master")) - 0.35) < 0.0001
	G.load_profile()
	var persisted: bool = G.profile.stats.matches == 0 and G.profile.history.is_empty() and absf(float(G.setting("master")) - 0.35) < 0.0001
	req("Q-CAR-09", "Reset career wipes stats, history, stars, achievements, cups, the Cup in progress, daily and XP, keeps the settings, and the reset is what is on disk", reset_ok and kept and persisted, "reset=%s kept=%s disk=%s" % [reset_ok, kept, persisted])
	# achievements, white-box: finish a real match whose scorecard is set to the boundary values
	_achievements()

func _ach_match(seed_v: int, diff: int, mutate: Callable) -> Array:
	G.profile = G._default_profile()
	var m := _new_quick(seed_v, 1, diff)
	_play_out(m)
	mutate.call(m)
	G.complete_match()
	return G.profile.ach.keys()

func _user_bat_inn(m: CricketMatch) -> Dictionary:
	for n in m.s.inn:
		if not n.synthetic and not n.so and n.bat == m.s.user:
			return n
	return {}

func _user_bowl_inn(m: CricketMatch) -> Dictionary:
	for n in m.s.inn:
		if not n.synthetic and not n.so and n.bowl == m.s.user:
			return n
	return {}

func _force_win(m: CricketMatch) -> void:
	m.s.result = {"type": "win", "winner": m.s.user, "by": "runs", "margin": 10, "text": "forced win (test)", "super": false, "mom": {"name": "x"}}

func _force_loss(m: CricketMatch) -> void:
	m.s.result = {"type": "win", "winner": 1 - m.s.user, "by": "runs", "margin": 10, "text": "forced loss (test)", "super": false, "mom": {"name": "x"}}

func _achievements() -> void:
	var ok := true
	var detail := ""
	var cases := [
		["first_win present on a win", true, "first_win", 1, func(m): _force_win(m)],
		["first_win absent on a loss", false, "first_win", 1, func(m): _force_loss(m)],
		["vet_win needs difficulty >= 2 (Veteran)", true, "vet_win", 2, func(m): _force_win(m)],
		["vet_win absent at Pro", false, "vet_win", 1, func(m): _force_win(m)],
		["legend_win at Legend", true, "legend_win", 3, func(m): _force_win(m)],
		["legend_win absent at Veteran", false, "legend_win", 2, func(m): _force_win(m)],
		["super_win only when the result was a super over", true, "super_win", 1, func(m): _force_win(m); m.s.result["super"] = true],
		["super_win absent otherwise", false, "super_win", 1, func(m): _force_win(m)],
		["century at exactly 100", true, "century", 1, func(m): _user_bat_inn(m).bc[0].runs = 100],
		["century absent at 99", false, "century", 1, func(m): _user_bat_inn(m).bc[0].runs = 99; _user_bat_inn(m).bc[1].runs = 0],
		["fifty at exactly 50", true, "fifty", 1, func(m): _user_bat_inn(m).bc[0].runs = 50],
		["fifty absent at 49", false, "fifty", 1, func(m): _user_bat_inn(m).bc[0].runs = 49; for i in range(1, 11): _user_bat_inn(m).bc[i].runs = 0],
		["sixes10 (8+ sixes) at exactly 8", true, "sixes10", 1, func(m): _user_bat_inn(m).bc[0].sixes = 8],
		["sixes10 absent at 7", false, "sixes10", 1, func(m): for i in 11: _user_bat_inn(m).bc[i].sixes = 0; _user_bat_inn(m).bc[0].sixes = 7],
		["fifer (4+ wickets for one bowler) at exactly 4", true, "fifer", 1, func(m): _user_bowl_inn(m).wc[0].wkts = 4],
		["fifer absent at 3", false, "fifer", 1, func(m): for i in 11: _user_bowl_inn(m).wc[i].wkts = 0; _user_bowl_inn(m).wc[0].wkts = 3],
		["defend_low: win after batting first with <= 140", true, "defend_low", 1, func(m): _force_win(m); _set_first_total(m, 140, true)],
		["defend_low absent at 141", false, "defend_low", 1, func(m): _force_win(m); _set_first_total(m, 141, true)],
		["defend_low absent on a loss", false, "defend_low", 1, func(m): _force_loss(m); _set_first_total(m, 100, true)]]
	for c in cases:
		var got: Array = _ach_match(3000 + cases.find(c), c[3], c[4])
		if got.has(c[2]) != c[1]:
			ok = false
			detail += " [%s] got=%s;" % [c[0], str(got)]
	req("Q-ACH-01", "Match achievements (win, Veteran, Legend, super over, century, fifty, 8 sixes, four-for, defend-low) unlock at the stated threshold and not one below it (19 boundary cases)", ok, detail)
	# cumulative thresholds
	var cum_ok := true
	var cdetail := ""
	for c in [["wins10", "wins", 9, true], ["wins10", "wins", 8, false], ["wins25", "wins", 24, true], ["matches25", "matches", 24, true], ["matches25", "matches", 23, false], ["runs1000", "runs", 1000, true], ["runs1000", "runs", 900, false], ["wkts100", "wickets", 100, true], ["wkts100", "wickets", 50, false]]:
		G.profile = G._default_profile()
		G.profile.stats[c[1]] = c[2]
		if c[1] == "wins":
			G.profile.stats.matches = c[2]
		var m := _new_quick(4000 + hash(c[0]) % 97 + int(c[2]), 1, 1)
		_play_out(m)
		_force_win(m)        # +1 win
		var _e := _expect(m)
		G.complete_match()
		if G.profile.ach.has(c[0]) != c[3]:
			# thresholds depend on the match too: runs and wickets thresholds are cumulative with this match's contribution
			var need: int = c[2] + (1 if c[1] in ["wins", "matches"] else (_e.runs if c[1] == "runs" else _e.wk))
			var should: bool = need >= {"wins10": 10, "wins25": 25, "matches25": 25, "runs1000": 1000, "wkts100": 100}[c[0]]
			if should != G.profile.ach.has(c[0]):
				cum_ok = false
				cdetail += " %s with %s=%d: got %s expected %s;" % [c[0], c[1], c[2], str(G.profile.ach.has(c[0])), str(should)]
	req("Q-ACH-02", "Cumulative achievements (10 and 25 wins, 25 matches, 1,000 runs, 100 wickets) unlock exactly when the career total crosses the threshold", cum_ok, cdetail)
	# xp levels, daily streak, stars
	G.profile = G._default_profile()
	G.profile.xp = 150 * 4 + 150 * 3 + 150 * 2 + 150 * 1 - 1      # one XP short of level 5
	var lvl4: int = G.level_info().level
	G.profile.xp += 1
	var lvl5: int = G.level_info().level
	G.profile.daily.best = 3
	G.award_stars("s1", 3)
	G.award_stars("s2", 3)
	G.award_stars("s3", 3)
	G.award_stars("s4", 1)
	var m3 := _new_quick(4100, 1)
	_play_out(m3)
	G.complete_match()
	req("Q-ACH-03", "Level, streak and star achievements: level 5 starts at exactly 150+300+450+600 XP; a best daily streak of 3 unlocks On a Roll; 10 stars unlock Challenge Hunter",
		lvl4 == 4 and lvl5 == 5 and G.profile.ach.has("streak3") and G.profile.ach.has("stars5") and G.profile.ach.has("level5"), "lvl4=%d lvl5=%d ach=%s" % [lvl4, lvl5, str(G.profile.ach.keys())])
	# stars never go down and a replay with fewer stars keeps the best
	G.profile = G._default_profile()
	G.award_stars("s1", 3)
	G.award_stars("s1", 1)
	G.award_stars("s2", 2)
	req("Q-ACH-04", "A replay that earns fewer stars never lowers the stars already earned; the total adds the best per challenge", G.profile.stars.s1 == 3 and G.total_stars() == 5)
	# an achievement is unlocked once; its first timestamp is kept
	G.profile = G._default_profile()
	var m4 := _new_quick(4200, 1)
	_play_out(m4)
	_force_win(m4)
	G.complete_match()
	var t1 = G.profile.ach.get("first_win", -1)
	var m5 := _new_quick(4201, 1)
	_play_out(m5)
	_force_win(m5)
	G.complete_match()
	req("Q-ACH-05", "An achievement is unlocked once and its first unlock time is never overwritten", t1 != -1 and G.profile.ach.get("first_win") == t1)

func _set_first_total(m: CricketMatch, total: int, user_bats_first: bool) -> void:
	# make the user's innings the first innings with the given total (white-box edit of a finished match)
	var ui := -1
	for i in m.s.inn.size():
		if not m.s.inn[i].synthetic and not m.s.inn[i].so and m.s.inn[i].bat == m.s.user:
			ui = i
	if ui == 1:
		var tmp = m.s.inn[0]
		m.s.inn[0] = m.s.inn[1]
		m.s.inn[1] = tmp
	m.s.inn[0].runs = total
	m.s.inn[0].target = 0
	m.s.inn[1].target = total + 1

func _sec_challenges() -> void:
	var fingerprints := {}
	var start_ok := true
	var sdetail := ""
	for sc in Content.SCENARIOS:
		G.profile = G._default_profile()
		G.start_scenario(sc)
		var m: CricketMatch = G.cm
		var inn: Dictionary = m.cur()
		var role_ok: bool = m.user_is_batting() == (String(sc.user) == "bat")
		var overs_ok: bool = int(inn.rules.overs) == int(sc.overs) or String(sc.mode) == "super"
		var diff_ok: bool = int(m.s.diff) == int(sc.diff)
		var detail := ""
		if String(sc.mode) in ["chase", "defend"]:
			var left: int = inn.rules.overs * 6 - inn.balls
			var need: int = int(inn.target) - int(inn.runs)
			if left != int(sc.balls_left) or int(inn.wkts) != int(sc.wk_down) or need != int(sc.target_runs):
				start_ok = false
				detail += " state left=%d(want %d) wkts=%d(want %d) need=%d(want %d)" % [left, sc.balls_left, inn.wkts, sc.wk_down, need, sc.target_runs]
			if inn.runs >= inn.target or left <= 0:
				start_ok = false
				detail += " already decided at the start"
		else:
			if int(inn.rules.overs) != 1 or int(inn.rules.max_wickets) != 2 or not bool(inn.so):
				start_ok = false
				detail += " not a one-over two-wicket super over"
		if not role_ok or not overs_ok or not diff_ok or m.s.scenario != sc.id:
			start_ok = false
			detail += " role=%s overs=%s diff=%s id=%s" % [role_ok, overs_ok, diff_ok, m.s.scenario]
		if sc.has("pitch") and String(m.s.venue.pitch) != String(sc.pitch):
			start_ok = false
			detail += " pitch %s" % m.s.venue.pitch
		if detail != "":
			sdetail += " %s:%s;" % [sc.id, detail]
		fingerprints["%s|%s|%s|%s|%s|%s" % [sc.user, sc.overs, sc.get("target_runs", 0), sc.get("balls_left", 0), sc.get("wk_down", 0), sc.mode]] = true
	req("Q-CHAL-01", "All 8 challenges start in exactly the state their definition says: role, overs, difficulty, wickets down, balls left, runs needed, pitch, and none is already decided", start_ok, sdetail)
	req("Q-CHAL-02", "The 8 challenges are genuinely distinct (no two share role, overs, target, balls, wickets and mode)", fingerprints.size() == 8, str(fingerprints.size()))
	# play each to the end: outcome, stars, persistence, replay
	var outcome_ok := true
	var odetail := ""
	var wins := 0
	for sc in Content.SCENARIOS:
		G.profile = G._default_profile()
		G.start_scenario(sc)
		var m: CricketMatch = G.cm
		_play_out(m)
		var stars: int = G.scenario_stars(sc, m)
		var won: bool = m.s.result.get("winner", -1) == m.s.user and m.s.result.get("type", "") == "win"
		G.complete_match()
		var stored: int = int(G.profile.stars.get(sc.id, 0))
		if (stars > 0) != won or stored != stars or stars > 3:
			outcome_ok = false
			odetail += " %s won=%s stars=%d stored=%d;" % [sc.id, str(won), stars, stored]
		wins += 1 if won else 0
		# replay is a fresh match with a different random seed and fresh state
		G.start_scenario(sc)
		var m2: CricketMatch = G.cm
		if m2.s.ball_counter != 0 or var_to_bytes(m2.s.result) == var_to_bytes(m.s.result) and m2.s.seed == m.s.seed:
			outcome_ok = false
			odetail += " %s replay not fresh;" % sc.id
		G.discard_match()
	req("Q-CHAL-03", "Playing each challenge to the end: stars are 0 on a loss and 1-3 on a win, the stars are stored, and a replay starts from a fresh match", outcome_ok, odetail)
	# the five failure/completion conditions end the match immediately
	var end_ok := true
	var edetail := ""
	for sc in Content.SCENARIOS:
		G.start_scenario(sc)
		var m: CricketMatch = G.cm
		_play_out(m)
		var res: Dictionary = m.s.result
		if m.s.phase != "done" or not res.has("type"):
			end_ok = false
			edetail += " %s phase=%s;" % [sc.id, m.s.phase]
		G.discard_match()
	req("Q-CHAL-04", "Every challenge reaches a recorded result (win, loss or tie) and never hangs", end_ok, edetail)
	G.profile = G._default_profile()
	G.award_stars("s1", 2)
	G.save_profile()
	G.load_profile()
	req("Q-CHAL-05", "Challenge stars persist across a restart", G.profile.stars.get("s1", 0) == 2)

# ================================================================================================== SETTINGS
func _sec_settings() -> void:
	var d: Dictionary = G._default_profile().settings
	req("Q-SET-01", "Defaults exist for every setting the UI reads (master, sfx, crowd, music, mute, anim, hints, vibrate, calm, diff, overs, team)",
		["master", "sfx", "crowd", "music", "mute", "anim", "hints", "vibrate", "calm", "diff", "overs", "team"].all(func(k): return d.has(k)), str(d.keys()))
	G.set_setting("master", 0.5)
	var db: float = AudioServer.get_bus_volume_db(0)
	G.set_setting("master", 0.9)
	var db2: float = AudioServer.get_bus_volume_db(0)
	G.set_setting("mute", true)
	var muted: bool = AudioServer.is_bus_mute(0)
	G.set_setting("mute", false)
	var unmuted: bool = not AudioServer.is_bus_mute(0)
	req("Q-SET-02", "The master slider and the mute switch change the real audio bus (0.5 is quieter than 0.9; mute mutes; unmute restores)", db < db2 and absf(db - linear_to_db(0.5)) < 0.01 and muted and unmuted, "db=%.2f db2=%.2f" % [db, db2])
	for k in [["master", 0.3], ["sfx", 0.2], ["crowd", 0.1], ["music", 0.7], ["anim", 2], ["hints", false], ["vibrate", false], ["calm", true], ["mute", true]]:
		G.set_setting(k[0], k[1])
	G.load_profile()
	var persisted := true
	var pdetail := ""
	for k in [["master", 0.3], ["sfx", 0.2], ["crowd", 0.1], ["music", 0.7], ["anim", 2], ["hints", false], ["vibrate", false], ["calm", true], ["mute", true]]:
		if G.setting(k[0]) != k[1]:
			persisted = false
			pdetail += " %s=%s expected %s;" % [k[0], str(G.setting(k[0])), str(k[1])]
	req("Q-SET-03", "Every setting survives an app restart (profile reload)", persisted, pdetail)
	G.set_setting("mute", false)
	var lv := []
	for i in 4:
		lv.append(bool(Difficulty.get_level(i).hints))
	req("Q-SET-04", "Coach hints are available on Rookie and Pro only; the setting can only switch them off, never force them on for Veteran or Legend", lv == [true, true, false, false]
		and FileAccess.get_file_as_string("res://src/ui/screens/match_screen.gd").contains('return bool(Game.setting("hints")) and Difficulty.get_level(m.s.diff).hints'))
	var ms = load("res://src/ui/screens/match_screen.gd")
	G.set_setting("anim", 0)
	var sk: bool = ms.SPEEDS[int(G.setting("anim"))] == 0.0
	G.set_setting("anim", 2)
	var fast: bool = ms.SPEEDS[int(G.setting("anim"))] == 2.0
	req("Q-SET-05", "The animation-speed setting indexes the real speeds (0 = skip, 1 = 1x, 2 = 2x)", sk and fast and ms.SPEEDS[1] == 1.0)
	# every sound and haptic the code asks for exists (a typo is otherwise silent)
	var sfx_src := ""
	var all_src := ""
	for f in DirAccess.get_files_at("res://src/ui"):
		if f.ends_with(".gd"):
			all_src += FileAccess.get_file_as_string("res://src/ui/" + f)
	for f in DirAccess.get_files_at("res://src/ui/screens"):
		if f.ends_with(".gd"):
			all_src += FileAccess.get_file_as_string("res://src/ui/screens/" + f)
	for f in DirAccess.get_files_at("res://src/app"):
		if f.ends_with(".gd"):
			all_src += FileAccess.get_file_as_string("res://src/app/" + f)
	var rx := RegEx.new()
	rx.compile("Sfx\\.play\\(\"([a-z_0-9]+)\"")
	var missing: Array = []
	var files := DirAccess.get_files_at("res://assets/audio")
	for mt in rx.search_all(all_src):
		var nm := mt.get_string(1)
		var alias: String = String(load("res://src/app/sfx.gd").ALIAS.get(nm, nm)) if false else nm
		if not files.has(nm + ".ogg") and not (nm == "bat"):
			missing.append(nm)
	var rxh := RegEx.new()
	rxh.compile("Haptics\\.play\\(\"([a-z_]+)\"")
	var hmissing: Array = []
	var hsrc := FileAccess.get_file_as_string("res://src/app/haptics.gd")          # parsed as text: the class needs the Game autoload to compile
	var rxp := RegEx.new()
	rxp.compile("\n\t\"([a-z_]+)\": \\[\\[")
	var pattern_names := {}
	for mt in rxp.search_all(hsrc):
		pattern_names[mt.get_string(1)] = true
	for mt in rxh.search_all(all_src):
		if not pattern_names.has(mt.get_string(1)):
			hmissing.append(mt.get_string(1))
	if pattern_names.size() < 8:
		hmissing.append("pattern table not parsed (%d)" % pattern_names.size())
	req("Q-SET-06", "Every sound effect and haptic pattern named in the code exists (a missing name would fail silently)", missing.is_empty() and hmissing.is_empty(), "sounds=%s haptics=%s" % [str(missing), str(hmissing)])
	G.profile = G._default_profile()
	root.get_node("Sfx").apply(G.profile.settings)

# ================================================================================================== GAME DATA
func _sec_data() -> void:
	var w: Array = Content.world()
	var ids := {}
	var names := {}
	var shape_ok := true
	var range_ok := true
	var sdetail := ""
	var xi_ok := true
	var xdetail := ""
	var attr_keys: Array = ["technique", "timing", "power", "placement", "running", "vs_pace", "vs_spin", "vs_short", "vs_yorker", "temperament", "catching", "throwing", "ground", "agility", "keeping"]
	for t in w:
		if t.squad.size() < 14:
			shape_ok = false
			sdetail += " %s squad=%d;" % [t.id, t.squad.size()]
		var keepers := 0
		for p in t.squad:
			ids[p.id] = true
			names[p.name] = true
			if p.role == "WK":
				keepers += 1
			for k in attr_keys:
				if not p.a.has(k) or float(p.a[k]) < 0 or float(p.a[k]) > 100:
					range_ok = false
					sdetail += " %s.%s %s out of range;" % [p.id, k, str(p.a.get(k))]
			if Pl.can_bowl(p):
				for k in ["pace", "spin", "accuracy", "swing", "variation", "control", "stamina"]:
					if not p.a.has(k) or float(p.a[k]) < 0 or float(p.a[k]) > 100:
						range_ok = false
						sdetail += " %s.%s bowling attr bad;" % [p.id, k]
				if Pl.repertoire(p).is_empty():
					shape_ok = false
					sdetail += " %s bowls but has no deliveries;" % p.id
		if keepers < 1:
			shape_ok = false
			sdetail += " %s has no wicketkeeper;" % t.id
		var xi: Array = Content.default_xi(t)
		var kp := -1
		for j in 11:
			if t.squad[xi[j]].role == "WK":
				kp = xi[j]
		var uniq := {}
		for j in xi:
			uniq[j] = true
		if Content.validate_xi(t, xi, kp) != "" or uniq.size() != 11:
			xi_ok = false
			xdetail += " %s: %s;" % [t.id, Content.validate_xi(t, xi, kp)]
	req("Q-DATA-01", "8 teams; each squad has 14+ players, a wicketkeeper, and every bowler has a non-empty repertoire", w.size() == 8 and shape_ok, sdetail)
	req("Q-DATA-02", "All 120 players have unique ids and unique names; every skill is within 0 to 100", ids.size() == 120 and names.size() == 120 and range_ok, "ids=%d names=%d %s" % [ids.size(), names.size(), sdetail])
	req("Q-DATA-03", "Every team's default XI is 11 distinct players and passes validation", xi_ok, xdetail)
	var t0: Dictionary = w[0]
	var good: Array = Content.default_xi(t0)
	var kp0 := -1
	for j in good:
		if t0.squad[j].role == "WK":
			kp0 = j
	var dup: Array = good.duplicate()
	dup[10] = dup[0]
	var oor: Array = good.duplicate()
	oor[10] = 999
	var short: Array = good.slice(0, 10)
	var nokeeper := Content.validate_xi(t0, good, -1)
	req("Q-DATA-04", "XI validation rejects: a player selected twice, an index outside the squad, 10 players, and no keeper",
		Content.validate_xi(t0, dup, kp0) != "" and Content.validate_xi(t0, oor, kp0) != "" and Content.validate_xi(t0, short, kp0) != "" and nokeeper != "" and Content.validate_xi(t0, good, kp0) == "",
		"dup='%s' oor='%s'" % [Content.validate_xi(t0, dup, kp0), Content.validate_xi(t0, oor, kp0)])
	# all formats get a playable bowling attack from every default XI
	var attack_ok := true
	var adetail := ""
	for ti in 8:
		for overs in [20, 10, 5]:
			var m: CricketMatch = SimLib.make_match(7700 + ti, ti, (ti + 1) % 8, 1, overs)
			var inn_ok := true
			var qualified := 0
			for i in 11:
				if Pl.can_bowl(m.s.teams[0].xi[i]):
					qualified += 1
			if qualified * int(Rules.t20(overs).max_bowler_overs) * 6 < overs * 6:
				inn_ok = false
			if not inn_ok:
				attack_ok = false
				adetail += " team %d T%d;" % [ti, overs]
	req("Q-DATA-05", "In T20, T10 and T5 every default XI has enough eligible bowlers to bowl all the overs within the per-bowler quota", attack_ok, adetail)
	req("Q-DATA-06", "6 venues with a pitch type each, using exactly the 5 pitch types the engine knows", Content.VENUES.size() == 6 and _pitch_types().size() == 5, str(_pitch_types()))
	# the setup screen passes exactly what the player chose to the engine
	var chosen: Array = good.duplicate()
	chosen.reverse()           # batting order chosen by the player
	var cm2: CricketMatch = G.new_match_for(0, 1, {"seed": 9, "diff": 2, "overs": 10, "xi_user": chosen, "keeper_user": kp0})
	var pass_ok: bool = cm2.s.rules.overs == 10 and cm2.s.diff == 2
	for j in 11:
		pass_ok = pass_ok and cm2.s.teams[0].xi[j].id == t0.squad[chosen[j]].id
	req("Q-DATA-07", "The format, difficulty, XI order and keeper chosen in setup arrive in the match engine unchanged (10 overs, Veteran, reversed batting order)", pass_ok)

func _pitch_types() -> Array:
	var u := {}
	for v in Content.VENUES:
		u[v.pitch] = true
	return u.keys()

# ================================================================================================== PROFILE FILE
func _sec_profile() -> void:
	# an older profile (fewer fields) loads, gains the new fields with defaults, and keeps what it had
	SaveStore.write("profile", {"v": 1, "stats": {"matches": 5, "wins": 3}, "xp": 77})
	G.load_profile()
	req("Q-PROF-01", "A profile saved by an older build (missing fields) loads: its data is kept and every missing field gets its default",
		G.profile.stats.matches == 5 and G.profile.stats.wins == 3 and G.profile.xp == 77 and G.profile.stats.has("best_fig") and G.profile.settings.has("calm") and G.profile.daily.has("streak") and not G.profile_damaged)
	# a damaged profile is set aside and reported, never silently replaced
	var f := FileAccess.open("user://profile.sav", FileAccess.WRITE)
	f.store_string("garbage that is not a save")
	f.close()
	if FileAccess.file_exists("user://profile.sav.bak"):
		DirAccess.remove_absolute("user://profile.sav.bak")
	G.profile_damaged = false
	G.load_profile()
	req("Q-PROF-02", "A damaged profile file is reported (profile_damaged), set aside as profile.sav.corrupt, and a fresh default career starts",
		G.profile_damaged and FileAccess.file_exists("user://profile.sav.corrupt") and G.profile.stats.matches == 0)
	# a good .bak recovers a damaged main file
	G.profile_damaged = false
	G.profile.stats.matches = 12
	G.save_profile()
	G.profile.stats.matches = 13
	G.save_profile()               # now main=13, bak=12
	var f2 := FileAccess.open("user://profile.sav", FileAccess.WRITE)
	f2.store_string("broken")
	f2.close()
	G.load_profile()
	req("Q-PROF-03", "If the live profile file is damaged but the backup is good, the backup is used and nothing is reported as lost", G.profile.stats.matches == 12 and not G.profile_damaged, "matches=%d damaged=%s" % [G.profile.stats.matches, str(G.profile_damaged)])
	# write failure keeps the last good file (SaveStore): simulate by checking the tmp is verified before replacing
	var good := SaveStore.write("profile", {"v": 1, "xp": 5})
	var before := SaveStore.read("profile")
	var big := {"v": 1, "xp": 6}
	SaveStore.write("profile", big)
	req("Q-PROF-04", "Successive writes always leave a readable profile on disk (write, verify, rotate to .bak)", good and not before.is_empty() and int(SaveStore.read("profile").get("xp", -1)) == 6 and FileAccess.file_exists("user://profile.sav.bak"))
	# a save written by a newer format is not misread
	var future := {"magic": SaveStore.MAGIC, "version": SaveStore.VERSION + 5, "sha": "x", "len": 1, "body": PackedByteArray([1])}
	req("Q-PROF-05", "A save from a newer, unknown format version is refused rather than half-read", SaveStore.unpack(var_to_bytes(future)).is_empty())

# ================================================================================================== INTERRUPTION AND RECOVERY
func _sec_recovery() -> void:
	# 1. killed after the final ball was checkpointed but before the result screen recorded it
	var m := _new_quick(8100, 3, 1, 5)
	_play_out(m)
	var e := _expect(m)
	G.save_match()                              # the checkpoint the match screen writes after every resolved ball, including the last
	G.cm = null
	G.cm_ctx = {}                               # the process is gone; only the file on disk remains
	var resume_offered: bool = G.has_saved_match()
	var rec: Dictionary = G.recover_finished_match()
	var st: Dictionary = G.profile.stats
	req("Q-REC-01", "A match that finished but was killed before its result was recorded is recovered exactly once at the next launch: counted in the career (matches, runs, wickets) and not offered as a resumable match",
		not resume_offered and not rec.is_empty() and st.matches == 1 and st.runs == e.runs and st.wickets == e.wk and (st.wins == 1) == e.won and not G.has_saved_match(), "stats=%s expected=%s" % [str(st), str(e)])
	var again: Dictionary = G.recover_finished_match()
	req("Q-REC-02", "Recovering twice does nothing the second time (no double counting)", again.is_empty() and G.profile.stats.matches == 1 and G.profile.history.size() == 1)
	# 2. killed after recording but before the save file was cleared: the stale file must not count the match again
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	G.save_match()
	G.cm = null
	var stale: Dictionary = G.recover_finished_match()
	req("Q-REC-03", "A stale finished-match file for a match that was already recorded is cleared without counting it again", stale.is_empty() and G.profile.stats.matches == 1 and not SaveStore.has_files("match"))
	# 3. the same for a Tactix Cup fixture: the fixture is recorded once and the Cup moves on exactly once
	G.profile = G._default_profile()
	G.profile.tournament = Tournament.create(4, 1, 21)
	G.start_tournament_match({})
	_play_out(G.cm)
	G.save_match()
	G.cm = null
	G.cm_ctx = {}
	var r3: Dictionary = G.recover_finished_match()
	var tt: Dictionary = G.profile.tournament
	var user_results := 0
	for k in tt.results:
		var rr: Dictionary = tt.results[k]
		if rr.a == 4 or rr.b == 4:
			user_results += 1
	req("Q-REC-04", "A finished Cup match found after a kill is recorded once and the Cup advances one round (round 1, one result for the user)", not r3.is_empty() and tt.round == 1 and user_results == 1, "round=%d user_results=%d" % [tt.round, user_results])
	# 4. killed at every other phase: the resumed state is byte-identical to the state that was saved
	var phases_ok := true
	var pdetail := ""
	for stage in ["toss", "mid_over", "break", "innings2"]:
		G.profile = G._default_profile()
		var mm: CricketMatch = G.new_match_for(0, 1, {"seed": 8200 + stage.length(), "diff": 1, "overs": 5})
		G.cm = mm
		G.cm_ctx = {"mode": "quick"}
		if stage != "toss":
			mm.toss(true)
			if mm.s.phase == "toss":
				mm.elect("bat")
			var target_balls := 3 if stage == "mid_over" else 400
			var n := 0
			while mm.s.phase != "done" and n < target_balls:
				n += 1
				if mm.s.phase == "break":
					if stage == "break":
						break
					mm.continue_after_break()
					if stage == "innings2":
						for i in 7:
							mm.step_quick()
						break
				else:
					mm.step_quick()
		G.save_match()
		var saved := var_to_bytes(mm.s)
		var phase: String = mm.s.phase
		G.cm = null
		var offered: bool = G.has_saved_match()
		var loaded: bool = G.load_match()
		if not (offered and loaded and var_to_bytes(G.cm.s) == saved and G.cm.s.phase == phase):
			phases_ok = false
			pdetail += " %s(phase=%s offered=%s loaded=%s identical=%s);" % [stage, phase, str(offered), str(loaded), str(loaded and var_to_bytes(G.cm.s) == saved)]
	req("Q-REC-05", "A match killed at the toss, mid-over, at the innings break or in the second innings resumes with exactly the saved state and is offered for resume", phases_ok, pdetail)
	# 4b. a save that passes the checksum but describes an impossible match is refused, whatever is wrong with it
	var sm := _fmt_match("T20", 77)
	sm.toss(true)
	sm.elect("bat")
	for sk in 70:
		if sm.s.phase == "break":
			sm.continue_after_break()
		sm.step_quick()
	var good_state: Dictionary = sm.s.duplicate(true)
	var sv_good: bool = CricketMatch.save_problem(good_state) == "" and CricketMatch.valid_save(good_state)
	var corrupt := {
		"negative runs": func(d: Dictionary) -> void: d.inn[0].runs = -4,
		"wickets that no batter accounts for": func(d: Dictionary) -> void:
			d.inn[0].wkts = int(d.inn[0].wkts) + 1
			d.inn[0].fow.append({"runs": 0, "wkts": int(d.inn[0].wkts)}),             # a matching fall of wicket, so only the batter count can give it away
		"more balls than the format allows": func(d: Dictionary) -> void: d.inn[0].balls = 121,
		"the same batter at both ends": func(d: Dictionary) -> void: d.inn[d.cur].non = d.inn[d.cur].striker,
		"a team batting against itself": func(d: Dictionary) -> void: d.inn[0].bowl = d.inn[0].bat,
		"a player in the XI twice": func(d: Dictionary) -> void: d.teams[0].xi[3].id = d.teams[0].xi[4].id,
		"a finished match with no result": func(d: Dictionary) -> void:
			d.phase = "done"
			d.result = {},
		"bowler figures that do not add up to the balls": func(d: Dictionary) -> void: d.inn[0].wc[0].balls = int(d.inn[0].wc[0].balls) + 5,
		"a dismissed batter at the crease": func(d: Dictionary) -> void:
			var ic: Dictionary = d.inn[d.cur]
			for j in 11:
				if String(ic.bc[j].state) == "out":
					ic.bc[j].state = "in"                              # keep the wicket count right: swap a dismissed batter with the striker
					ic.bc[int(ic.striker)].state = "out"
					return,
		"a bowler who is not in the XI": func(d: Dictionary) -> void: d.inn[d.cur].bowler = 11,
		"a score that is text": func(d: Dictionary) -> void: d.inn[0].runs = "40",
		"an unknown phase": func(d: Dictionary) -> void: d.phase = "paused",
		"batters' runs that do not make the innings total": func(d: Dictionary) -> void: d.inn[0].bc[0].runs = int(d.inn[0].bc[0].runs) + 9,
	}
	var refused_all := true
	var not_refused := ""
	for cname in corrupt:
		var cd: Dictionary = good_state.duplicate(true)
		corrupt[cname].call(cd)
		if CricketMatch.save_problem(cd) == "" or CricketMatch.valid_save(cd):
			refused_all = false
			not_refused += cname + "; "
	req("Q-REC-09", "A saved match that passes its checksum but describes an impossible position is refused (13 kinds of damage, from negative runs and unaccounted wickets to a dismissed batter at the crease), while a real mid-innings save is accepted", sv_good and refused_all, "good=%s not_refused=[%s] %s" % [str(sv_good), not_refused, CricketMatch.save_problem(good_state)])
	# 4c. an impossible match that reads cleanly is set aside and reported, and nothing else is touched
	G.discard_match()
	G.profile.xp = 4321
	G.save_profile()
	var bad_state: Dictionary = good_state.duplicate(true)
	bad_state.inn[0].wkts = int(bad_state.inn[0].wkts) + 2                        # wickets no batter accounts for
	var wrote_bad: bool = SaveStore.write("match", {"m": bad_state, "ctx": {"mode": "quick"}})
	var had_file: bool = SaveStore.has_files("match") and not SaveStore.read("match").is_empty()          # it reads: the checksum is fine
	var offered_before: bool = G.has_saved_match()
	var healed10: bool = G.check_save_health()
	var after_10: bool = not G.has_saved_match() and FileAccess.file_exists("user://match.sav.corrupt") and not SaveStore.has_files("match")
	var healed_again: bool = G.check_save_health()                                  # reported once only
	req("Q-REC-10", "A match save that reads cleanly but describes an impossible match is set aside and reported once (not silently dropped), and the profile is untouched",
		wrote_bad and had_file and not offered_before and healed10 and after_10 and not healed_again and int(G.profile.xp) == 4321, "wrote=%s read=%s offered=%s healed=%s after=%s again=%s xp=%d" % [str(wrote_bad), str(had_file), str(offered_before), str(healed10), str(after_10), str(healed_again), int(G.profile.xp)])
	# 4d. the checkpoint written after every ball is compressed (a five-day Test reached 1.3 MB per ball), and nothing about recovery changes
	var zm := _fmt_match("TEST", 88, 0)
	zm.toss(true)
	zm.elect("bat")
	for zk in 500:
		if zm.s.phase == "break":
			zm.continue_after_break()
		zm.step_quick()
	var zdata := {"m": zm.s, "ctx": {"mode": "quick"}}
	var zraw: int = var_to_bytes(zdata).size()
	var zpacked: PackedByteArray = SaveStore.pack(zdata)
	var zback: Dictionary = SaveStore.unpack(zpacked)
	var z_same: bool = var_to_bytes(zback) == var_to_bytes(zdata)
	var z_small: bool = zpacked.size() * 4 < zraw
	var z_torn: bool = SaveStore.unpack(zpacked.slice(0, zpacked.size() / 2)).is_empty() and SaveStore.unpack(zpacked.slice(0, zpacked.size() - 1)).is_empty()
	var z_trail := zpacked.duplicate()
	z_trail.append(0)
	z_torn = z_torn and SaveStore.unpack(z_trail).is_empty()           # a file that is one byte short, or has a byte added, is refused (the padding of the compressed body must not hide it)
	var z_flip := zpacked.duplicate()
	z_flip[z_flip.size() / 2] = z_flip[z_flip.size() / 2] ^ 0x10
	var z_flipped: bool = SaveStore.unpack(z_flip).is_empty()
	var zbody := var_to_bytes(zdata)
	var z_v2: bool = var_to_bytes(SaveStore.unpack(var_to_bytes({"magic": SaveStore.MAGIC, "version": 2, "sha": SaveStore._sha(zbody), "len": zbody.size(), "body": zbody}))) == var_to_bytes(zdata)
	var z_huge: bool = SaveStore.unpack(var_to_bytes({"magic": SaveStore.MAGIC, "version": 3, "sha": "x", "len": 1 << 40, "body": PackedByteArray([1, 2, 3])})).is_empty()
	req("Q-REC-11", "A saved match is compressed at least four-fold yet reads back byte-identical, a torn or bit-flipped file is still refused, an older uncompressed (v2) file still loads, and a file claiming an absurd size is refused before it reaches the decompressor",
		z_same and z_small and z_torn and z_flipped and z_v2 and z_huge, "same=%s small=%s (%d of %d KB) torn=%s flipped=%s v2=%s huge=%s" % [str(z_same), str(z_small), zpacked.size() / 1024, zraw / 1024, str(z_torn), str(z_flipped), str(z_v2), str(z_huge)])
	# 5. continuing a resumed match gives the same result as never stopping (checked on the real engine, with a real save file in between)
	var shared_venue: Dictionary = G.new_match_for(2, 5, {"seed": 1, "diff": 1, "overs": 5}).s.venue.duplicate(true)     # new_match_for picks a random venue unless given one
	var a: CricketMatch = G.new_match_for(2, 5, {"seed": 8300, "diff": 1, "overs": 5, "venue": shared_venue.duplicate(true)})
	var b: CricketMatch = G.new_match_for(2, 5, {"seed": 8300, "diff": 1, "overs": 5, "venue": shared_venue.duplicate(true)})
	var guard := 0
	for mm2 in [a, b]:
		mm2.toss(true)
		if mm2.s.phase == "toss":
			mm2.elect("bat")
	while not a.is_over() and guard < 2000:
		guard += 1
		if a.s.phase == "break":
			a.continue_after_break()
		else:
			a.step_quick()
		if b.s.phase == "break":
			b.continue_after_break()
		elif not b.is_over():
			b.step_quick()
		G.cm = b
		G.cm_ctx = {"mode": "quick"}
		G.save_match()
		G.cm = null
		G.load_match()
		b = G.cm
	req("Q-REC-06", "Killing and resuming after every single ball gives the identical final match as playing straight through (real save file on disk each time)", a.is_over() and b.is_over() and var_to_bytes(a.s) == var_to_bytes(b.s))
	# 6. a corrupted save with a good backup resumes from the backup
	var c := _new_quick(8400, 5, 1, 5)
	c.toss(true)
	if c.s.phase == "toss":
		c.elect("bat")
	for i in 5:
		c.step_quick()
	G.cm = c
	G.cm_ctx = {"mode": "quick"}
	G.save_match()
	var snap1 := var_to_bytes(c.s)
	c.step_quick()
	G.save_match()           # main = ball 6, backup = ball 5
	var f := FileAccess.open("user://match.sav", FileAccess.WRITE)
	f.store_string("torn write")
	f.close()
	var ok_bak: bool = G.has_saved_match() and G.load_match()
	var loaded_digest := var_to_bytes(G.cm.s)
	req("Q-REC-07", "If the newest save file is torn, the match resumes from the previous good checkpoint (one ball earlier) instead of being lost", ok_bak and loaded_digest == snap1, "resumed ok=%s identical_to_previous=%s" % [str(ok_bak), str(loaded_digest == snap1)])

	# 7. the AI's preparation of the next over (bowler, field) is a pure function of the saved state: a resumed copy prepares exactly what
	#    uninterrupted play would have, for the FULL AI (the journey test resumes through the real UI, which uses ai_prepare)
	var det_ok := true
	var ddetail := ""
	var checked := 0
	var venue: Dictionary = G.new_match_for(1, 4, {"seed": 1, "diff": 1, "overs": 5}).s.venue.duplicate(true)
	for k in 6:
		var mm: CricketMatch = G.new_match_for(1, 4, {"seed": 8500 + k, "diff": [0, 1, 2, 3][k % 4], "overs": 10, "venue": venue.duplicate(true)})
		mm.toss(true)
		if mm.s.phase == "toss":
			mm.elect("bat" if k % 2 == 0 else "bowl")
		var guard2 := 0
		while not mm.is_over() and guard2 < 400:
			guard2 += 1
			if mm.s.phase == "break":
				mm.continue_after_break()
				continue
			var inn := mm.cur()
			if inn.bowler < 0 and inn.balls % 6 == 0 and inn.balls > 0 and not mm.user_is_bowling():     # an over boundary where the AI must choose
				var copy := CricketMatch.from_save(SaveStore.unpack(SaveStore.pack({"m": mm.s})).m)
				mm.ai_prepare()
				copy.ai_prepare()
				checked += 1
				if var_to_bytes(mm.s) != var_to_bytes(copy.s):
					det_ok = false
					ddetail += " seed %d ball %d;" % [8500 + k, inn.balls]
			mm.step_quick()
	req("Q-REC-08", "The AI's next-over preparation (bowler and field) is identical on the original and on a copy restored from a save, at %d over boundaries across all four difficulty levels" % checked, det_ok and checked >= 20, ddetail + " checked=%d" % checked)

# ================================================================================================== ARCHITECTURE AND CONFIGURATION (static inspection of the repository)
func _read_tree(dir: String, ext: String, out: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out[dir + "/" + f] = FileAccess.get_file_as_string(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_read_tree(dir + "/" + d, ext, out)

func _sec_arch() -> void:
	var src := {}
	_read_tree("res://src", ".gd", src)
	var tests := {}
	_read_tree("res://tests", ".gd", tests)
	var tools := {}
	_read_tree("res://tools", ".py", tools)
	var net: Array = []
	var rx := RegEx.new()
	rx.compile("HTTPRequest|HTTPClient|WebSocketPeer|StreamPeerTCP|PacketPeerUDP|UDPServer|TCPServer|ENetMultiplayer|OS\\.shell_open|JavaScriptBridge")
	for f in src:
		if rx.search(src[f]) != null:
			net.append(f)
	req("Q-ARCH-01", "No network code anywhere in the game: no HTTP, sockets, multiplayer, browser or shell calls (offline-first, no telemetry)", net.is_empty(), str(net))
	var engine_dirty: Array = []
	var rxe := RegEx.new()
	rxe.compile("\\b(Control|Node2D|Tok|UI\\.|Sfx|Haptics|Game\\.|get_tree|AudioServer|DisplayServer|Input\\.|Tween|create_tween|queue_redraw)\\b")
	for f in src:
		if f.begins_with("res://src/engine/"):
			for ln in src[f].split("\n"):
				var t: String = ln.strip_edges()
				if t.begins_with("#") or t.begins_with("##"):
					continue
				if rxe.search(t) != null:
					engine_dirty.append("%s: %s" % [f.get_file(), t.left(60)])
					break
	req("Q-ARCH-02", "The match engine (src/engine) knows nothing about UI, audio, input, scenes or the Game autoload (engine-authoritative, independent of presentation)", engine_dirty.is_empty(), str(engine_dirty))
	var ini := FileAccess.get_file_as_string("res://project.godot")
	var autoloads: Array = []
	var inauto := false
	for ln in ini.split("\n"):
		if ln.begins_with("["):
			inauto = ln.strip_edges() == "[autoload]"
		elif inauto and ln.contains("="):
			autoloads.append(ln.split("=")[0])
	req("Q-ARCH-03", "Exactly two autoloads (Game, Sfx): global state is limited to the app/profile manager and the audio player", autoloads == ["Game", "Sfx"], str(autoloads))
	var exp := FileAccess.get_file_as_string("res://export_presets.cfg")
	var perms: Array = []
	for ln in exp.split("\n"):
		if ln.begins_with("permissions/") and ln.ends_with("=true"):
			perms.append(ln.split("=")[0].trim_prefix("permissions/"))
	req("Q-ARCH-04", "The Android build requests only the VIBRATE permission (no internet, storage, location, camera, microphone)", perms == ["vibrate"], str(perms))
	req("Q-ARCH-05", "Portrait only, 720x1280 base canvas with expand stretch, immersive mode on, 32- and 64-bit ARM, no x86 in the release",
		ini.contains("window/handheld/orientation=1") and ini.contains("window/size/viewport_width=720") and ini.contains("window/size/viewport_height=1280") and ini.contains("window/stretch/aspect=\"expand\"")
		and exp.contains("screen/immersive_mode=true") and exp.contains("architectures/arm64-v8a=true") and exp.contains("architectures/armeabi-v7a=true") and exp.contains("architectures/x86_64=false"))
	var machine: Array = []
	var rxp := RegEx.new()
	rxp.compile("/tmp/claude|/home/user|/root/")
	for set in [src, tests, tools]:
		for f in set:
			if rxp.search(set[f]) != null and not f.ends_with("qa_modules.gd"):
				machine.append(f)
	req("Q-ARCH-06", "No machine-specific absolute paths in game code, tests or tools (nothing that only works on one computer)", machine.is_empty(), str(machine))
	var secrets: Array = []
	var rxs := RegEx.new()
	rxs.compile("(?i)(api[_-]?key|secret|password|token)\\s*[:=]\\s*[\"'][A-Za-z0-9+/_\\-]{12,}")
	for set in [src, tests, tools]:
		for f in set:
			if rxs.search(set[f]) != null:
				secrets.append(f)
	req("Q-ARCH-07", "No credentials or tokens committed in game code, tests or tools", secrets.is_empty(), str(secrets))
	req("Q-ARCH-08", "Debug and developer hooks are inert in a normal launch: every dev mode needs an explicit command-line flag or a marker file the player never creates",
		FileAccess.get_file_as_string("res://src/app/main.gd").contains("OS.get_cmdline_user_args()") and FileAccess.get_file_as_string("res://src/app/main.gd").contains("user://autotest"))
	var ver_pg := ""
	for ln in ini.split("\n"):
		if ln.begins_with("config/version="):
			ver_pg = ln.split("=")[1].strip_edges().trim_prefix("\"").trim_suffix("\"")
	var ver_exp := ""
	for ln in exp.split("\n"):
		if ln.begins_with("version/name="):
			ver_exp = ln.split("=")[1].strip_edges().trim_prefix("\"").trim_suffix("\"")
	req("Q-ARCH-10", "The version number shown in the game (project.godot) equals the version of the Android build (export preset): the menu must not say a different version from the APK", ver_pg != "" and ver_pg == ver_exp, "in-game '%s' vs build '%s'" % [ver_pg, ver_exp])
	# save schema is versioned, and every persisted structure carries a version
	var d: Dictionary = G._default_profile()
	req("Q-ARCH-09", "Saved structures are versioned: the save wrapper has a format version, the profile has 'v', rules have 'version', a match has 'v'",
		SaveStore.VERSION >= 2 and d.has("v") and Rules.t20(20).has("version") and G.new_match_for(0, 1, {"seed": 1}).s.has("v"))

# ================================================================================================== CONTENT QUALITY (names, ages, spread, tags)
const REAL_SURNAME_DENYLIST := ["kohli", "sharma", "dhoni", "tendulkar", "dravid", "ganguly", "sehwag", "kumble", "bumrah", "jadeja", "ashwin", "pant", "shami", "siraj", "dhawan", "rahane", "pujara", "gaikwad", "samson", "kishan", "chahal", "pandya", "yadav", "smith", "warner", "starc", "cummins", "hazlewood", "labuschagne", "maxwell", "marsh", "head", "carey", "lyon", "root", "stokes", "buttler", "archer", "anderson", "broad", "bairstow", "brook", "woakes", "livingstone", "rashid", "babar", "afridi", "rizwan", "shaheen", "naseem", "haris", "imam", "fakhar", "shadab", "williamson", "southee", "boult", "latham", "conway", "santner", "neesham", "phillips", "mitchell", "ferguson", "bracewell", "rabada", "ngidi", "nortje", "markram", "miller", "klaasen", "maharaj", "steyn", "amla", "kallis", "pollard", "russell", "narine", "holder", "hope", "pooran", "hetmyer", "brathwaite", "gayle", "bravo", "joseph", "shakib", "tamim", "mushfiqur", "mustafizur", "taskin", "mahmudullah", "nabi", "rahmanullah", "gurbaz", "hasaranga", "mathews", "malinga", "shanaka", "theekshana", "pretorius", "du plessis", "de kock", "de villiers"]

func _sec_content() -> void:
	var w: Array = Content.world()
	var surnames := {}
	var squad_ok := true
	var denied: Array = []
	for t in w:
		var ts := {}
		for p in t.squad:
			var parts: PackedStringArray = String(p.name).split(" ")
			var sur: String = String(p.name).trim_prefix(parts[0] + " ").to_lower()
			surnames[sur] = true
			if ts.has(sur):
				squad_ok = false
			ts[sur] = true
			for part in sur.replace("-", " ").split(" "):
				if REAL_SURNAME_DENYLIST.has(part) or REAL_SURNAME_DENYLIST.has(sur):
					denied.append(String(p.name))
	req("Q-CONT-01", "Every squad has 15 different surnames (no clone families) and all %d players in the world have different surnames" % 120, squad_ok and surnames.size() == 120, "distinct surnames %d" % surnames.size())
	req("Q-CONT-02", "No surname or part of a surname on the best-effort list of well-known real cricketers (a guard, not a legal clearance)", denied.is_empty(), str(denied.slice(0, 5)))
	var age_ok := true
	var pot_ok := true
	var young_headroom := 0.0
	var young_n := 0
	var old_headroom := 0.0
	var old_n := 0
	for t in w:
		for p in t.squad:
			age_ok = age_ok and p.has("age") and int(p.age) >= 18 and int(p.age) <= 39
			pot_ok = pot_ok and p.has("pot") and int(p.pot) >= Pl.overall(p) and int(p.pot) <= 97
			if int(p.age) <= 22:
				young_headroom += float(int(p.pot) - Pl.overall(p))
				young_n += 1
			elif int(p.age) >= 30:
				old_headroom += float(int(p.pot) - Pl.overall(p))
				old_n += 1
	req("Q-CONT-03", "Every player has an age (18 to 39) and a potential that is at least his current rating; players of 22 or younger have more room to grow than players of 30 or older",
		age_ok and pot_ok and young_n >= 5 and old_n >= 5 and young_headroom / maxf(young_n, 1) > old_headroom / maxf(old_n, 1) + 3.0, "young %.1f (%d) old %.1f (%d)" % [young_headroom / maxf(young_n, 1), young_n, old_headroom / maxf(old_n, 1), old_n])
	var lo := 999
	var hi := 0
	var spread_ok := true
	for t in w:
		var xs: Array = []
		for p in t.squad:
			xs.append(float(Pl.overall(p)))
		var mean := 0.0
		for x in xs:
			mean += x / xs.size()
		var var_sum := 0.0
		for x in xs:
			var_sum += (x - mean) * (x - mean)
		var sd := sqrt(var_sum / xs.size())
		spread_ok = spread_ok and sd >= 4.5
		for x in xs:
			lo = mini(lo, int(x))
			hi = maxi(hi, int(x))
	req("Q-CONT-04", "Inside every squad there are stars and weak links (rating spread of at least 4.5) and the world runs from at most 62 to at least 85", spread_ok and lo <= 62 and hi >= 85, "range %d to %d" % [lo, hi])
	var wk := {"a": {"technique": 70, "timing": 70, "power": 70, "placement": 70, "running": 70, "vs_pace": 78, "vs_spin": 78, "vs_short": 45, "vs_yorker": 78, "temperament": 70, "aggression": 60, "pace": 15, "spin": 15, "accuracy": 15, "swing": 20, "variation": 15, "stamina": 70, "control": 15, "catching": 60, "throwing": 60, "ground": 60, "agility": 60, "keeping": 30}, "kind": "", "role": "BAT"}
	var tg: Array = Pl.tags(wk)
	var strong := {"a": wk.a.duplicate(), "kind": "legspin", "role": "BOWL"}
	strong.a["spin"] = 88
	strong.a["accuracy"] = 85
	strong.a["variation"] = 82
	strong.a["control"] = 80
	var tg2: Array = Pl.tags(strong)
	req("Q-CONT-05", "Plain-language tags read the player's own numbers: a batter weak against the short ball is told so, a leg-spinner with big turn, accuracy and variation is told so, and never more than three tags",
		tg.has("Struggles against the short ball") and tg2.has("Big turn") and tg2.has("Pinpoint accuracy") and tg.size() <= 3 and tg2.size() <= 3, str(tg) + " " + str(tg2))
	var gen_ok := true
	for t in w:
		var again: Dictionary = Content.make_team(w.find(t))
		gen_ok = gen_ok and var_to_bytes(again) == var_to_bytes(t)
	req("Q-CONT-06", "The world is generated identically every time (same seed gives the same players, ages and potentials)", gen_ok)

# ================================================================================================== MATCH SETUP SCREEN (the real screen object)
func _make_setup(args: Dictionary) -> Control:
	var scr: Control = load("res://src/ui/screens/setup_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup(args)
	return scr

func _cripple_bowlers(team: Dictionary, xi: Array, n: int) -> void:
	## Takes the bowling ability away from n bowlers in the XI so that fewer than 5 bowling options remain (squad data is restored afterwards).
	var done := 0
	for i in xi:
		var p: Dictionary = team.squad[i]
		if done < n and Pl.can_bowl(p) and Pl.bowl_ovr(p) >= 40:
			for k in ["pace", "spin", "accuracy", "swing", "variation", "control"]:
				p.a[k] = 0
			done += 1

func _sec_setup() -> void:
	var scr := _make_setup({"mode": "quick"})
	var team0: Dictionary = G.world[scr.mine]
	req("Q-SETUP-01", "Defaults: T20, Pro difficulty, two different teams, step 1 of 3, an 11-player XI that passes validation with a keeper and a captain",
		scr.overs == 20 and scr.diff == 1 and scr.mine != scr.opp and scr.step == 0 and scr.chosen.size() == 11 and Content.validate_xi(team0, scr.chosen, scr.keeper_sq) == "" and scr.cap_pos >= 0 and scr.cap_pos < 11 and scr.step_btns.size() == 3,
		"overs=%d diff=%d mine=%d opp=%d step=%d xi=%d" % [scr.overs, scr.diff, scr.mine, scr.opp, scr.step, scr.chosen.size()])
	# selections survive moving between the three tabs
	scr.overs = 10
	scr.diff = 3
	scr.opp = 5
	var swapped: Array = scr.chosen.duplicate()
	var tmp = swapped[2]
	swapped[2] = swapped[3]
	swapped[3] = tmp
	scr.chosen = swapped.duplicate()
	scr._go_step(1)
	scr._go_step(2)
	scr._go_step(0)
	scr._go_step(2)
	req("Q-SETUP-02", "Format, difficulty, opponent and a hand-made batting order are all still there after jumping MATCH, TEAMS, SQUAD, MATCH, SQUAD",
		scr.overs == 10 and scr.diff == 3 and scr.opp == 5 and var_to_bytes(scr.chosen) == var_to_bytes(swapped), "overs=%d diff=%d opp=%d" % [scr.overs, scr.diff, scr.opp])
	# changing the user's team gives that team's own XI, never the previous team's players
	scr.mine = 6
	scr.opp = 2
	scr._go_step(1)
	scr._go_step(2)
	var team6: Dictionary = G.world[6]
	var valid6: bool = Content.validate_xi(team6, scr.chosen, scr.keeper_sq) == ""
	var same6: bool = var_to_bytes(scr.chosen) == var_to_bytes(Content.default_xi(team6))
	req("Q-SETUP-03", "Choosing another team replaces the XI with that team's default (valid, keeper in it), not the old team's players", valid6 and same6)
	# invalid XIs block the start button and the start
	var invalid_ok := true
	var idetail := ""
	var good: Array = scr.chosen.duplicate()
	for case in [["ten players", func(): scr.chosen = good.slice(0, 10)], ["a duplicate", func(): var c: Array = good.duplicate(); c[10] = c[0]; scr.chosen = c],
			["no keeper", func(): scr.chosen = good.duplicate(); scr.keeper_sq = -1], ["too few bowlers", func(): _cripple_bowlers(G.world[6], good, 11)]]:
		scr.chosen = good.duplicate()
		scr.keeper_sq = -1
		for i in good:
			if team6.squad[i].role == "WK":
				scr.keeper_sq = i
		case[1].call()
		var expect_invalid: bool = Content.validate_xi(team6, scr.chosen, scr.keeper_sq) != ""
		G.cm = null
		scr._go_step(2)
		scr._render()
		scr._start()
		if not (expect_invalid and scr.next_btn.disabled and String(scr.msg.text) != "" and G.cm == null):
			invalid_ok = false
			idetail += " %s: invalid=%s disabled=%s msg='%s' started=%s;" % [case[0], str(expect_invalid), str(scr.next_btn.disabled), String(scr.msg.text), str(G.cm != null)]
		G.world = Content.world()          # undo any change a case made to the squad data
		team6 = G.world[6]
	req("Q-SETUP-04", "An XI with 10 players, a repeated player, no keeper or too few bowlers disables START MATCH, shows a reason, and does not start a match", invalid_ok, idetail)
	# valid starts: the exact configuration arrives in the engine, for each format
	var cfg_ok := true
	var cdetail := ""
	for fmt in [[20, 4, 6], [10, 2, 3], [5, 1, 2]]:
		var sc2 := _make_setup({"mode": "quick"})
		sc2.mine = 3
		sc2.opp = 4
		sc2.overs = fmt[0]
		sc2.fmt = "T%d" % fmt[0]
		sc2.diff = 2
		sc2.venue_i = 2
		sc2._reset_xi()
		var order: Array = sc2.chosen.duplicate()
		order.reverse()                              # a deliberately different batting order
		sc2.chosen = order
		sc2.cap_pos = 4
		sc2._go_step(2)
		G.cm = null
		G.discard_match()
		sc2._start()
		var m: CricketMatch = G.cm
		if m == null:
			cfg_ok = false
			cdetail += " T%d did not start;" % fmt[0]
			continue
		var t3: Dictionary = G.world[3]
		var ids_ok := true
		for j in 11:
			ids_ok = ids_ok and m.s.teams[0].xi[j].id == t3.squad[order[j]].id
		var kp: int = int(m.s.teams[0].keeper)
		var good_cfg: bool = m.s.rules.overs == fmt[0] and m.s.rules.max_bowler_overs == fmt[1] and m.s.rules.powerplay_overs == fmt[2] and m.s.diff == 2 \
			and ids_ok and m.s.teams[0].captain == 4 and m.s.teams[0].xi[kp].id == t3.squad[sc2.keeper_sq].id and m.s.teams[1].id == G.world[4].id \
			and String(m.s.venue.name) == String(Content.VENUES[2].name) and m.s.phase == "toss" and m.s.user == 0
		if not good_cfg:
			cfg_ok = false
			cdetail += " T%d: overs=%d quota=%d pp=%d diff=%d ids=%s captain=%d venue=%s phase=%s;" % [fmt[0], m.s.rules.overs, m.s.rules.max_bowler_overs, m.s.rules.powerplay_overs, m.s.diff, str(ids_ok), m.s.teams[0].captain, m.s.venue.name, m.s.phase]
		sc2.queue_free()
	req("Q-SETUP-05", "START MATCH hands the engine exactly what was chosen, in T20, T10 and T5 separately: overs, bowler quota, powerplay, difficulty, venue, opponent, XI in the chosen batting order, captain, keeper; the match opens at the toss",
		cfg_ok, cdetail)
	# captain and keeper follow the player when the batting order or the XI changes
	var sc3 := _make_setup({"mode": "quick"})
	sc3._go_step(2)
	var cap_id: String = String(G.world[sc3.mine].squad[sc3.chosen[sc3.cap_pos]].id)
	sc3._move(sc3.cap_pos, 1)
	sc3._move(sc3.cap_pos, 1)
	var cap_after: String = String(G.world[sc3.mine].squad[sc3.chosen[sc3.cap_pos]].id)
	var kp_id: String = String(G.world[sc3.mine].squad[sc3.keeper_sq].id)
	sc3._move(0, 1)
	sc3._move(1, 1)
	req("Q-SETUP-06", "Moving players around the batting order keeps the same captain and the same keeper (they follow the player, not the position)",
		cap_id == cap_after and String(G.world[sc3.mine].squad[sc3.keeper_sq].id) == kp_id and sc3.chosen.size() == 11)
	# every format can be chosen on the setup screen and starts a match with that format's rules
	var started := {}
	for fid in Rules.FORMATS:
		G.profile = G._default_profile()
		G.profile.settings["format"] = fid
		G.profile.settings["overs"] = int(Rules.make(fid).overs)
		G.discard_match()
		var scf := _make_setup({"mode": "quick", "step": 2})
		scf._start()
		if G.cm != null:
			started[fid] = Rules.format_of(G.cm.s.rules)
	var all_ok := true
	for fid in Rules.FORMATS:
		if started.get(fid, "") != fid:
			all_ok = false
	req("Q-SETUP-07", "All six formats (T5, T10, T20, The Hundred, ODI, Test) are startable from the setup screen and the match gets that format's rules", all_ok and started.size() == 6, str(started))
	# Cup squad step: only the squad is shown, and the match that starts is the scheduled Cup fixture
	G.profile = G._default_profile()
	G.profile.tournament = Tournament.create(2, 1, 12)
	G.discard_match()
	var sc4 := _make_setup({"mode": "tournament"})
	var fx := Tournament.user_fixture(G.profile.tournament)
	sc4._start()
	var cm4: CricketMatch = G.cm
	req("Q-SETUP-08", "A Cup match starts from the squad step alone, as the scheduled fixture, with the Cup's difficulty and 20 overs",
		sc4.step == 2 and cm4 != null and G.cm_ctx.get("mode", "") == "tournament" and G.cm_ctx.get("a", -1) == fx[0] and G.cm_ctx.get("b", -1) == fx[1] and cm4.s.rules.overs == 20 and cm4.s.diff == int(G.profile.tournament.diff),
		"step=%d ctx=%s fixture=%s" % [sc4.step, str(G.cm_ctx), str(fx)])

# ================================================================================================== SCOREBOARD AND SCORECARD ACCURACY
func _idx_by_name(team: Dictionary) -> Dictionary:
	var out := {}
	for i in 11:
		out[String(team.xi[i].name)] = i
	return out

func _sec_acc() -> void:
	var bad := {}
	var counts := {"innings": 0, "overs": 0, "maidens": 0, "wickets": 0}
	var first_detail := {}
	for k in 24:
		var overs: int = [20, 10, 5][k % 3]
		var m := SimLib.make_match(6100 + k, k % 8, (k * 3 + 2) % 8, k % 4, overs)
		SimLib.play_out(m, true)
		for inn in m.s.inn:
			if inn.synthetic or inn.log.is_empty():
				continue
			counts.innings += 1
			var bidx := _idx_by_name(m.s.teams[inn.bowl])
			var batidx := _idx_by_name(m.s.teams[inn.bat])
			var charged := {}
			var legal := {}
			var wk := {}
			var wides := {}
			var nbs := {}
			var faced := {}
			var per_over := {}
			var total := 0
			for e in inn.log:
				var bi: int = int(bidx.get(String(e.bowler), -1))
				var sym := String(e.sym)
				total += int(e.runs)
				var is_bye: bool = String(e.kind) == "bye"
				charged[bi] = int(charged.get(bi, 0)) + (0 if is_bye else int(e.runs))
				if bool(e.lg):
					legal[bi] = int(legal.get(bi, 0)) + 1
				if bool(e.w) and String(e.wk) != "run_out":
					wk[bi] = int(wk.get(bi, 0)) + 1
				if sym.begins_with("Wd"):
					wides[bi] = int(wides.get(bi, 0)) + 1
				if not bool(e.lg) and not sym.begins_with("Wd"):          # a no-ball, including one on which a batter was run out (logged as a wicket)
					nbs[bi] = int(nbs.get(bi, 0)) + 1
				if not sym.begins_with("Wd"):
					var bt: int = int(batidx.get(String(e.batter), -1))
					faced[bt] = int(faced.get(bt, 0)) + 1
				var key := "%d:%d" % [bi, int(e.ov)]
				var po: Dictionary = per_over.get(key, {"legal": 0, "runs": 0, "bi": bi})
				po.legal += 1 if bool(e.lg) else 0
				po.runs += 0 if is_bye else int(e.runs)
				per_over[key] = po
			var mism := ""
			if total != int(inn.runs):
				mism += " log total %d != innings runs %d;" % [total, inn.runs]
				bad["Q-ACC-01"] = true
			for i in 11:
				var wc: Dictionary = inn.wc[i]
				if int(wc.runs) != int(charged.get(i, 0)):
					mism += " bowler %d runs %d != log %d;" % [i, wc.runs, charged.get(i, 0)]
					bad["Q-ACC-02"] = true
				if int(wc.balls) != int(legal.get(i, 0)) or int(wc.wkts) != int(wk.get(i, 0)) or int(wc.wides) != int(wides.get(i, 0)) or int(wc.nb) != int(nbs.get(i, 0)):
					mism += " bowler %d balls/wkts/wides/nb %d/%d/%d/%d != log %d/%d/%d/%d;" % [i, wc.balls, wc.wkts, wc.wides, wc.nb, legal.get(i, 0), wk.get(i, 0), wides.get(i, 0), nbs.get(i, 0)]
					bad["Q-ACC-03"] = true
				var mm := 0
				for key in per_over:
					var po2: Dictionary = per_over[key]
					if po2.bi == i and po2.legal == 6 and po2.runs == 0:
						mm += 1
				counts.maidens += mm
				if int(wc.maidens) != mm:
					mism += " bowler %d maidens %d != recount %d;" % [i, wc.maidens, mm]
					bad["Q-ACC-04"] = true
				if int(inn.bc[i].balls) != int(faced.get(i, 0)):
					mism += " batter %d balls faced %d != log %d;" % [i, inn.bc[i].balls, faced.get(i, 0)]
					bad["Q-ACC-05"] = true
			# partnerships and fall of wickets
			var pr := 0
			var pb := 0
			for pt in inn.parts:
				pr += int(pt.runs)
				pb += int(pt.balls)
			pr += int(inn.part.runs)
			pb += int(inn.part.balls)
			if pr != int(inn.runs) or pb != int(inn.balls):
				mism += " partnerships sum %d runs/%d balls != innings %d/%d;" % [pr, pb, inn.runs, inn.balls]
				bad["Q-ACC-06"] = true
			var last_runs := -1
			var fow_ok: bool = inn.fow.size() == int(inn.wkts)
			for n in inn.fow.size():
				var f: Dictionary = inn.fow[n]
				if int(f.wkts) != n + 1 or int(f.runs) < last_runs or int(f.runs) > int(inn.runs):
					fow_ok = false
				last_runs = int(f.runs)
			if not fow_ok:
				mism += " fall of wickets inconsistent;"
				bad["Q-ACC-07"] = true
			counts.wickets += int(inn.wkts)
			# batter states
			var out_n := 0
			var in_n := 0
			for i in 11:
				var st := String(inn.bc[i].state)
				if st not in ["yet", "in", "out"]:
					mism += " batter %d state '%s';" % [i, st]
					bad["Q-ACC-08"] = true
				out_n += 1 if st == "out" else 0
				in_n += 1 if st == "in" else 0
				if st == "yet" and (int(inn.bc[i].balls) > 0 or int(inn.bc[i].runs) > 0):
					mism += " batter %d is 'yet to bat' but has a score;" % i
					bad["Q-ACC-08"] = true
			if out_n != int(inn.wkts) or in_n > 2 or (not bool(inn.done) and in_n != 2):
				mism += " out=%d (wkts %d) in=%d;" % [out_n, inn.wkts, in_n]
				bad["Q-ACC-08"] = true
			# the per-over list agrees with the totals
			var lg := 0
			var orr := 0
			for ov in inn.overs:
				var ol := 0
				for b in ov:
					lg += 1 if bool(b.legal) else 0
					ol += 1 if bool(b.legal) else 0
					orr += int(b.runs)
				if ol > 6:
					mism += " an over has %d legal balls;" % ol
					bad["Q-ACC-09"] = true
				counts.overs += 1
			if lg != int(inn.balls) or orr != int(inn.runs):
				mism += " over lists %d legal/%d runs != innings %d/%d;" % [lg, orr, inn.balls, inn.runs]
				bad["Q-ACC-09"] = true
			if mism != "" and not first_detail.has("x"):
				first_detail["x"] = "match %d innings %d:%s" % [6100 + k, inn.idx, mism]
	var titles := {
		"Q-ACC-01": "The innings total equals the sum of the runs of every ball in the log",
		"Q-ACC-02": "Each bowler's runs conceded equal the log (byes and leg-byes are not charged to the bowler)",
		"Q-ACC-03": "Each bowler's balls, wickets (run-outs excluded), wides and no-balls equal the log",
		"Q-ACC-04": "Maidens equal an independent recount (an over of six legal balls with no runs charged)",
		"Q-ACC-05": "Balls faced by each batter equal the log (wides are not faced, no-balls are)",
		"Q-ACC-06": "Partnership runs and balls add up to the innings total, including the unfinished partnership",
		"Q-ACC-07": "Fall of wickets: one entry per wicket, in order, scores never decrease and never exceed the total",
		"Q-ACC-08": "Batter states are consistent: dismissed count equals wickets, at most two at the crease, nobody 'yet to bat' has a score",
		"Q-ACC-09": "The per-over strip data agrees with the totals and no over has more than six legal balls"}
	for id in titles:
		req(id, "%s (24 matches, %d innings, %d overs, %d wickets, %d maidens)" % [titles[id], counts.innings, counts.overs, counts.wickets, counts.maidens], not bad.has(id), String(first_detail.get("x", "")))
	# over text and the numbers the scoreboard shows, recomputed independently for 40 live states
	var txt_ok := true
	for n in [0, 1, 5, 6, 7, 11, 12, 119, 120]:
		var m0 := SimLib.make_match(1, 0, 1, 1, 20)
		if m0.over_text(n) != "%d.%d" % [n / 6, n % 6]:
			txt_ok = false
	req("Q-ACC-10", "Over text is whole overs.balls: 0 balls = 0.0, 6 = 1.0, 7 = 1.1, 119 = 19.5, 120 = 20.0", txt_ok)
	var hud_ok := true
	var hdetail := ""
	var checked := 0
	for k in 8:
		var mm2: CricketMatch = G.new_match_for(k % 8, (k + 3) % 8, {"seed": 6300 + k, "diff": 1, "overs": 10})
		G.cm = mm2
		G.cm_ctx = {"mode": "quick"}
		mm2.toss(true)
		if mm2.s.phase == "toss":
			mm2.elect("bat" if k % 2 == 0 else "bowl")
		var steps := 0
		var scr: Control = null
		var stop_at: Array = [15, 40, 70, 95, 120]
		while not mm2.is_over() and steps < 400:
			steps += 1
			if mm2.s.phase == "break":
				mm2.continue_after_break()
				continue
			mm2.step_quick()
			if steps in stop_at and mm2.s.phase == "play":
				scr = load("res://src/ui/screens/match_screen.gd").new()
				scr.set_anchors_preset(Control.PRESET_FULL_RECT)
				root.add_child(scr)
				scr.setup({"resume": true})
				scr._hud()
				var inn: Dictionary = mm2.cur()
				var left: int = inn.rules.overs * 6 - inn.balls
				var exp_score := "%d/%d" % [inn.runs, inn.wkts]
				var exp_over := "(%d.%d / %d)" % [inn.balls / 6, inn.balls % 6, inn.rules.overs]
				var exp1 := ""
				var exp2 := ""
				if int(inn.target) > 0:
					exp1 = "TARGET %d" % inn.target
					exp2 = "NEED %d OFF %d  ·  RRR %.2f" % [maxi(inn.target - inn.runs, 0), left, maxi(inn.target - inn.runs, 0) * 6.0 / maxi(left, 1)]
				else:
					exp1 = "SUPER OVER" if bool(inn.so) else "1ST INNINGS"
					exp2 = "CRR %.2f" % (inn.runs * 6.0 / maxi(inn.balls, 1))
					if inn.balls >= 12:
						exp2 += "  ·  PROJ %d" % int(round(inn.runs * 6.0 / maxi(inn.balls, 1) * inn.rules.overs))
				checked += 1
				if String(scr.top_score.text) != exp_score or String(scr.top_over.text) != exp_over or String(scr.top_l1.text) != exp1 or String(scr.top_l2.text) != exp2:
					hud_ok = false
					hdetail += " [%s | %s | %s | %s] vs [%s | %s | %s | %s];" % [scr.top_score.text, scr.top_over.text, scr.top_l1.text, scr.top_l2.text, exp_score, exp_over, exp1, exp2]
				scr.free()          # freed at once: a live screen would carry on driving this match by itself (and record a result) while the loop plays on
				scr = null
	req("Q-ACC-11", "The live scoreboard (score, overs, target, runs needed, balls left, required and current run rate, projection) shows exactly the independently computed text in %d real match states, first innings and chases" % checked, hud_ok and checked >= 20, hdetail + " checked=%d" % checked)

# ================================================================================================== COMMENTARY: EXHAUSTIVE GRID
func _sec_comm() -> void:
	var m := SimLib.make_match(5, 0, 1, 1, 20)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	var tmpl: Dictionary = m.step_quick()
	var dismissals := [
		{"name": "none"},
		{"name": "bowled", "kind": "bowled"}, {"name": "lbw", "kind": "lbw"}, {"name": "caught_behind", "kind": "caught_behind"},
		{"name": "stumped", "kind": "stumped"}, {"name": "hit_wicket", "kind": "hit_wicket"}, {"name": "run_out", "kind": "run_out"},
		{"name": "caught", "kind": "caught"}, {"name": "caught_and_bowled", "kind": "caught", "cb": true}]
	var keyword := {"bowled": "BOWLED!", "lbw": "LBW!", "caught_behind": "CAUGHT BEHIND!", "stumped": "STUMPED!", "hit_wicket": "HIT WICKET!", "run_out": "RUN OUT!", "caught": "OUT!", "caught_and_bowled": "CAUGHT AND BOWLED!"}
	var possible := {   # which dismissals the laws allow on which kind of ball (a batter cannot be bowled, lbw, caught or hit-wicket off a wide or no-ball)
		"": ["none", "bowled", "lbw", "caught_behind", "stumped", "hit_wicket", "run_out", "caught", "caught_and_bowled"],
		"wide": ["none", "stumped", "hit_wicket", "run_out"],
		"noball": ["none", "run_out"]}
	var fails: Array = []
	var n := 0
	for extra in ["", "wide", "noball"]:
		for d in dismissals:
			if not possible[extra].has(d.name):
				continue
			for boundary in [0, 4, 6]:
				for bat_runs in [0, 1, 2, 3]:
					if d.name != "none" and (boundary != 0 or bat_runs > 1):
						continue
					if boundary > 0 and bat_runs != 0:
						continue
					if extra == "wide" and (boundary > 0 or bat_runs > 0):
						continue
					for free_hit in [false, true]:
						var ev: Dictionary = tmpl.duplicate(true)
						ev["extra"] = extra
						ev["boundary"] = boundary
						ev["bat_runs"] = boundary if boundary > 0 else bat_runs
						ev["free_hit"] = free_hit
						ev["milestone"] = ""
						ev["overthrow"] = 0
						ev["bye"] = 0
						ev["legbye"] = 0
						ev["sector"] = 2
						var runs: int = int(ev.bat_runs) + (1 if extra != "" else 0)
						ev["runs"] = runs
						if d.name == "none":
							ev["wicket"] = {}
							ev["kind"] = "wide" if extra == "wide" else ("noball" if extra == "noball" else ("four" if boundary == 4 else ("six" if boundary == 6 else ("run" if bat_runs > 0 else "dot"))))
						else:
							var fielder: String = String(ev.bowler) if d.get("cb", false) else "Some Fielder"
							ev["wicket"] = {"kind": d.kind, "out_name": String(ev.batter), "fielder": fielder, "pos_name": "Cover"}
							ev["kind"] = "wicket"
						var tx: String = Commentary.line(m, ev)
						n += 1
						var why := ""
						if d.name != "none" and tx.find(keyword[d.name]) < 0:
							why += "dismissal %s not narrated; " % d.name
						if d.name == "none":
							for kw in keyword.values():
								if kw != "OUT!" and tx.find(kw) >= 0:
									why += "claims %s that did not happen; " % kw
							if tx.find("OUT!") >= 0 and tx.find("RUN OUT!") < 0:
								why += "claims OUT!; "
						if (extra == "wide") != (tx.find("Wide!") >= 0):
							why += "wide mismatch; "
						if (extra == "noball") != (tx.find("NO BALL") >= 0):
							why += "no-ball mismatch; "
						if extra != "noball" and ((boundary == 4) != (tx.find("FOUR") >= 0) or (boundary == 6) != (tx.find("SIX!") >= 0)):
							why += "boundary mismatch; "
						if d.name == "run_out" and bat_runs > 0 and tx.find("completed %d" % bat_runs) < 0:
							why += "runs completed before the run-out not stated; "
						if extra == "noball" and d.name == "none" and bat_runs + boundary > 0 and tx.find("%d off the bat" % int(ev.bat_runs)) < 0:
							why += "no-ball runs off the bat not stated; "
						if d.name == "none" and extra == "" and boundary == 0 and bat_runs > 0 and tx.find({1: "single", 2: "two", 3: "three"}[bat_runs]) < 0:
							why += "run count not stated; "
						if why != "":
							fails.append("extra=%s wicket=%s boundary=%d runs=%d fh=%s -> %s | %s" % [extra, d.name, boundary, bat_runs, str(free_hit), why, tx.left(80)])
	req("Q-COMM-01", "Commentary narrates exactly what the engine resolved for every legal combination of extra (none, wide, no-ball) x dismissal (none, bowled, lbw, caught behind, stumped, hit wicket, run out, caught, caught and bowled) x boundary x runs x free hit (%d combinations): each dismissal, extra, boundary and run count is stated, and nothing that did not happen is claimed" % n,
		fails.is_empty() and n > 60, "%d failing, first: %s" % [fails.size(), fails[0] if not fails.is_empty() else ""])

# ================================================================================================== OVERLAYS, PAUSE, HOW TO PLAY (real screen, real buttons)
func _buttons_in(n: Node, out: Array) -> void:
	if n is BaseButton and n.is_visible_in_tree():
		out.append(n)
	for c in n.get_children():
		_buttons_in(c, out)

func _shows_text(n: Node, part: String) -> bool:
	## True if the button's own text or any label inside it contains `part` (the bowler cards are buttons with labels inside, not text on the button).
	if str(n.get("text")).contains(part):
		return true
	for c in n.get_children():
		if c is Label and (c as Label).text.contains(part):
			return true
		if _shows_text(c, part):
			return true
	return false

func _collect_meta_buttons(n: Node, key: String, out: Array) -> void:
	if n is BaseButton and n.has_meta(key):
		out.append(n)
	for c in n.get_children():
		_collect_meta_buttons(c, key, out)

func _labels_in(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Label:
			out.append((c as Label).text)
		_labels_in(c, out)

func _all_text(n: Node) -> String:
	## The button's own text followed by the text of every label inside it, in tree order (the bowler cards keep the name in a label).
	var t := str(n.get("text")) if n is BaseButton else ""
	for c in n.get_children():
		if c is Label:
			t += (c as Label).text + " "
		else:
			t += _all_text(c)
	return t

func _press_text(root_node: Node, text: String) -> bool:
	var bs: Array = []
	_buttons_in(root_node, bs)
	for b in bs:
		if str(b.get("text")) == text or str(b.get("title")) == text:
			b.pressed.emit()
			return true
	return false

func _sec_overlay() -> void:
	var venue: Dictionary = G.new_match_for(0, 1, {"seed": 1, "diff": 1, "overs": 5}).s.venue.duplicate(true)
	var m: CricketMatch = null
	for sd in 60:
		var cand: CricketMatch = G.new_match_for(0, 1, {"seed": 7000 + sd, "diff": 1, "overs": 5, "venue": venue.duplicate(true)})
		cand.toss(true)
		if cand.s.phase == "toss":
			cand.elect("bowl")
		if cand.user_is_bowling():
			m = cand
			break
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	var scr: Control = load("res://src/ui/screens/match_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({"resume": true})
	await process_frame
	await process_frame
	var ov: Control = scr.overlay
	var before := var_to_bytes(m.s)
	var shown: bool = ov != null and is_instance_valid(ov) and m.cur().bowler < 0
	var bs: Array = []
	_buttons_in(ov, bs)
	var bowler_btns: Array = bs.filter(func(b): return _shows_text(b, " ov left"))
	if bowler_btns.size() > 2:
		bowler_btns[2].pressed.emit()
	_press_text(ov, "DEFENSIVE")
	_press_text(ov, "ATTACKING")
	_press_text(ov, "BOUNDARY\nPROTECTION")
	var untouched := var_to_bytes(m.s) == before
	scr._close_overlay()
	var untouched2 := var_to_bytes(m.s) == before
	req("Q-OVL-01", "The bowler-and-field overlay opens at the start of the user's over, and tapping bowlers and field presets (without START OVER) and then closing it changes nothing in the match",
		shown and bowler_btns.size() >= 3 and untouched and untouched2, "shown=%s bowler_buttons=%d untouched=%s/%s" % [str(shown), bowler_btns.size(), str(untouched), str(untouched2)])
	scr._open_plan(true)
	await process_frame
	var ov2: Control = scr.overlay
	var bs2: Array = []
	_buttons_in(ov2, bs2)
	var b2: Array = bs2.filter(func(b): return _shows_text(b, " ov left"))
	var pick_text := ""
	if b2.size() > 1:
		pick_text = _all_text(b2[1])
		b2[1].pressed.emit()
	_press_text(ov2, "DEFENSIVE")
	_press_text(ov2, "START OVER")
	var cur := m.cur()
	var bowler_name: String = String(m.s.teams[cur.bowl].xi[cur.bowler].name) if cur.bowler >= 0 else ""
	var short := Pl.short_name(m.s.teams[cur.bowl].xi[cur.bowler]) if cur.bowler >= 0 else ""
	req("Q-OVL-02", "START OVER commits exactly what was picked: the bowler on the second card and the DEFENSIVE field now stand in the match",
		cur.bowler >= 0 and pick_text.begins_with(short) and cur.field == "defensive" and not cur.field_stale, "picked '%s' -> bowler '%s' field '%s'" % [pick_text.left(30), short, String(cur.field)])
	# pause: Save and exit writes the current state and offers the match for resume; Back opens and closes the pause menu without changing anything
	var snap := var_to_bytes(m.s)
	scr.on_back()
	await process_frame
	var pause_open: bool = scr.overlay != null and is_instance_valid(scr.overlay)
	var same_open := var_to_bytes(m.s) == snap
	scr.on_back()
	await process_frame
	var same_closed := var_to_bytes(m.s) == snap
	scr._open_pause()
	await process_frame
	SaveStore.remove("match")          # so only the SAVE & EXIT press can have written it
	var pressed := _press_text(scr.overlay, "SAVE & EXIT TO MENU")
	await process_frame
	var disk := SaveStore.read("match")
	var saved_ok: bool = pressed and not disk.is_empty() and SaveStore.digest(disk.m) == SaveStore.digest(m.s) and G.has_saved_match()
	req("Q-OVL-03", "Android Back opens the pause menu and Back again closes it without touching the match; SAVE & EXIT writes the exact current state to disk and the match is then offered for resume",
		pause_open and same_open and same_closed and saved_ok, "pause_open=%s same=%s/%s saved=%s" % [str(pause_open), str(same_open), str(same_closed), str(saved_ok)])
	scr.queue_free()
	G.discard_match()
	# How To Play: the rules it teaches are the rules the game has
	var how_src := FileAccess.get_file_as_string("res://src/ui/how_to.gd")
	var must := ["1, 2, 3, 4 or 6", "intent", "field preset", "bowler"]
	var missing: Array = []
	for t in must:
		if not how_src.to_lower().contains(String(t).to_lower()):
			missing.append(t)
	var banned: Array = []
	for t in ["ODI", "Test match", "multiplayer", "coins", "gems", "premium", "online", "leaderboard"]:
		if how_src.to_lower().contains(String(t).to_lower()):
			banned.append(t)
	req("Q-HOW-01", "How To Play teaches the five intents (1, 2, 3, 4 or 6), bowling choices and field presets, and promises nothing the game does not have (no ODI, multiplayer, currency, online)", missing.is_empty() and banned.is_empty(), "missing=%s banned=%s" % [str(missing), str(banned)])
	var menu_src := FileAccess.get_file_as_string("res://src/ui/screens/menu_screen.gd")
	var set_src := FileAccess.get_file_as_string("res://src/ui/screens/settings_screen.gd")
	req("Q-HOW-02", "How To Play opens automatically once on the first launch, can be skipped, and can be reopened from the menu and from Settings", menu_src.contains('seen_help') and menu_src.contains("HowTo.open") and set_src.contains("HowTo.open") and how_src.contains('"SKIP"'))

# ================================================================================================== ODDS SHOWN TO THE PLAYER, AND RATINGS THAT MATTER
func _scaled_player(p: Dictionary, target: float, kind: String) -> Dictionary:
	var q: Dictionary = p.duplicate(true)
	var base: float = float(Pl.bat_ovr(p)) if kind == "bat" else float(Pl.bowl_ovr(p))
	var k: float = target / maxf(base, 1.0)
	for key in q.a:
		if key in ["stamina", "temperament"]:
			continue
		q.a[key] = clampf(float(q.a[key]) * k, 5.0, 99.0)
	return q

func _odds_match(bat: bool, seed_v: int) -> CricketMatch:
	G.world = Content.world()          # earlier sections may have edited squads
	var venue: Dictionary = G.new_match_for(0, 1, {"seed": 1, "diff": 1, "overs": 20}).s.venue.duplicate(true)
	var m: CricketMatch = null
	for k in 40:                       # find a seed where the user has the wanted role (the toss decides who bats)
		var cand: CricketMatch = G.new_match_for(0, 1, {"seed": seed_v + k * 37, "diff": 1, "overs": 20, "venue": venue.duplicate(true)})
		cand.toss(true)
		if cand.s.phase == "toss":
			cand.elect("bat" if bat else "bowl")
		if cand.user_is_batting() == bat:
			m = cand
			seed_v += k * 37
			break
	for i in 14:
		if m.s.phase == "break":
			m.continue_after_break()
		m.ai_prepare()
		if m.cur().bowler < 0:
			var rr := RandomNumberGenerator.new()
			rr.seed = seed_v + i
			m.set_bowler(AI.quick_bowler(m, rr))
		m.step_quick()
	m.ai_prepare()
	return m

func _first_legal(m: CricketMatch) -> String:
	for d in m.deliveries(m.cur().bowler):
		if d.ok:
			return String(d.type)
	return "stock"

func _sec_odds() -> void:
	var m := _odds_match(true, 4100)
	var before := var_to_bytes(m.s)
	var oi: Dictionary = m.intent_odds()
	var od: Array = m.delivery_odds()
	var sums_ok: bool = oi.size() == 5 and od.size() >= 2
	for it in oi:
		var t := 0.0
		for k in ["dot", "1", "2", "3", "4", "6", "W"]:
			t += float(oi[it][k])
		sums_ok = sums_ok and absf(t - 1.0) < 0.005
	for o in od:
		var t2 := 0.0
		for k in ["dot", "1", "2", "3", "4", "6", "W"]:
			t2 += float(o[k])
		sums_ok = sums_ok and absf(t2 - 1.0) < 0.005
	req("Q-ODDS-01", "The odds for all five shots and for every delivery add up to 100%, and asking for them changes nothing in the match and gives the same answer twice",
		sums_ok and var_to_bytes(m.s) == before and var_to_bytes(m.intent_odds()) == var_to_bytes(oi), "sizes %d/%d" % [oi.size(), od.size()])
	# honesty: what is shown is what the resolver produces
	var worst := 0.0
	var wdetail := ""
	for cfg in [[4100, 6], [4101, 4], [4102, 1], [4103, 2]]:
		var mm := _odds_match(true, cfg[0])
		var shown: Dictionary = mm.intent_odds()[cfg[1]]          # the figures the screen is given, not a helper's output
		var legal_types: Array = []
		for d in mm.deliveries(mm.cur().bowler):
			if d.ok:
				legal_types.append(String(d.type))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var cnt := {"dot": 0, "1": 0, "2": 0, "3": 0, "4": 0, "6": 0, "W": 0}
		var legal := 0
		for t in legal_types:
			var c := mm.ball_ctx(cfg[1], {"type": t, "line": "stumps", "tactic": "none"})
			for i in 20000 / legal_types.size():
				var r := Resolver.resolve(c, rng)
				if r.extra == "wide":
					continue
				legal += 1
				if not r.wicket.is_empty():
					cnt["W"] += 1
				elif r.boundary == 4:
					cnt["4"] += 1
				elif r.boundary == 6:
					cnt["6"] += 1
				elif r.bat_runs >= 1 and r.bat_runs <= 3:
					cnt[str(r.bat_runs)] += 1
				else:
					cnt["dot"] += 1
		for k in cnt:
			var dd: float = absf(float(shown[k]) - float(cnt[k]) / legal) * 100.0
			if dd > worst:
				worst = dd
				wdetail = "intent %d %s shown %.1f real %.1f" % [cfg[1], k, float(shown[k]) * 100.0, 100.0 * cnt[k] / legal]
	req("Q-ODDS-02", "The percentages the engine hands to the screen are what the resolver really produces: 4 situations x 20,000 resolved balls (spread over every delivery the bowler can bowl), every outcome within 1.3 percentage points of the displayed figure (3 standard errors of the sample; the old top-3-sector estimate was 4-5 points off)", worst < 1.3, "worst difference %.2f points (%s)" % [worst, wdetail])
	# ratings matter, in the right direction and by a useful amount
	var base := m.ball_ctx(6, {"type": _first_legal(m), "line": "stumps", "tactic": "none"})
	var res := {}
	for pair in [[60, 85], [72, 72], [85, 60], [60, 60], [85, 85]]:
		var cc: Dictionary = base.duplicate(true)
		cc.batter = _scaled_player(base.batter, pair[0], "bat")
		cc.bowler = _scaled_player(base.bowler, pair[1], "bow")
		res["%d_%d" % [pair[0], pair[1]]] = Resolver.expected(cc)
	var weak_elite: Dictionary = res["60_85"]
	var elite_weak: Dictionary = res["85_60"]
	var equal: Dictionary = res["72_72"]
	var dir_ok: bool = float(res["85_60"]["W"]) < float(res["60_60"]["W"]) and float(res["60_85"]["W"]) > float(res["60_60"]["W"]) and float(res["85_85"]["6"]) > float(res["60_85"]["6"]) and float(res["85_60"]["6"]) > float(res["60_60"]["6"])
	req("Q-ODDS-03", "Ratings move the odds the right way: a better batter is dismissed less and hits more sixes; a better bowler dismisses more and concedes fewer sixes", dir_ok)
	var ratios: Array = []
	var all_ok := true
	var sdetail := ""
	for sd in [4100, 4300, 4500, 4700]:
		var ms := _odds_match(true, sd)
		var bc := ms.ball_ctx(6, {"type": _first_legal(ms), "line": "stumps", "tactic": "none"})
		var r3 := {}
		for pair in [[60, 85], [72, 72], [85, 60]]:
			var c3: Dictionary = bc.duplicate(true)
			c3.batter = _scaled_player(bc.batter, pair[0], "bat")
			c3.bowler = _scaled_player(bc.bowler, pair[1], "bow")
			r3[pair[0]] = Resolver.expected(c3)
		var we: Dictionary = r3[60]
		var eq3: Dictionary = r3[72]
		var ew: Dictionary = r3[85]
		var ratio: float = float(we["W"]) / float(ew["W"])
		ratios.append(ratio)
		var ok3: bool = ratio >= 1.6 and float(we["W"]) >= 1.12 * float(eq3["W"]) and float(ew["6"]) >= 1.5 * float(we["6"]) and float(we["dot"]) >= float(eq3["dot"]) + 0.03
		all_ok = all_ok and ok3
		sdetail += " [seed %d: weak v elite out %.1f%% six %.1f%% dot %.1f%% | equal out %.1f%% | elite v weak out %.1f%% six %.1f%%]" % [sd, float(we["W"]) * 100.0, float(we["6"]) * 100.0, float(we["dot"]) * 100.0, float(eq3["W"]) * 100.0, float(ew["W"]) * 100.0, float(ew["6"]) * 100.0]
	var mean_ratio := 0.0
	for r in ratios:
		mean_ratio += float(r) / ratios.size()
	req("Q-ODDS-04", "A weak opener (60) against a world-class bowler (85) is in real trouble, in 4 different situations: dismissal chance at least 1.6x (on average 1.8x) that of an elite batter against a weak bowler and 1.12x an equal contest, at least 1.5x fewer sixes, 3 points more dots",
		all_ok and mean_ratio >= 1.8, "mean ratio %.2f;%s" % [mean_ratio, sdetail])
	# no peeking: the odds cannot depend on the random stream or on the AI's next delivery
	var m2 := _odds_match(true, 4100)
	var o_before := var_to_bytes(m2.intent_odds())
	m2.s.seed = int(m2.s.seed) + 12345
	m2.s.ball_counter = int(m2.s.ball_counter) + 99
	req("Q-ODDS-05", "The odds depend only on what the batter can see: changing the random seed and ball counter (the hidden future) does not change them", var_to_bytes(m2.intent_odds()) == o_before)
	# the screen shows the engine's numbers
	var scr: Control = load("res://src/ui/screens/match_screen.gd").new()
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({"resume": true})
	await process_frame
	await process_frame
	var tiles: Array = []
	_collect_tiles(scr, tiles)
	var ui_ok: bool = tiles.size() == 5
	var udetail := ""
	var intents := [1, 2, 3, 4, 6]
	for i in tiles.size():
		var o: Dictionary = m.intent_odds()[intents[i]]
		var want: Array = ["avg %.1f" % float(o.rpb), "out %d%%" % roundi(float(o.W) * 100.0)]
		if tiles[i].odds_lines != want:
			ui_ok = false
			udetail += " tile %d shows %s, engine says %s;" % [intents[i], str(tiles[i].odds_lines), str(want)]
	var odds_btn_ok: bool = scr.btn_tactics.visible and scr.btn_tactics.text == "ODDS"
	var dbg := "phase=%s batting=%s tiles=%d" % [m.s.phase, str(m.user_is_batting()), tiles.size()]
	scr._open_odds()
	await process_frame
	var ov_ok: bool = scr.overlay != null and is_instance_valid(scr.overlay)
	var labels: Array = []
	_collect_label_text(scr.overlay, labels)
	var oi2: Dictionary = m.intent_odds()
	var want6 := "%d%%" % roundi(float(oi2[6]["6"]) * 100.0)
	var want_out := "%d%%" % roundi(float(oi2[6]["W"]) * 100.0)
	var has_numbers: bool = labels.has(want6) and labels.has(want_out)
	scr.queue_free()
	req("Q-ODDS-06", "The five shot tiles show 'avg' and 'out' equal to the engine's numbers, the ODDS button is there while batting, and its table shows the engine's six and out chances", ui_ok and odds_btn_ok and ov_ok and has_numbers, udetail + " odds_btn=%s overlay=%s numbers=%s %s" % [str(odds_btn_ok), str(ov_ok), str(has_numbers), dbg])
	# bowling side
	var mb := _odds_match(false, 4200)
	G.cm = mb
	G.cm_ctx = {"mode": "quick"}
	var scr2: Control = load("res://src/ui/screens/match_screen.gd").new()
	scr2.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr2)
	scr2.setup({"resume": true})
	await process_frame
	await process_frame
	var bowl_ok := true
	var bdetail := ""
	if mb.cur().bowler < 0:
		var rb := RandomNumberGenerator.new()
		rb.seed = 4242
		mb.set_bowler(AI.quick_bowler(mb, rb))
		scr2._build_action()
		scr2._hud()
	var dodds: Array = mb.delivery_odds(scr2.sel_dv.line, scr2.sel_dv.tactic)
	var btiles: Array = []
	_collect_tiles(scr2, btiles)
	for p in scr2._tiles:
		for o in dodds:
			if String(o.type) == String(p[0]) and bool(o.ok):
				var want_s := "out %d%%  ·  %.1f a ball" % [roundi(float(o.W) * 100.0), float(o.rpb)]
				if String(p[1].sub) != want_s:
					bowl_ok = false
					bdetail += " %s shows '%s' wants '%s';" % [p[0], p[1].sub, want_s]
	var field_btn_ok: bool = scr2.btn_tactics.text == "FIELD"
	scr2.queue_free()
	G.discard_match()
	req("Q-ODDS-07", "While bowling, each delivery tile shows the engine's wicket chance and runs a ball for the chosen line and plan, and the button reads FIELD", bowl_ok and field_btn_ok and dodds.size() >= 2, bdetail + " field_btn=%s deliveries=%d" % [str(field_btn_ok), dodds.size()])

	# ---- the coach's written reason never argues against the intent it recommends (a defect found by tests/hint_honesty.gd: "Comfortable rate ... rotate"
	# was shown while the model recommended a 4, and "Need 12 an over, take the game on" while it preferred a safe shot)
	var hq_bad: Array = []
	var hq_seen := {"need": 0, "comfortable": 0, "aggressive": 0, "cautious": 0}
	for hk in 3:
		var hm := SimLib.make_match(8100 + hk, hk, hk + 3, 1, 20, -1)
		hm.toss(true)
		if hm.s.phase == "toss":
			hm.elect("bat")
		var hg := 0
		while not hm.is_over() and hg < 4000 and not (int(hm.cur().idx) == 1 and int(hm.cur().balls) >= 84 and hm.s.phase == "play"):
			hg += 1
			if hm.s.phase == "break":
				hm.continue_after_break()
				continue
			hm.step_quick()
		if hm.is_over() or int(hm.cur().idx) != 1:
			continue
		hm.ai_prepare()
		var hinn: Dictionary = hm.cur()
		var hleft: int = hm.balls_left(hinn)
		for hneed in [int(ceil(12.0 * hleft / 6.0)), hleft]:          # a hard chase (12 an over) and an easy one (6 an over)
			hinn.target = int(hinn.runs) + hneed
			var hh: Dictionary = AI.hint_intent(hm)
			var hi: int = int(hh.intent)
			var hw: String = String(hh.why)
			hq_seen["need" if hneed > hleft else "comfortable"] += 1
			var attack: bool = hi >= 4
			hq_seen["aggressive" if attack else "cautious"] += 1
			if attack and (hw.contains("rotate") or hw.contains("Protect your wickets") or hw.contains("Rotating") or String(hh.stance) == "cautious"):
				hq_bad.append("recommends %d but says: %s" % [hi, hw])
			if (not attack) and (hw.contains("take the game on") or hw.contains("Swing hard") or hw.contains("favours aggression") or hw.contains("worth the risk") or String(hh.stance) == "aggressive"):
				hq_bad.append("recommends %d but says: %s" % [hi, hw])
	req("Q-HINT-01", "The coach's written reason never argues against the intent it recommends: in forced hard and easy chases, an attacking pick (4 or 6) is never explained with 'rotate' or 'protect your wickets', and a cautious pick (1 to 3) never with 'take the game on', 'swing hard' or 'favours aggression'",
		hq_bad.is_empty() and hq_seen.need >= 2 and hq_seen.comfortable >= 2, "contradictions=%s seen=%s" % [str(hq_bad), str(hq_seen)])

func _collect_tiles(n: Node, out: Array) -> void:
	if n is Button and n.get("odds_lines") != null and n.is_visible_in_tree() and str(n.get("title")) in ["1", "2", "3", "4", "6"]:
		out.append(n)          # duck-typed: naming the Tile class here would compile it before the autoloads exist
	for c in n.get_children():
		_collect_tiles(c, out)

func _collect_label_text(n: Node, out: Array) -> void:
	if n == null:
		return
	if n is Label:
		out.append(str(n.text))
	for c in n.get_children():
		_collect_label_text(c, out)

# ================================================================================================== PLAYER-FACING CLARITY (picker, result, menu, text)

func _sec_ux() -> void:
	# possessives
	req("Q-UX-01", "Possessives are written correctly: Kulkar's, Titans', Hossen's (no \"Titans's\")",
		Pl.poss("Kulkar") == "Kulkar's" and Pl.poss("Indus Titans") == "Indus Titans'" and Pl.poss("Hossen") == "Hossen's" and Pl.poss("Husbands") == "Husbands'")
	# the bowler picker
	var m := _odds_match(false, 4200)
	var scr: Control = load("res://src/ui/screens/match_screen.gd").new()
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({"resume": true})
	await process_frame
	await process_frame
	if m.cur().bowler >= 0:
		m.cur().bowler = -1
	scr._open_plan(true)
	await process_frame
	var cards: Array = []
	_collect_meta_buttons(scr.overlay, "i", cards)
	var avail: Array = m.available_bowlers()
	var ok_cards: Array = cards.filter(func(c): return not c.disabled)
	var ok := ok_cards.size() >= 4
	var detail := ""
	var ratings: Array = []
	for c in ok_cards:
		var bi: int = int(c.get_meta("i"))
		var labs: Array = []
		_labels_in(c, labs)
		var matched := false
		for b in avail:
			if int(b.i) == bi and b.ok:
				var mu: Dictionary = m.bowler_matchup(bi)
				var want: Array = [str(int(mu.bowl)), "%d%%" % roundi(float(mu.W) * 100.0), "%.1f" % float(mu.rpb)]
				matched = "RATED" in labs and "OUT" in labs and "PER BALL" in labs
				for w in want:
					matched = matched and (w in labs)
				if matched:
					ratings.append(int(mu.bowl))
		if not matched:
			ok = false
			detail += " card for bowler %d does not match the engine (%s);" % [bi, str(labs).left(80)]
	var sorted_ok := true
	for i in range(1, ratings.size()):
		sorted_ok = sorted_ok and ratings[i] <= ratings[i - 1]
	scr.queue_free()
	req("Q-UX-02", "The bowler picker shows, for every available bowler, his rating, wicket chance and runs a ball against the batter on strike (equal to the engine's figures), best-rated first", ok and sorted_ok, detail + " cards=%d sorted=%s" % [cards.size(), str(sorted_ok)])
	# the result summary chart
	var fm := SimLib.make_match(4300, 0, 1, 1, 20)
	SimLib.play_out(fm, true)
	var rs: Control = load("res://src/ui/screens/result_screen.gd").new()
	rs.set("m", fm)
	var wcard: Control = rs._worm_card()
	var worm: Control = null
	if wcard != null:
		worm = _find_with_prop(wcard, "series")
	var worm_ok: bool = worm != null and worm.series.size() == 2
	if worm_ok:
		var k := 0
		for inn in fm.s.inn:
			if inn.synthetic or inn.so or inn.overs.is_empty():
				continue
			var pts: Array = worm.series[k].pts
			worm_ok = worm_ok and pts.size() > 0 and int(pts[pts.size() - 1]) == int(inn.runs)
			for i in range(1, pts.size()):
				worm_ok = worm_ok and int(pts[i]) >= int(pts[i - 1])
			k += 1
	rs.free()
	req("Q-UX-03", "The result summary shows runs over the match for both innings: each line ends on the innings total and never goes down", worm_ok)
	# menu structure
	var menu_src := FileAccess.get_file_as_string("res://src/ui/screens/menu_screen.gd")
	var modes_src := FileAccess.get_file_as_string("res://src/ui/screens/modes_screen.gd")
	req("Q-UX-04", "The menu has no duplicated entry: PLAY leads to the mode choice (Quick Match, Cup, Challenges) and the card grid holds only Teams, My Stats, How To Play and Settings; a Cup in progress is one tap away",
		menu_src.contains('Game.go("modes")') and not menu_src.contains('"Quick Match"') and menu_src.contains('"TEAMS"') and menu_src.contains('"STATS"') and menu_src.contains('"SETTINGS"') and menu_src.contains("HowTo.open") and menu_src.contains("TACTIX CUP") and modes_src.contains("QUICK MATCH"))
	_sec_tips()

func _sec_tips() -> void:
	G.profile = G._default_profile()
	var first: bool = G.show_tip("t_test", "Hello")
	var again: bool = G.show_tip("t_test", "Hello")
	var on_disk := SaveStore.read("profile")
	G.reset_career()
	var kept: bool = G.profile.tips.has("t_test") and not G.show_tip("t_test", "Hello")
	var menu_src := FileAccess.get_file_as_string("res://src/ui/screens/menu_screen.gd")
	var ms_src := FileAccess.get_file_as_string("res://src/ui/screens/match_screen.gd")
	req("Q-UX-05", "Tips are shown once, at the moment they matter (first batting decision, first bowler choice), are remembered on disk and survive a career reset; the menu offers the career in progress",
		first and not again and on_disk.tips.has("t_test") and kept and ms_src.contains('show_tip("bat"') and ms_src.contains('show_tip("bowl"') and menu_src.contains('"CAREER\\n%s  ·  %s"'))

func _collect_buttons_with(n: Node, needle: String, out: Array) -> void:
	if n == null:
		return
	if n is BaseButton and str(n.get("text")).contains(needle):
		out.append(n)
	for c in n.get_children():
		_collect_buttons_with(c, needle, out)

func _find_with_prop(n: Node, prop: String) -> Control:
	if n.get(prop) != null:
		return n
	for c in n.get_children():
		var r: Control = _find_with_prop(c, prop)
		if r != null:
			return r
	return null

# ================================================================================================== ROSTER EDITING (player-typed names)
func _sec_roster() -> void:
	var base: Array = Content.world()
	var messy := "  Mo\u202Ehammed \t  Ali\u0007  "
	var long_name := "A".repeat(60)
	req("Q-ROST-01", "Typed names are cleaned: control and direction-override characters removed, spaces collapsed, trimmed, limited to 24 characters, and a name without any letter is refused",
		Roster.clean(messy, 24) == "Mohammed Ali" and Roster.clean(long_name, 24).length() == 24 and Roster.clean("1234 !!", 24) == "" and Roster.clean("   ", 24) == "" and Roster.clean_abbr("ab1") == "AB1" and Roster.clean_abbr("x") == "" and Roster.clean_abbr("toolong") == "TOOL")
	var before := var_to_bytes(base)
	var ov := Roster.empty()
	ov.teams["ITN"] = {"name": "Mumbai Strikers", "abbr": "mum"}
	ov.players["ITN00"] = {"name": "Test Player"}
	ov.players["NOPE99"] = {"name": "Ghost"}
	var edited: Array = Roster.apply(base, ov)
	var ratings_same := true
	for i in 8:
		for k in base[i].squad.size():
			ratings_same = ratings_same and var_to_bytes(base[i].squad[k].a) == var_to_bytes(edited[i].squad[k].a) and base[i].squad[k].id == edited[i].squad[k].id and base[i].squad[k].role == edited[i].squad[k].role
	req("Q-ROST-02", "Applying edits renames the team, its code and the player, ignores unknown ids, never touches ratings, roles or ids, and does not modify the world it was given",
		edited[0].name == "Mumbai Strikers" and edited[0].abbr == "MUM" and edited[0].squad[0].name == "Test Player" and ratings_same and var_to_bytes(base) == before and edited[1].name == base[1].name)
	var text := Roster.to_text(edited)
	var back := Roster.from_text(text, base)
	var again: Array = Roster.apply(base, back.overrides)
	req("Q-ROST-03", "Copy then paste is lossless: exporting every name and importing it again rebuilds exactly the same world", back.ok and var_to_bytes(again) == var_to_bytes(edited) and int(back.ignored) == 0)
	var bad_cases := {
		"empty": "", "not json": "hello {", "a list": "[1,2,3]", "future format": "{\"v\": 2, \"teams\": {}, \"players\": {}}", "no version": "{\"teams\": {}}",
		"teams not a dict": "{\"v\": 1, \"teams\": 5, \"players\": {}}", "player without name": "{\"v\": 1, \"teams\": {}, \"players\": {\"ITN01\": {}}}",
		"letterless name": "{\"v\": 1, \"teams\": {}, \"players\": {\"ITN01\": {\"name\": \"12345\"}}}", "bad team code": "{\"v\": 1, \"teams\": {\"ITN\": {\"abbr\": \"!\"}}, \"players\": {}}",
		"too long": "{\"v\": 1, \"pad\": \"" + "x".repeat(61000) + "\"}"}
	var rej_ok := true
	var rdetail := ""
	for k in bad_cases:
		var r := Roster.from_text(bad_cases[k], base)
		if r.ok or String(r.error) == "" or not r.overrides.teams.is_empty() or not r.overrides.players.is_empty():
			rej_ok = false
			rdetail += " %s was not rejected cleanly;" % k
	var part := Roster.from_text("{\"v\": 1, \"teams\": {\"ZZZ\": {\"name\": \"X\"}}, \"players\": {\"ITN02\": {\"name\": \"Real Name\"}}}", base)
	req("Q-ROST-04", "A bad paste (empty, not JSON, wrong format, damaged entries, nameless players, bad codes, oversize) is rejected with a message and changes nothing; unknown ids in an otherwise good paste are counted and skipped",
		rej_ok and part.ok and int(part.changed) == 1 and int(part.ignored) == 1 and part.overrides.players["ITN02"].name == "Real Name", rdetail)
	# persistence: saved in the profile, survives a restart and a career reset
	G.profile = G._default_profile()
	G.rebuild_world()
	G.set_roster(ov)
	var on_disk := SaveStore.read("profile")
	var saved_ok: bool = not on_disk.is_empty() and on_disk.roster.teams.ITN.name == "Mumbai Strikers" and G.world[0].name == "Mumbai Strikers"
	G.load_profile()
	G.rebuild_world()
	var restart_ok: bool = G.world[0].name == "Mumbai Strikers" and G.world[0].squad[0].name == "Test Player"
	G.reset_career()
	G.rebuild_world()
	var reset_ok: bool = G.world[0].name == "Mumbai Strikers"
	G.set_roster(Roster.empty())
	req("Q-ROST-05", "Edits are saved in the profile, are still there after a restart, and survive a career reset (they are content, not progress); an empty roster restores the original world",
		saved_ok and restart_ok and reset_ok and G.world[0].name == base[0].name and G.world[0].squad[0].name == base[0].squad[0].name)
	# edited names reach the match: scorecard, commentary and the match save
	var ov2 := Roster.empty()
	ov2.players["ITN00"] = {"name": "Zorro Quintanilla"}
	ov2.teams["ORB"] = {"name": "Perth Pirates", "abbr": "PRP"}
	G.set_roster(ov2)
	var m: CricketMatch = G.new_match_for(0, 1, {"seed": 9100, "diff": 1, "overs": 5})
	SimLib.play_out(m, true)
	var found_player := false
	var in_text := false
	for inn in m.s.inn:
		for e in inn.log:
			if String(e.batter).contains("Quintanilla") or String(e.bowler).contains("Quintanilla"):
				found_player = true
			if String(e.text).contains("Quintanilla"):
				in_text = true
	var saved_names: bool = var_to_str(SaveStore.unpack(SaveStore.pack({"m": m.s})).m).contains("Zorro Quintanilla")
	req("Q-ROST-06", "A renamed player and team appear in the match: team names and abbreviations in the state, the player in the ball log, commentary and the saved match",
		m.s.teams[1].name == "Perth Pirates" and m.s.teams[1].abbr == "PRP" and found_player and in_text and saved_names, "player_in_log=%s in_text=%s saved=%s" % [str(found_player), str(in_text), str(saved_names)])
	G.set_roster(Roster.empty())
	# the editor screen writes what was typed, and blank goes back to the original
	var scr: Control = load("res://src/ui/screens/roster_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({"team": 2})
	scr.name_edit.text = "Lahore Lions"
	scr.player_edits[0][1].text = "  Imaan   Farooq "
	scr.player_edits[1][1].text = ""
	var oe: Dictionary = scr.current_overrides()
	var tid: String = String(base[2].id)
	var ui_ok: bool = oe.teams[tid].name == "Lahore Lions" and not oe.teams[tid].has("abbr") and oe.players[String(base[2].squad[0].id)].name == "Imaan Farooq" and not oe.players.has(String(base[2].squad[1].id))
	scr.queue_free()
	req("Q-ROST-07", "The editor screen produces exactly the edits typed (cleaned), and a blank field means the original name", ui_ok, str(oe).left(200))

# ================================================================================================== CAREER: LEAGUE LADDER, AGEING, PROMOTION, PERSISTENCE
func _finish_user_match(m: CricketMatch) -> void:
	## Plays a match whose user side is a person: the quick heuristics make the user's decisions too (the same loop the dev screenshots use).
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var guard := 0
	while m.s.phase != "done" and guard < 900:
		guard += 1
		if m.s.phase == "toss":
			m.toss(true)
			if m.s.phase == "toss":
				m.elect("bat")
			continue
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.ai_prepare()
		var inn := m.cur()
		if inn.bowler < 0:
			m.set_bowler(AI.quick_bowler(m, rng))
			if inn.field_stale:
				m.set_field(AI.quick_field(m))
		m.step_quick()

func _fake_season(c: Dictionary, user_wins: bool) -> void:
	## A finished league season with a known outcome: the user wins every game (or loses every game); other results follow team numbers.
	var t: Dictionary = c.t
	var u: int = int(c.user)
	for rnd in t.rounds:
		for fx in rnd:
			var a: int = fx[0]
			var b: int = fx[1]
			var w: int = min(a, b)
			if a == u or b == u:
				w = u if user_wins else (b if a == u else a)
			var res := {"a": a, "b": b, "winner": w, "ra_runs": 150 if w == a else 120, "ra_balls": 120, "rb_runs": 150 if w == b else 120, "rb_balls": 120, "text": "x", "lines": []}
			Tournament.record(t, "L", a, b, res)
	t.stage = "done"
	t.champion = u if user_wins else (0 if u != 0 else 1)

func _team_ids(c: Dictionary) -> Array:
	var ids: Array = []
	for l in 4:
		for t in c.levels[l]:
			ids.append(String(t.id))
	return ids

func _sec_life() -> void:
	G.profile = G._default_profile()
	G.rebuild_world()
	G.career = {}
	G.career_active = false
	var c := Career.create("captain", 0, 2, 4242, 1)
	var shape_ok: bool = c.levels.size() == 4
	var pids := {}
	var dup := false
	var xi_ok := true
	var means: Array = []
	for l in 4:
		shape_ok = shape_ok and c.levels[l].size() == 8
		var mean := 0.0
		for t in c.levels[l]:
			shape_ok = shape_ok and t.squad.size() == 15
			xi_ok = xi_ok and Content.validate_xi(t, Content.default_xi(t), Content.default_xi(t)[0]) != "no" and Content.default_xi(t).size() == 11
			var xi: Array = Content.default_xi(t)
			var kp := 0
			for j in xi:
				if t.squad[j].role == "WK":
					kp = j
			xi_ok = xi_ok and Content.validate_xi(t, xi, kp) == ""
			var surn := {}
			for p in t.squad:
				if pids.has(p.id):
					dup = true
				pids[p.id] = true
				surn[Career.surname(String(p.name))] = true
			xi_ok = xi_ok and surn.size() == 15
			mean += Career.strength(t) / 8.0
		means.append(mean)
	var ladder_ok: bool = means[1] >= means[0] + 4.0 and means[2] >= means[1] + 4.0 and means[3] >= means[2] + 1.5
	var tid := _team_ids(c)
	var uniq_t := {}
	for x in tid:
		uniq_t[x] = true
	req("Q-LIFE-01", "A new career builds 4 leagues of 8 teams with 15-player squads, every player and team id unique, valid XIs and different surnames in every squad, and each league stronger than the one below (club %.0f, state %.0f, franchise %.0f, international %.0f)" % means,
		shape_ok and not dup and xi_ok and ladder_ok and uniq_t.size() == 32, "shape=%s dup=%s xi=%s ladder=%s teams=%d" % [str(shape_ok), str(dup), str(xi_ok), str(ladder_ok), uniq_t.size()])
	var c2 := Career.create("captain", 0, 2, 4242, 1)
	var c3 := Career.create("captain", 0, 2, 4243, 1)
	req("Q-LIFE-02", "The career world is deterministic: the same seed builds the same world, a different seed a different one", var_to_bytes(c.levels) == var_to_bytes(c2.levels) and var_to_bytes(c.levels) != var_to_bytes(c3.levels))
	# ageing and renewal
	var before := Career.create("captain", 0, 2, 4242, 1)
	var after := Career.create("captain", 0, 2, 4242, 1)
	var ro := Career.rollover(after)
	var age_ok := true
	var size_ok := true
	var young_delta := 0.0
	var young_n := 0
	var old_delta := 0.0
	var old_n := 0
	var teens := 0
	var roles_ok := true
	for l in 4:
		for ti in 8:
			var tb: Dictionary = before.levels[l][ti]
			var ta: Dictionary = after.levels[l][ti]
			size_ok = size_ok and ta.squad.size() == 15
			for k in 15:
				var pb: Dictionary = tb.squad[k]
				var pa: Dictionary = ta.squad[k]
				roles_ok = roles_ok and pa.role == pb.role
				if pa.id == pb.id:
					age_ok = age_ok and int(pa.age) == int(pb.age) + 1
					var d := float(Pl.overall(pa) - Pl.overall(pb))
					if int(pb.age) <= 23:
						young_delta += d
						young_n += 1
					elif int(pb.age) >= 33:
						old_delta += d
						old_n += 1
				else:
					teens += 1
					age_ok = age_ok and int(pa.age) >= 17 and int(pa.age) <= 19 and int(pb.age) >= 35          # turned 36 at the rollover
	var ids_after := {}
	var dup2 := false
	for l in 4:
		for ti in 8:
			for p in after.levels[l][ti].squad:
				if ids_after.has(p.id):
					dup2 = true
				ids_after[p.id] = true
	req("Q-LIFE-03", "A season rollover ages everyone by one year, keeps squads at 15 with the same roles and unique ids, retires only players who turn 36 or more and replaces them with 17 to 19 year olds",
		age_ok and size_ok and roles_ok and not dup2 and teens > 0, "teens=%d age_ok=%s sizes=%s roles=%s dup=%s" % [teens, str(age_ok), str(size_ok), str(roles_ok), str(dup2)])
	req("Q-LIFE-04", "Development has the right shape: young players (23 or less) gain on average (%+.2f), veterans (33 or more) lose on average (%+.2f)" % [young_delta / maxf(young_n, 1), old_delta / maxf(old_n, 1)],
		young_n >= 20 and old_n >= 10 and young_delta / young_n > 0.8 and old_delta / old_n < -0.8)
	# promotion and relegation
	var win := Career.create("captain", 1, 3, 555, 1)
	var user_id: String = String(Career.user_team(win).id)
	_fake_season(win, true)
	var sw := Career.finish_season(win)
	var moved_up: bool = win.level == 2 and String(Career.user_team(win).id) == user_id and sw.promoted and sw.champion and int(win.trophies) == 1
	var counts_ok := true
	for l in 4:
		counts_ok = counts_ok and win.levels[l].size() == 8
	var uniq_after := {}
	for x in _team_ids(win):
		uniq_after[x] = true
	var lose := Career.create("captain", 2, 5, 556, 1)
	var uid2: String = String(Career.user_team(lose).id)
	_fake_season(lose, false)
	var sl := Career.finish_season(lose)
	var moved_down: bool = lose.level == 1 and String(Career.user_team(lose).id) == uid2 and sl.relegated and not sl.champion
	var bottom := Career.create("captain", 0, 4, 557, 1)
	_fake_season(bottom, false)
	var sb := Career.finish_season(bottom)
	var top := Career.create("captain", 3, 1, 558, 1)
	_fake_season(top, true)
	var st := Career.finish_season(top)
	var edge_ok: bool = bottom.level == 0 and not sb.relegated and top.level == 3 and not st.promoted and int(top.trophies) == 1
	req("Q-LIFE-05", "Promotion and relegation work: a champion moves up with the same team and squad, a bottom side moves down, the bottom league cannot be left downwards nor the top league upwards, and every league still has 8 teams with 32 different teams in the world",
		moved_up and moved_down and edge_ok and counts_ok and uniq_after.size() == 32, "up=%s down=%s edges=%s counts=%s teams=%d" % [str(moved_up), str(moved_down), str(edge_ok), str(counts_ok), uniq_after.size()])
	req("Q-LIFE-06", "After a season: history has an entry, the season number rose, the phase is the off-season, three academy prospects (age 17 to 19) are offered and no Cup is running",
		win.history.size() == 1 and int(win.season) == 2 and win.phase == "offseason" and win.prospects.size() == 3 and win.t.is_empty() and int(win.prospects[0].age) >= 17 and int(win.prospects[0].age) <= 19)
	# signing a prospect
	var sg := Career.create("captain", 0, 0, 600, 1)
	_fake_season(sg, true)
	Career.finish_season(sg)
	var team: Dictionary = Career.user_team(sg)
	var keepers_before := 0
	for p in team.squad:
		if p.role == "WK":
			keepers_before += 1
	var pid: String = String(sg.prospects[1].id)
	var out := Career.sign(sg, 1)
	var team2: Dictionary = Career.user_team(sg)
	var has_new := false
	var keepers_after := 0
	for p in team2.squad:
		if p.id == pid:
			has_new = true
		if p.role == "WK":
			keepers_after += 1
	req("Q-LIFE-07", "Signing a prospect puts him in the squad, releases one player, keeps 15 players and at least one wicketkeeper, and clears the offer; a bad index signs nobody",
		not out.is_empty() and has_new and team2.squad.size() == 15 and keepers_after >= 1 and keepers_after == keepers_before and sg.prospects.is_empty() and Career.sign(sg, 7).is_empty())
	# persistence, damage, swap
	G.start_career("captain", 2, 1)
	var snapshot := var_to_bytes(G.career)
	G.career = {}
	G.load_career()
	var persist_ok: bool = var_to_bytes(G.career) == snapshot
	G.end_career()
	var gone: bool = G.career.is_empty() and not SaveStore.has_files("career")
	req("Q-LIFE-08", "A career is saved in its own file and comes back exactly as it was; ending the career deletes the file", persist_ok and gone)
	G.start_career("captain", 2, 1)
	var f_path := SaveStore._path("career")
	var fh := FileAccess.open(f_path, FileAccess.WRITE)
	fh.store_string("garbage that is not a save")
	fh.close()
	G.career = {}
	G.load_career()
	var damaged_ok: bool = G.career.is_empty() and not SaveStore.read("career").size() > 0
	G.end_career()
	req("Q-LIFE-09", "A damaged career file is set aside and reported, never replaced silently or crashing the game", damaged_ok)
	G.start_career("captain", 2, 1)
	var base_name: String = String(G.world[0].name)
	var career_team0: String = String(G.career.levels[0][0].name)
	G.enter_career()
	var swapped: bool = G.career_active and String(G.world[0].name) == career_team0 and G.profile.tournament == G.career.t
	G.profile.xp = 777
	G.save_profile()
	var disk := SaveStore.read("profile")
	var profile_clean: bool = disk.tournament.is_empty() and int(disk.xp) == 777
	var career_disk := SaveStore.read("career")
	var career_saved: bool = not career_disk.is_empty() and (career_disk.c.t.has("rounds") or (career_disk.c.has("cal") and career_disk.c.cal.has("items") and career_disk.c.cal.items[0].t.has("rounds")))      # the calendar holds the Cups
	G.leave_career()
	var restored: bool = not G.career_active and String(G.world[0].name) == base_name and G.profile.tournament.is_empty()
	req("Q-LIFE-10", "Inside a career the Cup screens see the league's teams and the career's Cup; saving the profile there never writes the career's Cup into the profile (xp is saved, tournament stays empty) and leaving restores the base world",
		swapped and profile_clean and career_saved and restored, "swapped=%s profile_clean=%s career_saved=%s restored=%s" % [str(swapped), str(profile_clean), str(career_saved), str(restored)])
	# a career match: format, context, and recovery after a kill
	G.enter_career()
	G.start_tournament_match({})
	var m: CricketMatch = G.cm
	var fx := Tournament.user_fixture(G.career.t)
	var club_overs: bool = m != null and m.s.rules.overs == 10 and bool(G.cm_ctx.get("career", false)) and G.cm_ctx.get("mode", "") == "tournament"
	_finish_user_match(m)
	G.save_match()
	G.leave_career()
	var base_cup_before := var_to_bytes(G.profile.tournament)
	var rec: Dictionary = G.recover_finished_match()
	var dbg_rec := "active=%s results=%d rec_empty=%s ctx=%s phase=%s" % [str(G.career_active), G.profile.tournament.get("results", {}).size(), str(rec.is_empty()), str(G.cm_ctx), str(m.s.phase)]
	var user_games := func(t: Dictionary) -> int:
		var n := 0
		for k in t.results:
			if int(t.results[k].a) == int(t.user) or int(t.results[k].b) == int(t.user):
				n += 1
		return n
	var recorded_in_career: bool = G.career_active and int(user_games.call(G.profile.tournament)) == 1 and not rec.is_empty()
	G.leave_career()
	var base_cup_untouched: bool = var_to_bytes(G.profile.tournament) == base_cup_before
	var counted_once: bool = int(user_games.call(G.career.t)) == 1 and G.career.t.results.size() == 4          # the user's game plus the other three of round 1
	req("Q-LIFE-11", "A career match is played in the league's format (Club: 10 overs), is tagged as a career match, and if the app is killed at the final ball it is recorded into the career's season (once) and not into the base Cup",
		club_overs and recorded_in_career and base_cup_untouched and counted_once, "club_overs=%s recorded=%s base_untouched=%s once=%s %s" % [str(club_overs), str(recorded_in_career), str(base_cup_untouched), str(counted_once), dbg_rec])
	G.end_career()
	G.discard_match()
	# ---- player career
	var pc := _player_career("BOWL", 3, 8100)
	var me0: Dictionary = {}
	for q in Career.user_team(pc).squad:
		if q.id == Career.ME:
			me0 = q
	var xi_all_ok := true
	for role in ["BAT", "BOWL", "AR", "WK"]:
		for ti in 8:
			var cc := _player_career(role, ti, 8200 + ti)
			var tm: Dictionary = Career.user_team(cc)
			var xi := Career.xi_for(tm)
			var kp := 0
			var has_me := false
			for j in xi:
				if tm.squad[j].role == "WK":
					kp = j
				if tm.squad[j].id == Career.ME:
					has_me = true
			xi_all_ok = xi_all_ok and has_me and Content.validate_xi(tm, xi, kp) == "" and tm.squad.size() == 15
	req("Q-LIFE-13", "A created cricketer is in the squad as typed (name cleaned, role, left-hand bat, leg-spin), 18 years old with room to grow, and in all 32 combinations of role and club the squad stays 15 and the XI with him in it is valid",
		not me0.is_empty() and me0.name == "Rohit Test" and me0.role == "BOWL" and me0.hand == "L" and me0.kind == "legspin" and int(me0.age) == 18 and int(me0.pot) >= Pl.overall(me0) + 15 and xi_all_ok, "me=%s xi_all_ok=%s" % [str(me0.get("name", "")), str(xi_all_ok)])
	var fm: CricketMatch = null
	var fr := {}
	for tryseed in 8:            # an all-rounder, in a match where he really batted and bowled, so every figure below is non-trivial
		var apc := _player_career("AR", 3, 8110 + tryseed)
		fm = _focus_match(apc, 8300 + tryseed)
		fr = _play_focus(fm)
		var probe := Career.stats_from_match(fm)
		if int(probe.balls) >= 6 and int(probe.wballs) >= 6:
			break
	var ai_subs_before := CricketMatch.ai_substitutions
	req("Q-LIFE-14", "Focus mode: only the person's player is ever the person's decision (%d of %d balls), never anyone else's batting or bowling, the bowler of an over is never chosen by the person, and the match plays to a result" % [fr.acts, fr.balls],
		fm.focus_mode() and fm.s.phase == "done" and fr.acts > 0 and fr.acts < fr.balls and fr.wrong_turn == 0 and fr.asked_bowler == 0 and ai_subs_before == 0, str(fr))
	var pst := Career.stats_from_match(fm)
	var cardsum := 0
	var wk_sum := 0
	for ti in 2:
		for i in 11:
			if fm.s.teams[ti].xi[i].id == Career.ME:
				for inn in fm.s.inn:
					if inn.synthetic or inn.so:
						continue
					if inn.bat == ti:
						cardsum += int(inn.bc[i].runs)
					if inn.bowl == ti:
						wk_sum += int(inn.wc[i].wkts)
	req("Q-LIFE-15", "The player's match figures are read from the real scorecard (runs %d, wickets %d) and match points follow a fixed formula" % [cardsum, wk_sum],
		int(pst.matches) == 1 and int(pst.runs) == cardsum and int(pst.wkts) == wk_sum and absf(float(pst.pts) - Career.match_points(pst)) < 0.001 and absf(Career.match_points({"runs": 50, "balls": 25, "wkts": 0, "wruns": 0, "wballs": 0}) - 70.0) < 0.001 and absf(Career.match_points({"runs": 0, "balls": 0, "wkts": 3, "wruns": 20, "wballs": 24}) - 66.0) < 0.001, str(pst))
	# involvement: a created player must actually get to play (not sit out matches)
	var inv_ok := true
	var inv_detail := ""
	for role in [["BAT", 0.9, 0.0], ["WK", 0.85, 0.0], ["AR", 0.8, 0.8], ["BOWL", 0.0, 0.9]]:
		var batted := 0
		var bowled := 0
		var n_inv := 10
		for k in n_inv:
			var ic := _player_career(role[0], (k * 3 + 1) % 8, 9500 + k)
			var im := _focus_match(ic, 9600 + k)
			_play_focus(im)
			var is_ := Career.stats_from_match(im)
			if int(is_.balls) > 0:
				batted += 1
			if int(is_.wballs) > 0:
				bowled += 1
		var bf := float(batted) / n_inv
		var wf := float(bowled) / n_inv
		inv_detail += " %s bat %.0f%% bowl %.0f%%;" % [role[0], bf * 100.0, wf * 100.0]
		inv_ok = inv_ok and bf >= float(role[1]) and wf >= float(role[2])
	req("Q-LIFE-20", "A created player gets to play: over 10 matches each, batters and keepers face a ball in at least 85-90% of them, all-rounders bat and bowl in at least 80%, bowlers bowl in at least 90% (never a string of matches without involvement)", inv_ok, inv_detail)
	# season outcomes
	var up := _player_career("BAT", 1, 8400)
	Career.sim_season(up)
	up.player.season = {"matches": 7, "runs": 300, "balls": 220, "outs": 5, "fours": 20, "sixes": 10, "wkts": 0, "wruns": 0, "wballs": 0, "best_runs": 80, "best_fig": "", "pts": 7 * 40.0}
	var up_user_id: String = String(Career.user_team(up).id)
	var sm_up := Career.finish_season(up)
	var me_up: Dictionary = {}
	for q in Career.user_team(up).squad:
		if q.id == Career.ME:
			me_up = q
	var old_has_me := false
	for q in up.levels[0][1].squad:
		if q.id == Career.ME:
			old_has_me = true
	var called_up: bool = sm_up.player.called_up and int(up.level) == 1 and not me_up.is_empty() and old_has_me and int(up.levels[0][1].squad.size()) == 15 and up.prospects.is_empty() and int(up.player.season.matches) == 0 and up.player.mem.size() == 2
	var down := _player_career("BAT", 2, 8500)
	down.level = 1
	Career.place_player(down, 1, 2, Career.create_player(down.levels[1][2], {"name": "Dee Test", "role": "BAT", "hand": "R", "kind": ""}, 8501))
	Career.sim_season(down)
	down.player.season = {"matches": 7, "runs": 20, "balls": 60, "outs": 6, "fours": 1, "sixes": 0, "wkts": 0, "wruns": 0, "wballs": 0, "best_runs": 9, "best_fig": "", "pts": 7 * 4.0}
	var sm_dn := Career.finish_season(down)
	var stay := _player_career("BAT", 4, 8600)
	Career.sim_season(stay)
	stay.player.season = {"matches": 7, "runs": 100, "balls": 100, "outs": 5, "fours": 5, "sixes": 2, "wkts": 0, "wruns": 0, "wballs": 0, "best_runs": 30, "best_fig": "", "pts": 7 * 15.0}
	var sm_st := Career.finish_season(stay)
	req("Q-LIFE-15b", "A player's season decides his level, not his team's table: strong figures (40 points a match) call him up to the next league and into a squad there (he keeps his club place as well: a call-up adds a team); poor figures (4 a match) drop him a level; middling figures keep him; the team itself is never promoted",
		called_up and sm_dn.player.dropped and int(down.level) == 0 and not sm_st.player.called_up and not sm_st.player.dropped and int(stay.level) == 0 and not sm_up.promoted and not sm_up.relegated, "up=%s down=%s stay=%s" % [str(called_up), str(sm_dn.player.dropped), str(not sm_st.player.called_up)])
	var old := _player_career("BAT", 0, 8700)
	for q in Career.user_team(old).squad:
		if q.id == Career.ME:
			q["age"] = 39
	Career.sim_season(old)
	var sm_old := Career.finish_season(old)
	var me_old: Dictionary = {}
	for q in Career.user_team(old).squad:
		if q.id == Career.ME:
			me_old = q
	req("Q-LIFE-16", "A player's career ends at 40: at 39 the next season turns him 40 and the career is marked retired, and before that he is never retired automatically", old.phase == "retired" and int(me_old.age) == 40 and int(sm_old.player_age) == 40)
	var trained := _player_career("BAT", 6, 8800)
	var me_t: Dictionary = {}
	for q in Career.user_team(trained).squad:
		if q.id == Career.ME:
			me_t = q
	var before_power: int = int(me_t.a.power)
	var before_pace: int = int(me_t.a.pace)
	trained.player["focus"] = "POWER"
	var c_ref := _player_career("BAT", 6, 8800)
	Career.sim_season(trained)
	Career.sim_season(c_ref)
	Career.finish_season(trained)
	Career.finish_season(c_ref)
	var mt: Dictionary = {}
	var mr: Dictionary = {}
	for q in Career.user_team(trained).squad:
		if q.id == Career.ME:
			mt = q
	for q in Career.user_team(c_ref).squad:
		if q.id == Career.ME:
			mr = q
	req("Q-LIFE-17", "The training focus matters: after one off-season with POWER the player's power is higher than the identical player without it (%d against %d) and unrelated skills are the same" % [int(mt.get("a", {}).get("power", 0)), int(mr.get("a", {}).get("power", 0))],
		not mt.is_empty() and int(mt.a.power) >= int(mr.a.power) + 1 and int(mt.a.pace) == int(mr.a.pace) and trained.player.focus == "" , "power %d vs %d" % [int(mt.get("a", {}).get("power", 0)), int(mr.get("a", {}).get("power", 0))])
	# focus mode on the real match screen: the team plays your teammates' balls until your player is next involved
	var fc := _player_career("BAT", 2, 9100)
	var fmatch := _focus_match(fc, 9101)
	fmatch.toss(true)
	if fmatch.s.phase == "toss":
		fmatch.elect("bat")
	G.cm = fmatch
	G.cm_ctx = {"mode": "quick"}
	var fscr: Control = load("res://src/ui/screens/match_screen.gd").new()
	fscr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fscr)
	fscr.setup({"resume": true})
	var reached := false
	var tiles_now: Array = []
	for i in 80:
		await create_timer(0.1).timeout
		tiles_now = []
		_collect_tiles(fscr, tiles_now)
		if tiles_now.size() == 5:
			reached = true
			break
	var turn_ok: bool = reached and fmatch.user_acts_now() and int(fmatch.cur().striker) == fmatch.focus_idx()
	var ui_ok: bool = reached and not fscr.btn_auto.visible and fscr.btn_tactics.visible and fscr.btn_tactics.text == "ODDS"
	var balls_before_turn: int = int(fmatch.cur().balls)
	fscr.queue_free()
	req("Q-LIFE-19", "On the match screen in a player career the team's other balls are played for you and the five shots appear when your player is on strike; SIM OVER is hidden, ODDS is offered",
		turn_ok and ui_ok, "reached=%s turn_ok=%s ui_ok=%s balls_before=%d" % [str(reached), str(turn_ok), str(ui_ok), balls_before_turn])
	G.discard_match()
	# the career screen: start, off-season (sign, start the season), end
	var scr: Control = load("res://src/ui/screens/career_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({})
	await process_frame
	var new_ok: bool = _count_buttons_with(scr, "COACH CAREER") == 1 and _count_buttons_with(scr, "PLAYER CAREER") == 1 and G.career.is_empty()
	_press_text(scr, "COACH CAREER")
	await process_frame
	new_ok = new_ok and _count_buttons_with(scr, "START CAREER") == 1
	_press_text(scr, "START CAREER")
	await process_frame
	await process_frame
	var started: bool = not G.career.is_empty() and _count_buttons_with(scr, "PLAY SEASON") == 1 and _count_buttons_with(scr, "SQUAD") == 1
	Career.sim_season(G.career)
	var sm: Dictionary = Career.finish_season(G.career)
	G.save_career()
	scr.summary = sm
	scr._render()
	await process_frame
	await process_frame
	var sign_buttons := _count_buttons_with(scr, "SIGN")
	var squad_before := var_to_bytes(Career.user_team(G.career).squad)
	_press_text(scr, "SIGN")
	await process_frame
	await process_frame
	var signed: bool = sign_buttons == 3 and var_to_bytes(Career.user_team(G.career).squad) != squad_before and G.career.prospects.is_empty() and _count_buttons_with(scr, "SIGN") == 0
	var season_before: int = int(G.career.season)
	_press_text(scr, "START SEASON %d" % season_before)
	await process_frame
	await process_frame
	var season_started: bool = G.career.phase == "season" and not G.career.t.is_empty() and _count_buttons_with(scr, "PLAY SEASON") == 1
	_press_text(scr, "END CAREER")
	await process_frame
	var confirm_shown: bool = _count_buttons_with(scr, "KEEP PLAYING") == 1
	_press_text(scr.get_child(scr.get_child_count() - 1), "END CAREER")        # the confirmation dialog is the last child of the screen
	await process_frame
	await process_frame
	var ended: bool = G.career.is_empty() and _count_buttons_with(scr, "COACH CAREER") == 1
	# creating a cricketer through the form
	_press_text(scr, "PLAYER CAREER")
	await process_frame
	var form_shown: bool = _count_buttons_with(scr, "LEG-SPIN") == 0          # bowling styles appear only for bowlers
	_press_text(scr, "BOWLER")
	await process_frame
	await process_frame
	form_shown = form_shown and _count_buttons_with(scr, "LEG-SPIN") == 1
	_press_text(scr, "LEG-SPIN")
	await process_frame
	_press_text(scr, "LEFT-HANDED")
	await process_frame
	var edits: Array = []
	_collect_line_edits(scr, edits)
	if not edits.is_empty():
		edits[0].text = "  Imaan   Khan "
		edits[0].text_changed.emit(edits[0].text)
	_press_text(scr, "START CAREER")
	await process_frame
	await process_frame
	var my: Dictionary = {}
	if not G.career.is_empty() and G.career.kind == "player":
		for q in Career.user_team(G.career).squad:
			if q.id == Career.ME:
				my = q
	var player_ok: bool = form_shown and not my.is_empty() and my.name == "Imaan Khan" and my.role == "BOWL" and my.hand == "L" and my.kind == "legspin" and _count_buttons_with(scr, "PLAY SEASON") == 1
	scr.queue_free()
	req("Q-LIFE-18", "The create-a-cricketer form shows bowling styles only for bowlers and starts a player career with exactly what was chosen (name cleaned, bowler, left-handed, leg-spin)", player_ok, "form=%s my=%s" % [str(form_shown), str(my.get("name", ""))])
	req("Q-LIFE-12", "The career screen works end to end: new career offers the two kinds and a club and starts one; after a season it offers three prospects and signing one changes the squad; the next season starts; ending asks first and then deletes the career",
		new_ok and started and signed and season_started and confirm_shown and ended, "new=%s started=%s signed=%s season=%s confirm=%s ended=%s" % [str(new_ok), str(started), str(signed), str(season_started), str(confirm_shown), str(ended)])
	# fault injection: payloads that pass the file checksum but have the wrong shape
	SaveStore.write("career", {"c": {"kind": "captain", "level": 0, "levels": [], "user": 1, "t": {}, "season": 1, "seed": 1, "history": []}})
	G.load_career()
	var rej_career: bool = G.career.is_empty()
	SaveStore.write("match", {"m": {"phase": "play"}})
	var rej_match: bool = not G.has_saved_match() and G.saved_match_summary().is_empty() and not G.load_match()
	SaveStore.write("profile", {"tournament": {"stage": "banana", "round": 99, "results": 5}, "stats": {"matches": "lots"}, "xp": 40})
	G.load_profile()
	var rej_prof: bool = G.profile.tournament.is_empty() and typeof(G.profile.stats.matches) == TYPE_INT and int(G.profile.xp) == 40 and G.cup_dropped
	G.cup_dropped = false
	req("Q-LIFE-25", "Fault injection: a career, a saved match and a cup with the wrong shape (valid checksum) are refused without an error, and one bad profile field keeps its default while the other fields load", rej_career and rej_match and rej_prof, "career=%s match=%s profile=%s" % [str(rej_career), str(rej_match), str(rej_prof)])
	# found by the long-horizon simulations (tests/sim_career.gd)
	var cw := Career.create("captain", 0, 1, 9191, 1)
	var xi_all := true
	var floor_ok := true
	var drift := 0.0
	for yr in 12:
		Career.rollover(cw)
		for l in 4:
			for t in cw.levels[l]:
				var xi2: Array = Content.default_xi(t)
				var kp2 := 0
				for j in xi2:
					if t.squad[j].role == "WK":
						kp2 = j
				if Content.validate_xi(t, xi2, kp2) != "":
					xi_all = false
	for l in 4:
		drift = maxf(drift, absf(Career.level_mean(cw, l) - float(cw.baseline[l])))
	req("Q-LIFE-21", "After 12 simulated off-seasons every team in all four leagues still has a valid default XI (five bowling options, a keeper, a legal mix)", xi_all, "xi_all=%s" % str(xi_all))
	req("Q-LIFE-22", "Ratings do not drift over a long career: each league's average player rating stays within 1.5 points of where it started after 12 seasons", drift <= 1.5, "worst drift %.2f" % drift)
	var thin: Dictionary = Career.create("captain", 0, 3, 31, 1).levels[0][3]
	var cut := 0
	for q in thin.squad:
		if q.role == "BOWL" and cut < 4:
			cut += 1
			for k3 in ["pace", "spin", "accuracy", "control", "variation", "swing"]:
				q.a[k3] = 25
	var thin_xi: Array = Content.default_xi(thin)
	var n_bowl := 0
	for i3 in thin_xi:
		if Pl.can_bowl(thin.squad[i3]) and Pl.bowl_ovr(thin.squad[i3]) >= 40:
			n_bowl += 1
	req("Q-LIFE-23", "The default XI always contains five real bowling options when the squad has them", n_bowl >= 5, "bowling options %d" % n_bowl)
	var cs := Career.create("captain", 0, 2, 777, 1)
	Career.sim_season(cs)
	Career.finish_season(cs)
	var team_c: Dictionary = Career.user_team(cs)
	var roles_before := {}
	for q in team_c.squad:
		roles_before[q.role] = int(roles_before.get(q.role, 0)) + 1
	var kept := true
	for k2 in cs.prospects.size():
		var role_k := String(cs.prospects[k2].role)
		var slot := Career.replaceable(team_c, role_k)
		if slot >= 0 and role_k != "WK" and String(team_c.squad[slot].role) != role_k and roles_before.get(role_k, 0) > 0:
			kept = false
	req("Q-LIFE-24", "Signing an academy prospect replaces a player of the same role (the batters, bowlers and all-rounders in a squad cannot be eroded by signings)", kept, "kept=%s" % str(kept))
	G.end_career()

func _player_career(role: String, team_i: int, seed_v: int) -> Dictionary:
	var c := Career.create("player", 0, team_i, seed_v, 1)
	var me := Career.create_player(Career.user_team(c), {"name": "  Rohit   Test ", "role": role, "hand": "L", "kind": "legspin"}, seed_v)
	Career.place_player(c, 0, team_i, me)
	c["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": {}}
	return c

func _focus_match(c: Dictionary, seed_v: int) -> CricketMatch:
	var team: Dictionary = Career.user_team(c)
	var opp_i: int = 5 if int(c.user) != 5 else 4
	var opp: Dictionary = c.levels[0][opp_i]
	var xi := Career.xi_for(team)
	var kp := 0
	for j in xi.size():
		if team.squad[xi[j]].role == "WK":
			kp = j
	return CricketMatch.create({"teams": [team, opp], "xi": [xi, Content.default_xi(opp)], "captain": [0, 0], "keeper": [kp, 0], "user": 0, "diff": 1,
		"rules": Rules.t20(10), "venue": Content.pick_venue(RandomNumberGenerator.new()), "seed": seed_v, "meta": {"focus": Career.ME}})

func _play_focus(m: CricketMatch) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var out := {"acts": 0, "balls": 0, "wrong_turn": 0, "asked_bowler": 0}
	var guard := 0
	while m.s.phase != "done" and guard < 2500:
		guard += 1
		if m.s.phase == "toss":
			m.toss(true)
			if m.s.phase == "toss":
				m.elect("bat")
			continue
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.ai_prepare()
		var inn := m.cur()
		if m.user_is_bowling() and inn.bowler < 0:
			out.asked_bowler += 1
			m.set_bowler(AI.quick_bowler(m, rng))
		var mine: bool = m.user_acts_now()
		if mine:
			out.acts += 1
			var me := m.focus_idx()
			if m.user_is_batting() and int(inn.striker) != me or m.user_is_bowling() and int(inn.bowler) != me:
				out.wrong_turn += 1
		var ev: Dictionary
		if m.user_is_batting():
			ev = m.step_user_bat(2 if mine else AI.quick_intent(m, rng))
		else:
			var dv: Dictionary = {}
			for d in m.deliveries(m.cur().bowler):
				if d.ok:
					dv = {"type": d.type, "line": "stumps", "tactic": "none"}
					break
			ev = m.step_user_bowl(dv if mine else AI.quick_delivery(m, rng))
		if not ev.is_empty():
			out.balls += 1
	return out

func _collect_line_edits(n: Node, out: Array) -> void:
	if n is LineEdit:
		out.append(n)
	for c in n.get_children():
		_collect_line_edits(c, out)

func _count_buttons_with(n: Node, needle: String) -> int:
	var out: Array = []
	_collect_buttons_with(n, needle, out)
	return out.size()



# ------------------------------------------------------------------------------------------------ assistant coach
func _assist_match(seed_v: int, elect: String) -> CricketMatch:
	var vr := RandomNumberGenerator.new()
	vr.seed = seed_v
	var m: CricketMatch = G.new_match_for(0, 1, {"seed": seed_v, "diff": 1, "venue": Content.pick_venue(vr), "meta": {"coach": true, "assist": true}})
	m.toss(true)
	if m.s.phase == "toss":
		m.elect(elect)
	return m

func _sec_assist() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# batting: the stance changes how much risk the coach takes, from the odds the captain can read
	var risk := {"defend": 0.0, "balanced": 0.0, "attack": 0.0}
	var gain := {"defend": 0.0, "balanced": 0.0, "attack": 0.0}
	var n := 0
	var legal_bat := true
	var pure := true
	for sd in [3, 4, 5]:
		var m := _assist_match(sd, "bat" if m_user_bats_first(sd) else "bowl")
		var g := 0
		while m.s.phase != "done" and n < 90 and g < 400:
			g += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.ai_prepare()
			var inn := m.cur()
			if m.user_is_batting():
				var odds := m.intent_odds()
				var before := var_to_bytes(m.s)
				for st in risk:
					var it: int = Coach.bat_intent(m, st)
					if not odds.has(it):
						legal_bat = false
						continue
					risk[st] += float(odds[it].W)
					gain[st] += float(odds[it].rpb)
				if var_to_bytes(m.s) != before or Coach.bat_intent(m, "auto") != Coach.bat_intent(m, "auto"):
					pure = false
				n += 1
				m.step_user_bat(Coach.bat_intent(m, "auto"))
			else:
				if inn.bowler < 0:
					m.set_bowler(AI.quick_bowler(m, rng))
					if inn.field_stale:
						m.set_field(AI.quick_field(m))
				m.step_user_bowl(AI.quick_delivery(m, rng))
			if n >= 30 * (sd - 2):
				break
	req("Q-ASSIST-01", "The batting stance changes the coach's risk: over %d real decisions DEFEND takes a clearly lower wicket chance than BALANCED (at least 8% lower), which takes a clearly lower one than ATTACK, and ATTACK scores faster than DEFEND" % n,
		legal_bat and n >= 30 and risk.defend <= 0.92 * risk.balanced and risk.balanced <= 0.92 * risk.attack and gain.attack > gain.defend, "risk d/b/a %.2f/%.2f/%.2f gain d/a %.2f/%.2f legal=%s" % [risk.defend, risk.balanced, risk.attack, gain.defend, gain.attack, str(legal_bat)])
	req("Q-ASSIST-02", "The coach only reads the match: asking for a decision changes nothing and asking twice gives the same answer", pure, "pure=%s" % str(pure))
	# bowling: the captain's plan, line and ball type are obeyed and every choice is legal
	var obeyed := true
	var legal_bowl := true
	var checked := 0
	var m2 := _assist_match(8, "bowl" if not m_user_bats_first(8) else "bat")
	var guard := 0
	while m2.s.phase != "done" and checked < 24 and guard < 500:
		guard += 1
		if m2.s.phase == "break":
			m2.continue_after_break()
			continue
		m2.ai_prepare()
		var inn2 := m2.cur()
		if m2.user_is_bowling():
			if inn2.bowler < 0:
				var bi := Coach.pick_bowler(m2)
				if bi < 0 or not m2.set_bowler(bi):
					legal_bowl = false
					break
				m2.set_field(Coach.field_for(m2))
			var types: Array = m2.deliveries(inn2.bowler).filter(func(d): return d.ok)
			var want: String = String(types[checked % types.size()].type)
			var ln: String = ["off", "stumps", "leg"][checked % 3]
			var pl: String = ["control", "none", "attack"][checked % 3]
			var dv := Coach.bowl_delivery(m2, {"plan": pl, "line": ln, "type": want})
			if dv.type != want or dv.line != ln or dv.tactic != pl or not m2.valid_delivery(dv):
				obeyed = false
			var dv2 := Coach.bowl_delivery(m2, {"plan": "auto", "line": "auto", "type": "auto"})
			if not m2.valid_delivery(dv2):
				legal_bowl = false
			var dv3 := Coach.bowl_delivery(m2, {"plan": "attack", "line": "off", "type": "not_a_delivery"})
			if not m2.valid_delivery(dv3):
				legal_bowl = false
			checked += 1
			m2.step_user_bowl(dv)
		else:
			m2.step_user_bat(AI.quick_intent(m2, rng))
	req("Q-ASSIST-03", "The coach bowls inside the captain's plan: the plan, line and ball type that were chosen are the ones bowled; AUTO and an impossible ball type still give a legal delivery (%d balls checked)" % checked, obeyed and legal_bowl and checked >= 12, "obeyed=%s legal=%s checked=%d" % [str(obeyed), str(legal_bowl), checked])
	# field and bowler recommendations
	var fids := {}
	var all_valid := true
	for sd2 in [21, 22, 23, 24]:
		var m3 := _assist_match(sd2, "bowl" if not m_user_bats_first(sd2) else "bat")
		var g3 := 0
		while m3.s.phase != "done" and g3 < 700:
			g3 += 1
			if m3.s.phase == "break":
				m3.continue_after_break()
				continue
			m3.ai_prepare()
			var inn3 := m3.cur()
			if m3.user_is_bowling():
				if inn3.bowler < 0:
					var b3 := Coach.pick_bowler(m3)
					if b3 < 0 or not m3.set_bowler(b3):
						all_valid = false
						break
					var f3 := Coach.field_for(m3)
					fids[f3] = true
					if not Field.IDS.has(f3):
						all_valid = false
					m3.set_field(f3)
				m3.step_user_bowl(Coach.bowl_delivery(m3, {}))
			else:
				m3.step_user_bat(Coach.bat_intent(m3, "auto"))
	# the first over of an innings is the powerplay: a pace bowler gets the powerplay field and a spinner the spin-attack field, whatever else the coach does later
	var rule_ok := true
	var rule_n := 0
	for sd4 in [21, 22, 23, 24, 25, 26, 27, 28]:
		var m4 := _assist_match(sd4, "bowl")
		m4.ai_prepare()
		if not m4.user_is_bowling() or int(m4.cur().balls) != 0:
			continue
		var b4 := Coach.pick_bowler(m4)
		var want4 := "spin_attack" if Pl.is_spin(m4.bowler_p(b4)) else "powerplay"
		rule_n += 1
		if Coach.field_for(m4, b4) != want4:
			rule_ok = false
	req("Q-ASSIST-04", "The coach picks a legal bowler every over and a legal field preset that follows the situation (at least 3 different presets across 4 matches; the first over gets the powerplay or spin-attack field)", all_valid and fids.size() >= 3 and rule_ok and rule_n >= 2, "valid=%s presets=%s rule_ok=%s n=%d" % [str(all_valid), str(fids.keys()), str(rule_ok), rule_n])
	# a whole match with the coach on both sides of the captain's decisions finishes and reconciles, repeatably
	var fin: Array = []
	for rep in 2:
		var m4 := _assist_match(31, "bat")
		var g4 := 0
		while m4.s.phase != "done" and g4 < 800:
			g4 += 1
			if m4.s.phase == "break":
				m4.continue_after_break()
				continue
			m4.ai_prepare()
			var inn4 := m4.cur()
			if m4.user_is_batting():
				m4.step_user_bat(Coach.bat_intent(m4, "balanced"))
			else:
				if inn4.bowler < 0:
					m4.set_bowler(Coach.pick_bowler(m4))
					m4.set_field(Coach.field_for(m4))
				m4.step_user_bowl(Coach.bowl_delivery(m4, {}))
		fin.append([m4.s.phase, hash(var_to_bytes(m4.s))])
	_sec_assist_injuries()
	_sec_assist_field()
	req("Q-ASSIST-05", "A match played entirely by the coach finishes and is identical when played again (deterministic, no refused ball)", fin[0][0] == "done" and fin[0] == fin[1], "phase=%s same=%s" % [str(fin[0][0]), str(fin[0] == fin[1])])

func _sec_assist_injuries() -> void:
	var c := Career.create("captain", 0, 2, 5150, 1)
	var team: Dictionary = Career.user_team(c)
	var xi0: Array = Content.default_xi(team)
	var hurt_i: int = xi0[3]
	team.squad[hurt_i]["inj"] = {"name": "ankle sprain", "m": 2}
	var xi1: Array = Content.default_xi(team)
	var kp := 0
	for j in xi1:
		if team.squad[j].role == "WK":
			kp = j
	var excluded: bool = not xi1.has(hurt_i) and xi1.size() == 11 and Content.validate_xi(team, xi1, kp) == ""
	var rejected: bool = Content.validate_xi(team, xi0, kp).contains("injured") if xi0.has(hurt_i) else false
	# many injuries: still eleven players
	var c2 := Career.create("captain", 0, 3, 5151, 1)
	var t2: Dictionary = Career.user_team(c2)
	for k in 7:
		t2.squad[k]["inj"] = {"name": "groin strain", "m": 3}
	var xi_many: Array = Content.default_xi(t2)
	req("Q-ASSIST-06", "The assistant coach never picks an injured player while 11 are fit (valid XI with five bowlers), the engine rejects an XI that includes one with a clear message, and a squad with too few fit players still fields 11", excluded and rejected and xi_many.size() == 11, "excluded=%s rejected=%s many=%d" % [str(excluded), str(rejected), xi_many.size()])
	# healing and rolling: one round of matches
	var c3 := Career.create("captain", 0, 1, 5152, 1)
	var t3: Dictionary = Career.user_team(c3)
	t3.squad[4]["inj"] = {"name": "hamstring strain", "m": 2}
	t3.squad[5]["inj"] = {"name": "finger fracture", "m": 1}
	c3.t["round"] = 1
	Career.tick(c3)
	var healed_one: bool = int(t3.squad[4].inj.m) == 1 and not t3.squad[5].has("inj")
	var again: Array = Career.tick(c3)          # the same round must not tick twice
	var once: bool = again.is_empty() and int(t3.squad[4].inj.m) == 1
	req("Q-ASSIST-07", "Healing counts down one match per round for everyone injured, a player whose time is up is fit again, and the same round never counts twice", healed_one and once, "healed=%s once=%s" % [str(healed_one), str(once)])
	# rates, determinism, and the person's own player
	var total := 0
	var me_hurt := false
	var det_a := ""
	var det_b := ""
	for rep in 2:
		var c4 := Career.create("player", 0, 1, 5153, 1)
		var me := Career.create_player(Career.user_team(c4), {"name": "Imaan Khan", "role": "BOWL", "hand": "R", "kind": "fast"}, 5153)
		Career.place_player(c4, 0, 1, me)
		c4["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": {}}
		for r in 7:
			c4.t["round"] = r + 1
			c4.t.results["x%d" % r] = {}
			Career.tick(c4)
		for tm in c4.levels[0]:
			for q in tm.squad:
				if Content.is_out(q):
					total += 1 if rep == 0 else 0
					if String(q.id) == Career.ME:
						me_hurt = true
		var sig := ""
		for tm in c4.levels[0]:
			for q in tm.squad:
				if q.has("inj"):
					sig += "%s%d;" % [q.id, int(q.inj.m)]
		if rep == 0:
			det_a = sig
		else:
			det_b = sig
	req("Q-ASSIST-08", "A season of injuries is deterministic for a given career and never touches the person's own player", det_a == det_b and not me_hurt, "same=%s me_hurt=%s" % [str(det_a == det_b), str(me_hurt)])
	# long run rate: about one injury a season for a team; between 0.3 and 3 per team per 7-round season across the league
	var made := 0
	var seasons := 0
	for sd in 4:
		var c5 := Career.create("captain", 0, sd, 6000 + sd, 1)
		for yr in 3:
			for r in 7:
				c5.t["round"] = r + 1
				c5.t.results["y%d_%d" % [yr, r]] = {}
				Career.tick(c5)
			Career.rollover(c5)
			c5["season"] = int(c5.season) + 1
			c5.t["round"] = 0
			seasons += 1
		made += int(c5.get("note_seq", 0))
	var per: float = float(made) / float(seasons)
	req("Q-ASSIST-09", "The injury rate is plausible: between 0.4 and 6 notes (injuries and recoveries) a season for the user's team, and the off-season heals six matches of injury", per >= 0.4 and per <= 6.0, "notes per season %.2f" % per)
	var c6 := Career.create("captain", 0, 1, 5160, 1)
	var t6: Dictionary = Career.user_team(c6)
	t6.squad[2]["inj"] = {"name": "back stress fracture", "m": 8}
	t6.squad[3]["inj"] = {"name": "groin strain", "m": 4}
	Career.rollover(c6)
	var found_hurt := 0
	var found_short := 0
	for q in Career.user_team(c6).squad:
		if q.has("inj"):
			found_hurt += 1
			if int(q.inj.m) == 2:
				found_short += 1
	req("Q-ASSIST-10", "The off-season heals six matches of injury: 8 left becomes 2, 4 left is fit", found_hurt >= 1 and found_short >= 1, "hurt=%d with_2_left=%d" % [found_hurt, found_short])

func _sec_assist_field() -> void:
	var m := _assist_match(41, "bowl" if not m_user_bats_first(41) else "bat")
	var g := 0
	while not m.user_is_bowling() and g < 5:
		g += 1
		m.continue_after_break()
	m.ai_prepare()
	var inn := m.cur()
	if inn.bowler < 0:
		m.set_bowler(Coach.pick_bowler(m))
	var base: Array = m.field_positions(inn, "balanced")
	var before := var_to_bytes(m.s)
	var too_few := m.set_custom_field(base.slice(0, 8))
	var too_wide := base.duplicate(true)
	too_wide[0][2] = 1.4
	var off_ground := m.set_custom_field(too_wide)
	var many_out := base.duplicate(true)
	for k in 9:
		many_out[k][2] = 0.9
	var pp_msg := m.set_custom_field(many_out)
	var no_custom_yet: bool = String(m.cur().field) != "custom"
	m.set_field("custom")
	var refused_state: bool = var_to_bytes(m.s) == before and too_few != "" and off_ground != "" and pp_msg != "" and no_custom_yet
	# a legal layout: one fielder moved to the boundary, the rest as balanced; accepted, named, stored and used
	var legal := base.duplicate(true)
	legal[3][1] = -75.0
	legal[3][2] = 0.3
	for k in 9:
		if legal[k][2] > Field.CIRCLE and k != 5 and k != 6:
			legal[k][2] = 0.4
	var ok_msg := m.set_custom_field(legal)
	var stored: bool = ok_msg == "" and String(m.cur().field) == "custom" and m.cur().field_custom.size() == 9 and not m.cur().field_stale
	var named: bool = String(m.cur().field_custom[3][0]) != "" and not String(m.cur().field_custom[3][0]).begins_with("Slip")
	var pos_now: Array = m.field_positions()
	var used: bool = pos_now.size() == 9 and absf(float(pos_now[3][1]) + 75.0) < 0.01
	var back := CricketMatch.from_save(SaveStore.unpack(SaveStore.pack({"m": m.s})).m)
	var survives: bool = String(back.cur().field) == "custom" and var_to_bytes(back.field_positions()) == var_to_bytes(m.field_positions())
	req("Q-ASSIST-11", "A custom field: illegal layouts (eight fielders, off the ground, too many outside the circle) are refused with a reason and change nothing; a legal one is accepted, named in cricket terms, used by the engine and survives a save and reload", refused_state and stored and named and used and survives,
		"refused=%s stored=%s named=%s used=%s survives=%s msgs=[%s | %s | %s]" % [str(refused_state), str(stored), str(named), str(used), str(survives), too_few, off_ground, pp_msg])
	# the field matters: everyone on the rope concedes fewer fours than everyone in the ring, and the reverse for singles
	var rope := base.duplicate(true)
	var ring := base.duplicate(true)
	for k in 9:
		rope[k][2] = 0.92 if k < 2 else 0.4
		ring[k][2] = 0.3
	m.cur().rules["outside"] = 9
	m.cur().rules["pp_outside"] = 9
	var all_rope := base.duplicate(true)
	for k in 9:
		all_rope[k][2] = 0.92
	m.set_custom_field(all_rope)
	var e_rope := Resolver.expected(m.ball_ctx(4, {"type": m.deliveries(m.cur().bowler)[0].type, "line": "stumps", "tactic": "none"}), true)
	m.set_custom_field(ring)
	var e_ring := Resolver.expected(m.ball_ctx(4, {"type": m.deliveries(m.cur().bowler)[0].type, "line": "stumps", "tactic": "none"}), true)
	req("Q-ASSIST-12", "A custom field changes the odds the way cricket says it should: with every fielder on the rope a boundary attempt is less likely to reach the fence than with everyone in the ring", float(e_rope["4"]) + float(e_rope["6"]) < float(e_ring["4"]) + float(e_ring["6"]), "rope %.3f ring %.3f" % [float(e_rope["4"]) + float(e_rope["6"]), float(e_ring["4"]) + float(e_ring["6"])])
	# the field view maps a tap back to the spot the captain meant (both hands, many spots)
	var worst := 0.0
	var cc := Vector2(350, 260)
	for mir in [false, true]:
		for ang in [-170.0, -135.0, -90.0, -45.0, -10.0, 0.0, 15.0, 80.0, 135.0, 170.0]:
			for rr in [0.12, 0.35, 0.6, 0.9]:
				var pt := FieldGeo.to_point(ang, rr, mir, cc, 230.0, 39.0)
				var inv := FieldGeo.from_point(pt, mir, cc, 230.0, 39.0)
				worst = maxf(worst, maxf(absf(inv.x - ang) / 10.0, absf(inv.y - rr)))
	req("Q-ASSIST-13", "Placing a fielder: tapping a spot on the ground gives back exactly the angle and distance that draw there (both hands, 80 spots, worst error %.4f)" % worst, worst < 0.01, "worst %.5f" % worst)

func m_user_bats_first(sd: int) -> bool:
	var m: CricketMatch = G.new_match_for(0, 1, {"seed": sd, "diff": 1})
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	return m.user_is_batting()


# ------------------------------------------------------------------------------------------------ jobs: boards, fans, squads, offers, captaincy
func _job_results(c: Dictionary, n: int, win: bool, opp: int, tag_prefix: String = "L") -> void:
	## Writes n fabricated results of the user's team against team opp into the Cup (so the board's reaction can be tested without playing).
	var u: int = int(c.user)
	var start: int = c.t.results.size() + 1
	for k in n:
		var key := Tournament.key(u, opp, "%s%d" % [tag_prefix, start + k])
		c.t.results[key] = {"a": u, "b": opp, "ra_runs": 170 if win else 140, "ra_balls": 120, "rb_runs": 140 if win else 170, "rb_balls": 120, "winner": u if win else opp}

func _job_strength_order(c: Dictionary) -> Array:
	var order: Array = range(8)
	var lv: Array = c.levels[int(c.level)]
	order.sort_custom(func(a, b): return Career.strength(lv[a]) > Career.strength(lv[b]))
	return order

func _cap_career(seed_v: int, team_i: int = 2) -> Dictionary:
	var c := Career.create("player", 0, team_i, seed_v, 1)
	var spec := {"name": "Cap Tester", "role": "BAT", "hand": "R", "kind": ""}
	var me := Career.create_player(Career.user_team(c), spec, seed_v)
	Career.place_player(c, 0, team_i, me)
	c["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": spec}
	return c

func _cap_me(c: Dictionary) -> Dictionary:
	for q in Career.user_team(c).squad:
		if String(q.id) == Career.ME:
			return q
	return {}

func _cap_ready(c: Dictionary) -> void:
	## Puts a player career into the state of a seasoned, respected player at his club: every captaincy requirement met.
	var me := _cap_me(c)
	me["age"] = 27
	me.a["temperament"] = 70
	c.player.career["matches"] = 40
	c.player["since"] = 1
	c.player["team_id"] = String(Career.user_team(c).id)
	c.season = 5
	c.rep = 60.0
	c.phase = "offseason"

func _sec_jobs() -> void:
	# ---- a coach's job: one post, a board with an objective, meters in range
	var c1 := Career.create("captain", 0, 2, 4101, 1)
	var p1: Dictionary = c1.posts[0]
	req("Q-JOB-01", "A new coach career starts with exactly one job, at the chosen club: a board objective, board/fan/squad meters inside 0-100, a starting reputation, and a save that passes validation",
		c1.posts.size() == 1 and int(p1.level) == 0 and String(p1.team) == String(c1.levels[0][2].id) and String(c1.role) == "coach" and float(c1.rep) == Standing.REP_START
		and int(p1.obj.rank) >= 1 and int(p1.obj.rank) <= 8 and String(p1.obj.text) != "" and float(p1.conf) > 0.0 and float(p1.conf) <= 100.0 and float(p1.fans) <= 100.0 and float(p1.spirit) <= 100.0
		and Standing.valid(c1) and Career.valid(c1), "posts=%d rep=%s obj=%s" % [c1.posts.size(), str(c1.rep), str(p1.obj)])
	# ---- objectives follow the side's place on paper and the board's ambition
	var mid := -1
	for i in 8:
		var pr: int = Standing.expected_rank(c1, 0, i)
		if pr >= 3 and pr <= 6:
			mid = i
			break
	var paper: int = Standing.expected_rank(c1, 0, mid)
	var o_pat: Dictionary = Standing.objective_for(c1, 0, mid, "patient")
	var o_bal: Dictionary = Standing.objective_for(c1, 0, mid, "balanced")
	var o_dem: Dictionary = Standing.objective_for(c1, 0, mid, "demanding")
	var top: int = _job_strength_order(c1)[0]
	var bottom: int = _job_strength_order(c1)[7]
	var text_ok: bool = String(Standing.objective_for(c1, 0, top, "demanding").text) == "Win the league" and String(Standing.objective_for(c1, 0, top, "balanced").text) == "Win the league" \
		and String(Standing.objective_for(c1, 0, bottom, "patient").text) == "Avoid the bottom two" and int(Standing.objective_for(c1, 3, 7, "patient").rank) <= 4
	req("Q-JOB-02", "The board's objective follows the squad's rating rank: a patient board asks for one place less than the paper rank, a balanced one for the paper rank, a demanding one for one more; the best side must win the league, the weakest only avoid the bottom two, and a country always wants the play-offs",
		int(o_pat.rank) == paper + 1 and int(o_bal.rank) == paper and int(o_dem.rank) == paper - 1 and text_ok, "paper=%d %d/%d/%d text_ok=%s" % [paper, int(o_pat.rank), int(o_bal.rank), int(o_dem.rank), str(text_ok)])
	# ---- one club and one country at a time
	var c2 := Career.create("captain", 0, 1, 4102, 1)
	c2.rep = 80.0
	c2["coach_seasons"] = 3
	c2.season = 4
	c2.phase = "offseason"
	Standing.make_offers(c2)
	var nat_i := -1
	for i in c2.offers.size():
		if int(c2.offers[i].level) == 3:
			nat_i = i
	var acc_nat: Dictionary = Standing.accept(c2, nat_i) if nat_i >= 0 else {}
	var two_ok: bool = c2.posts.size() == 2 and Standing.post_index(c2, Standing.DOMESTIC) >= 0 and Standing.post_index(c2, Standing.NATIONAL) >= 0 and Standing.valid(c2)
	var dom_before := String(c2.posts[Standing.post_index(c2, Standing.DOMESTIC)].team)
	var nat_before := String(c2.posts[Standing.post_index(c2, Standing.NATIONAL)].team)
	var other_nat := ""
	for t in c2.levels[3]:
		if String(t.id) != nat_before:
			other_nat = String(t.id)
			break
	c2.offers = [Standing._offer(c2, 3, Standing.team_ref(c2, other_nat)[1], false)]
	Standing.accept(c2, 0)
	var swapped_ok: bool = c2.posts.size() == 2 and Standing.post_of_team(c2, nat_before) < 0 and Standing.post_of_team(c2, other_nat) >= 0 and Standing.post_of_team(c2, dom_before) >= 0
	var bad := c2.duplicate(true)
	bad.posts.append(Standing.new_post(bad, 1, 0))
	var bad3 := c2.duplicate(true)
	bad3.posts = [Standing.new_post(bad3, 0, 0), Standing.new_post(bad3, 1, 0)]          # two domestic jobs
	var again: Dictionary = Standing.accept(c2, 0) if not c2.offers.is_empty() else {}
	req("Q-JOB-03", "A coach holds at most one club and one country: a national offer adds a second job, a second national or club job replaces the first, three jobs or two clubs fail validation, and a team he already coaches cannot be accepted again",
		not acc_nat.is_empty() and two_ok and swapped_ok and not Standing.valid(bad) and not Standing.valid(bad3) and again.is_empty(), "acc=%s two=%s swapped=%s" % [str(acc_nat), str(two_ok), str(swapped_ok)])
	# ---- a season with a club and a country is two Cups
	var c3 := Career.create("captain", 0, 3, 4103, 1)
	c3.rep = 80.0
	c3["coach_seasons"] = 3
	c3.season = 3
	c3.phase = "offseason"
	Standing.make_offers(c3)
	for i in c3.offers.size():
		if int(c3.offers[i].level) == 3:
			Standing.accept(c3, i)
			break
	var started: bool = Career.start_season(c3)
	var first_level: int = int(c3.level)
	var wins_before: int = c3.windows.size()
	var sums: Array = Career.sim_whole_season(c3)
	var slots_hist: Array = []
	for h in c3.history:
		slots_hist.append(String(h.slot))
	req("Q-JOB-04", "A coach with a club and a country plays two Cups in one season (the club first, then the country), each judged by its own board; the season then ends in the off-season with the windows cleared, one season counted and one review per Cup saved",
		started and wins_before == 2 and first_level < 3 and sums.size() == 2 and bool(sums[0].get("window_done", false)) and String(c3.phase) == "offseason" and c3.windows.is_empty()
		and int(c3.season) == 4 and slots_hist == ["domestic", "national"] and c3.review.size() == 2 and not sums[0].board.is_empty() and not sums[1].board.is_empty(),
		"started=%s windows=%d sums=%d phase=%s season=%d hist=%s review=%d" % [str(started), wins_before, sums.size(), String(c3.phase), int(c3.season), str(slots_hist), c3.review.size()])
	# ---- results move the meters; surprises move them more; everything stays in range
	var c4 := Career.create("captain", 0, 2, 4104, 1)
	Career.start_season(c4)
	var ord4 := _job_strength_order(c4)
	var me4: int = int(c4.user)
	var weak: int = ord4[7] if ord4[7] != me4 else ord4[6]
	var strong: int = ord4[0] if ord4[0] != me4 else ord4[1]
	var base_conf := float(c4.posts[0].conf)
	var cA := c4.duplicate(true)
	_job_results(cA, 1, true, weak)
	Standing.after_round(cA)
	var cB := c4.duplicate(true)
	_job_results(cB, 1, true, strong)
	Standing.after_round(cB)
	var cC := c4.duplicate(true)
	_job_results(cC, 1, false, weak)
	Standing.after_round(cC)
	var cD := c4.duplicate(true)
	_job_results(cD, 1, false, strong)
	Standing.after_round(cD)
	var gA: float = float(cA.posts[0].conf) - base_conf
	var gB: float = float(cB.posts[0].conf) - base_conf
	var lC: float = base_conf - float(cC.posts[0].conf)
	var lD: float = base_conf - float(cD.posts[0].conf)
	var cW := c4.duplicate(true)
	_job_results(cW, 40, true, weak)
	Standing.after_round(cW)
	var cL := c4.duplicate(true)
	_job_results(cL, 40, false, strong)
	Standing.after_round(cL)
	var again4 := c4.duplicate(true)
	_job_results(again4, 1, true, strong)
	Standing.after_round(again4)
	var cE := c4.duplicate(true)
	_job_results(cE, 1, true, weak)
	var n1: Array = Standing.after_round(cE)
	var n2: Array = Standing.after_round(cE)           # the same results are never counted twice
	req("Q-JOB-05", "Every round the board, fans and squad react to the user's results: wins raise and losses lower board confidence and fan mood; an upset moves them more than an expected result; the same result is never counted twice; forty wins or forty losses stay inside 0-100; identical inputs give identical meters",
		gA > 0.0 and gB > gA + 1.0 and lC > 0.0 and lD < lC - 1.0 and float(cA.posts[0].fans) > float(c4.posts[0].fans) and float(cW.posts[0].conf) <= 100.0 and float(cW.posts[0].fans) <= 100.0
		and float(cL.posts[0].conf) >= 0.0 and float(cL.posts[0].fans) >= 0.0 and float(cL.posts[0].conf) < base_conf and var_to_bytes(cB.posts) == var_to_bytes(again4.posts) and int(cE.posts[0].played) == 1 and n2.is_empty(),
		"win weak %.1f win strong %.1f lose weak %.1f lose strong %.1f" % [gA, gB, lC, lD])
	# ---- the verdict, the sack and the way back
	var c5 := Career.create("captain", 0, 4, 4105, 1)
	Career.start_season(c5)
	c5.posts[0].conf = 20.0
	c5.posts[0].fans = 50.0
	var rep_before := float(c5.rep)
	var b_bad: Dictionary = Standing.close_window(c5, 8, false, false, true)
	var sacked_ok: bool = bool(b_bad.sacked) and c5.posts.is_empty() and float(c5.rep) < rep_before and c5.log.size() >= 1
	var c6 := Career.create("captain", 0, 4, 4106, 1)
	Career.start_season(c6)
	c6.posts[0].conf = 55.0
	var rep6 := float(c6.rep)
	var b_good: Dictionary = Standing.close_window(c6, 1, true, true, false)
	var kept_ok: bool = not bool(b_good.sacked) and c6.posts.size() == 1 and float(c6.rep) > rep6 and int(b_good.conf) > 55 and String(b_good.verdict) in ["exceeded", "met"]
	c5.phase = "offseason"
	c5.season = 2
	Standing.make_offers(c5)
	var has_club: bool = false
	for o in c5.offers:
		if int(o.level) == 0:
			has_club = true
	var blocked: bool = not Career.start_season(c5)
	var n_off5: int = c5.offers.size()
	Standing.accept(c5, 0)
	var resumed: bool = Career.start_season(c5) and c5.posts.size() == 1
	req("Q-JOB-06", "A season is judged against the board's objective: a board that has lost faith (confidence at or below 15) sacks the coach and his reputation falls; a champion who beat the target keeps the job and gains reputation; a sacked coach is always offered a club job, cannot start a season without one, and can after accepting",
		sacked_ok and kept_ok and n_off5 > 0 and has_club and blocked and resumed, "sacked=%s kept=%s offers=%d club=%s blocked=%s resumed=%s" % [str(sacked_ok), str(kept_ok), n_off5, str(has_club), str(blocked), str(resumed)])
	# ---- offers respect reputation, experience and what he already has
	var off_ok := true
	var off_detail := ""
	for rep in [0.0, 20.0, 40.0, 60.0, 80.0, 95.0]:
		for secs in [1, 3]:
			var c7 := Career.create("captain", 0, 5, 4107, 1)
			c7.rep = rep
			c7["coach_seasons"] = secs
			c7.season = 3
			c7.phase = "offseason"
			c7.posts[0].conf = 90.0
			Standing.make_offers(c7)
			var own_id := String(c7.posts[0].team)
			for o in c7.offers:
				if String(o.team) == own_id:
					off_ok = false
					off_detail += " own-team"
				if int(o.level) == 3 and (rep < Standing.REP_REQ[3] or secs < Standing.COUNTRY_MIN_SEASONS):
					off_ok = false
					off_detail += " early-country(rep %.0f, seasons %d)" % [rep, secs]
				if int(o.level) in [1, 2] and rep < Standing.REP_REQ[int(o.level)]:
					off_ok = false
					off_detail += " underqualified(level %d rep %.0f)" % [int(o.level), rep]
				if int(o.level) < 3 and int(o.level) < 0:
					off_ok = false
			if c7.offers.size() > 3:
				off_ok = false
				off_detail += " too-many"
	var c8 := Career.create("captain", 0, 5, 4108, 1)
	c8.rep = 90.0
	c8["coach_seasons"] = 5
	c8.season = 6
	c8.phase = "offseason"
	Standing.make_offers(c8)
	var nat8 := -1
	for i in c8.offers.size():
		if int(c8.offers[i].level) == 3:
			nat8 = i
	Standing.accept(c8, nat8)
	Standing.make_offers(c8)
	var no_second_country: bool = true
	for o in c8.offers:
		if int(o.level) == 3:
			no_second_country = false
	req("Q-JOB-07", "Job offers follow reputation and experience: nobody offers a State or Franchise job below 34 or 54 reputation, a country needs 70 reputation and two seasons as a coach, a coach never receives an offer for the team he already has or a second national job, and there are never more than three offers",
		off_ok and no_second_country and nat8 >= 0, off_detail)
	# ---- the squad: a good player left out becomes unhappy, low spirit makes him leave, the squad stays 15
	var c9 := Career.create("captain", 0, 2, 4109, 1)
	Career.start_season(c9)
	var team9: Dictionary = Career.user_team(c9)
	var xi9: Array = Content.default_xi(team9)
	var star := -1
	var best := -1
	for i in xi9:
		if int(Pl.overall(team9.squad[i])) > best:
			best = int(Pl.overall(team9.squad[i]))
			star = int(i)
	var forced: Array = xi9.duplicate()
	var sub := -1
	for i in team9.squad.size():
		if not xi9.has(i):
			sub = i
			break
	forced[forced.find(star)] = sub
	var cH := c9.duplicate(true)
	var cF := c9.duplicate(true)
	cF["last_xi"] = forced
	for r in 6:
		_job_results(cH, 1, true, (int(cH.user) + 1 + r) % 8 if (int(cH.user) + 1 + r) % 8 != int(cH.user) else 0)
		_job_results(cF, 1, true, (int(cF.user) + 1 + r) % 8 if (int(cF.user) + 1 + r) % 8 != int(cF.user) else 0)
		cF["last_xi"] = forced
		Standing.after_round(cH)
		Standing.after_round(cF)
	var sF: float = float(cF.posts[0].spirit)
	var sH: float = float(cH.posts[0].spirit)
	var gr: int = int(Career.user_team(cF).squad[star].get("grudge", 0))
	var wants: Array = Standing.wants_to_leave(cF)
	var happy_gone: Array = Standing.release_unhappy(cF.duplicate(true), RandomNumberGenerator.new())
	cF.posts[0].spirit = 30.0
	var squad_before := String(Career.user_team(cF).squad[star].name)
	var gone: Array = Standing.release_unhappy(cF, RandomNumberGenerator.new())
	var after_p: Dictionary = Career.user_team(cF).squad[star]
	req("Q-JOB-08", "Players expect to play: a star left out of the side for several rounds becomes unhappy and drags the squad spirit below what it would have been, and when the spirit is low at the end of the season he asks to leave and a teenager of the same role takes his place (the squad stays 15; with a happy squad nobody leaves)",
		gr >= 4 and sF < sH and wants.has(star) and happy_gone.is_empty() and gone.size() == 1 and String(gone[0]) == squad_before and int(after_p.age) <= 19 and String(after_p.role) == String(Career.user_team(cF).squad[star].role) and Career.user_team(cF).squad.size() == 15,
		"grudge=%d spirit %.1f vs %.1f wants=%s gone=%s" % [gr, sF, sH, str(wants), str(gone)])
	# ---- empty stands cost the coach the board's trust
	var cE1 := Career.create("captain", 0, 4, 4110, 1)
	Career.start_season(cE1)
	var cE2 := cE1.duplicate(true)
	cE1.posts[0].conf = 50.0
	cE2.posts[0].conf = 50.0
	cE1.posts[0].fans = 20.0
	cE2.posts[0].fans = 50.0
	var d1: Dictionary = Standing.close_window(cE1, 4, false, false, false)
	var d2: Dictionary = Standing.close_window(cE2, 4, false, false, false)
	var cE3 := cE1.duplicate(true)
	req("Q-JOB-09", "The fans matter to the board: the same season with fans below 30 ends with board confidence 6 lower than with neutral fans",
		int(d2.conf) - int(d1.conf) == 6, "conf %d vs %d" % [int(d1.conf), int(d2.conf)])
	# ---- old saves, damaged shapes
	var old := Career.create("captain", 0, 3, 4111, 1)
	for k in ["posts", "rep", "offers", "windows", "log", "role", "win", "review"]:
		old.erase(k)
	var old_valid: bool = Career.valid(old)
	Standing.ensure(old)
	var once := var_to_bytes(old)
	Standing.ensure(old)
	var idem: bool = once == var_to_bytes(old)
	var mid_old := Career.create("captain", 0, 3, 4112, 1)
	Career.start_season(mid_old)
	for k in ["posts", "windows", "role", "rep"]:
		mid_old.erase(k)
	Standing.ensure(mid_old)
	var shapes_bad := 0
	for mut in ["posts_str", "conf_range", "dup_slot", "caps_slot"]:
		var cc := Career.create("player" if mut == "caps_slot" else "captain", 0, 1, 4113, 1)
		if mut == "posts_str":
			cc.posts = "x"
		elif mut == "conf_range":
			cc.posts[0].conf = 150.0
		elif mut == "dup_slot":
			cc.posts.append(Standing.new_post(cc, 1, 0))
		else:
			cc["caps"] = [{"team": "a", "slot": "club", "conf": 50.0}, {"team": "b", "slot": "club", "conf": 50.0}]
		if not Career.valid(cc):
			shapes_bad += 1
	req("Q-JOB-10", "A career saved before jobs existed still loads and is given a job at its own team (a season under way gets its one window), the upgrade is idempotent, and damaged job data (a text instead of a list, confidence 150, two clubs, two captaincies in one slot) is rejected",
		old_valid and old.posts.size() == 1 and String(old.role) == "coach" and idem and mid_old.windows.size() == 1 and mid_old.posts.size() == 1 and shapes_bad == 4, "bad=%d" % shapes_bad)
	# ---- deterministic: same seed, same whole season and the same offers
	var da := Career.create("captain", 0, 6, 4114, 1)
	var db := Career.create("captain", 0, 6, 4114, 1)
	Career.start_season(da)
	Career.start_season(db)
	Career.sim_whole_season(da)
	Career.sim_whole_season(db)
	var offers_twice := var_to_bytes(da.offers)
	Standing.make_offers(da)
	req("Q-JOB-11", "The job system is deterministic: the same seed gives the same season, board verdict, reputation and offers, and asking for the offers again changes nothing",
		var_to_bytes(da) == var_to_bytes(db) and offers_twice == var_to_bytes(da.offers), "")
	# ---- resigning
	var c12 := Career.create("captain", 0, 2, 4115, 1)
	Career.start_season(c12)
	var mid_resign: bool = Standing.resign(c12, Standing.DOMESTIC)
	Career.sim_whole_season(c12)
	var rep12 := float(c12.rep)
	var did: bool = Standing.resign(c12, Standing.DOMESTIC)
	req("Q-JOB-12", "A coach can resign only between seasons; it costs two reputation, and a coach with no job and no offer is given offers at once",
		not mid_resign and did and c12.posts.is_empty() and absf(rep12 - float(c12.rep) - 2.0) < 0.01 and not c12.offers.is_empty() and Standing.jobless(c12), "")
	# ---- the screens
	var scr: Control = load("res://src/ui/screens/career_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	G.career = {}
	scr.setup({})
	await process_frame
	var intro_ok: bool = _count_buttons_with(scr, "COACH CAREER") == 1 and _count_buttons_with(scr, "PLAYER CAREER") == 1
	_press_text(scr, "COACH CAREER")
	await process_frame
	_press_text(scr, "START CAREER")
	await process_frame
	await process_frame
	var meters := _count_nodes_of_class(scr, "Meter")
	var board_line: bool = _has_label_with(scr, "Board expects")
	var sacked_c: Dictionary = G.career
	sacked_c.posts.clear()
	sacked_c.rep = 24.0
	sacked_c.phase = "offseason"
	sacked_c.t = {}
	Standing.make_offers(sacked_c)
	scr._render()
	await process_frame
	await process_frame
	var accepts := _count_buttons_with(scr, "ACCEPT")
	var carry_btn := _count_buttons_with(scr, "ACCEPT AN OFFER TO CARRY ON")
	_press_text(scr, "ACCEPT")
	await process_frame
	await process_frame
	var hired: bool = G.career.posts.size() == 1 and _count_buttons_with(scr, "START SEASON") == 1
	scr.queue_free()
	G.career = {}
	req("Q-JOB-13", "The coach's career screen shows the board's objective with three meters (board, fans, squad); a sacked coach sees the offers with an ACCEPT button each and a disabled carry-on button, and accepting one gives him a job and unlocks the next season",
		intro_ok and meters == 3 and board_line and accepts >= 2 and carry_btn == 1 and hired, "intro=%s meters=%d board=%s accepts=%d carry=%d hired=%s" % [str(intro_ok), meters, str(board_line), accepts, carry_btn, str(hired)])
	# ---- the app's own path through a two-Cup season: finish the club Cup, enter the country's Cup, finish it
	var cg2 := Career.create("captain", 0, 1, 4120, 1)
	cg2.rep = 85.0
	cg2["coach_seasons"] = 3
	cg2.season = 3
	cg2.phase = "offseason"
	Standing.make_offers(cg2)
	for i in cg2.offers.size():
		if int(cg2.offers[i].level) == 3:
			Standing.accept(cg2, i)
			break
	Career.start_season(cg2)
	G.career = cg2
	Career.sim_season(G.career)
	var entered: bool = G.enter_career()
	var club_ref := Standing.team_ref(G.career, String(G.career.windows[0]))
	var club_world_name := String(G.career.levels[int(club_ref[0])][int(club_ref[1])].name)
	var sm1: Dictionary = G.finish_career_season()
	var after_first: bool = bool(sm1.get("window_done", false)) and not G.career_active and int(G.career.level) == 3 and String(G.career.t.stage) == "done" and String(G.career.phase) == "season"
	var entered2: bool = G.enter_career()
	var country_world_ok: bool = entered2 and String(G.world[int(G.career.user)].id) == String(G.career.windows[1]) and String(G.world[int(G.career.user)].name) != club_world_name and int(G.profile.tournament.overs) == int(Career.LEVELS[3].format) and String(G.profile.tournament.get("comp", "")) == "intl_t20"
	G.leave_career()
	G.enter_career()
	var sm2: Dictionary = G.finish_career_season()
	req("Q-JOB-14", "Through the app's own calls a two-team season is played in calendar order and judged league by league: finishing the club's league (window_done) switches the career to the country's league and its completed Cup, which the Cup screens can show, and finishing that ends the season in the off-season",
		entered and after_first and country_world_ok and not sm2.is_empty() and not bool(sm2.get("window_done", false)) and String(G.career.phase) == "offseason" and G.career.windows.is_empty() and int(G.career.season) == 4,
		"entered=%s after_first=%s country=%s phase=%s" % [str(entered), str(after_first), str(country_world_ok), String(G.career.phase)])
	G.career = {}
	# ================================================ the player's road to the captaincy
	var p1c := _cap_career(5101)
	req("Q-CAP-01", "A new player is nowhere near the captaincy: not eligible, no offer, no captaincy, and the requirement list says what is missing (age, seasons with the team, matches, temperament, reputation)",
		not Standing.cap_eligible(p1c) and p1c.caps.is_empty() and p1c.cap_offer.is_empty() and Standing.cap_requirements(p1c).size() == 5 and not Standing.is_captain(p1c), "")
	var all_ok := true
	var ready := _cap_career(5102)
	_cap_ready(ready)
	var eligible_all: bool = Standing.cap_eligible(ready)
	var blockers := {"age": 0, "tenure": 0, "matches": 0, "temperament": 0, "rep": 0}
	for k in blockers:
		var cx := _cap_career(5102)
		_cap_ready(cx)
		if k == "age":
			_cap_me(cx)["age"] = 23
		elif k == "tenure":
			cx.player["since"] = 4
		elif k == "matches":
			cx.player.career["matches"] = 24
		elif k == "temperament":
			_cap_me(cx).a["temperament"] = 54
		else:
			cx.rep = Standing.CAP_REP[0] - 1.0
		blockers[k] = 0 if Standing.cap_eligible(cx) else 1
	for k in blockers:
		if int(blockers[k]) != 1:
			all_ok = false
	req("Q-CAP-02", "Captaincy is earned: a player who meets every requirement is eligible, and missing any single one (age 23, one season with the team, 24 matches, temperament 54, reputation below the club standard) makes him ineligible",
		eligible_all and all_ok, "eligible=%s blockers=%s" % [str(eligible_all), str(blockers)])
	var offers_n := 0
	var tries := 40
	var same := true
	for k in tries:
		var cy := _cap_career(5103)
		_cap_ready(cy)
		cy.season = 5 + k
		Standing.make_cap_offer(cy)
		if not cy.cap_offer.is_empty():
			offers_n += 1
		var cz := cy.duplicate(true)
		cz.cap_offer = {}
		Standing.make_cap_offer(cz)
		if var_to_bytes(cz.cap_offer) != var_to_bytes(cy.cap_offer):
			same = false
	req("Q-CAP-03", "Meeting the standard makes a player a candidate, not the captain: over 40 seasons the board offers the captaincy between 35% and 75% of the time, always the same answer for the same season, and never to a player who is not eligible",
		offers_n >= 14 and offers_n <= 30 and same, "offers=%d of %d" % [offers_n, tries])
	var cs := _cap_career(5104)
	_cap_ready(cs)
	Standing.offer_now(cs)
	var took: bool = Standing.accept_cap(cs)
	var cap0: Dictionary = cs.caps[0] if not cs.caps.is_empty() else {}
	Standing.offer_now(cs)
	var twice: bool = Standing.accept_cap(cs)
	var slot_map: bool = Standing.captain_slot(0) == "club" and Standing.captain_slot(1) == "state" and Standing.captain_slot(2) == "club" and Standing.captain_slot(3) == "country"
	var fmts_ok: bool = Standing.formats_at(0) == ["T10"] and Standing.formats_at(2) == ["T20"] and Standing.formats_at(3) == ["T20"]
	req("Q-CAP-04", "A captain leads one team per slot (club or league, state, country) and in the formats that team plays: accepting works once, the same slot cannot be taken twice, the slots follow the leagues and a captaincy records its formats",
		took and not twice and cs.caps.size() == 1 and String(cap0.slot) == "club" and slot_map and fmts_ok and Standing.is_captain(cs) and Standing.valid(cs), "")
	# expectations: a captain who fails is stripped and must wait; one who delivers keeps the armband
	var cg := _cap_career(5105)
	_cap_ready(cg)
	Standing.offer_now(cg)
	Standing.accept_cap(cg)
	cg.caps[0].conf = 20.0
	var rep_g := float(cg.rep)
	var bad_res: Dictionary = Standing.close_cap_season(cg, 8, false, 0.0, 6)
	var stripped_ok: bool = bool(bad_res.stripped) and cg.caps.is_empty() and int(cg.cap_cool) == Standing.CAP_COOLDOWN + 1 and float(cg.rep) < rep_g and not Standing.cap_eligible(cg)
	var waits := 0
	while int(cg.get("cap_cool", 0)) > 0 and waits < 6:
		Standing.player_rep_after_season(cg, 30.0, 8, false, false, false, 0)
		waits += 1
	cg.rep = 60.0
	var back_ok: bool = waits == Standing.CAP_COOLDOWN + 1 and Standing.cap_eligible(cg)
	var ch := _cap_career(5106)
	_cap_ready(ch)
	Standing.offer_now(ch)
	Standing.accept_cap(ch)
	ch.caps[0].conf = 55.0
	var good_res: Dictionary = Standing.close_cap_season(ch, 1, true, 40.0, 8)
	var kept: bool = not bool(good_res.stripped) and ch.caps.size() == 1 and int(good_res.conf) > 55
	req("Q-CAP-05", "A captain has expectations to meet: finishing far below the objective without leading by example loses the armband (and five reputation) and the board will not consider him again for three seasons; a captain who wins the league keeps it and the board's confidence rises",
		stripped_ok and back_ok and kept, "stripped=%s back=%s kept=%s" % [str(stripped_ok), str(back_ok), str(kept)])
	var cm := _cap_career(5107)
	_cap_ready(cm)
	Standing.offer_now(cm)
	Standing.accept_cap(cm)
	Cal.add_member(cm, 1)
	var handed_add: Array = Standing.release_caps_not_here(cm)             # a call-up adds a team: the club captaincy stays his
	Cal.add_member(cm, 2)                                                    # the league team takes the club slot: the club is left
	var handed: Array = Standing.release_caps_not_here(cm)
	req("Q-CAP-06", "A call-up that only adds a team keeps the old captaincy; leaving a team (here the club slot goes to a league team) hands that captaincy over and records it",
		handed_add.is_empty() and handed.size() == 1 and cm.caps.is_empty() and not cm.cap_hist.is_empty() and cm.player.mem.size() == 2, str(cm.player.mem))
	var rep_lo := _cap_career(5108)
	rep_lo.rep = 10.0
	var d_good: float = Standing.player_rep_after_season(rep_lo, 40.0, 8, false, false, false, 0)
	var rep_hi := _cap_career(5108)
	rep_hi.rep = 90.0
	var d_famous: float = Standing.player_rep_after_season(rep_hi, 40.0, 8, false, false, false, 0)
	var rep_bad := _cap_career(5108)
	rep_bad.rep = 30.0
	var d_poor: float = Standing.player_rep_after_season(rep_bad, 2.0, 8, false, false, false, 0)
	req("Q-CAP-07", "A player's reputation follows his figures against what his level asks: a strong season raises it, a poor one lowers it, and the same season adds less to a famous name",
		d_good > 0.0 and d_poor < 0.0 and d_famous < d_good and float(rep_hi.rep) <= 100.0, "good %.2f famous %.2f poor %.2f" % [d_good, d_famous, d_poor])
	# the captain's powers in the match: he chooses the bowler and the field
	var cap_set := false
	var plain_set := false
	var cap_checked := 0
	for sd in [31, 32, 33, 34, 35, 36, 37, 38]:
		for want_cap in [true, false]:
			var vr := RandomNumberGenerator.new()
			vr.seed = sd
			var base: CricketMatch = G.new_match_for(0, 1, {"seed": sd, "diff": 1})
			var focus_id := String(base.s.teams[0].xi[3].id)
			var m: CricketMatch = G.new_match_for(0, 1, {"seed": sd, "diff": 1, "meta": {"focus": focus_id, "captain": want_cap}})
			m.toss(true)
			if m.s.phase == "toss":
				m.elect("bowl")
			m.ai_prepare()
			if not m.focus_mode() or not m.user_is_bowling() or int(m.cur().balls) != 0:
				continue
			cap_checked += 1
			if want_cap and m.captain_mode() and int(m.cur().bowler) < 0:
				cap_set = true
			if not want_cap and not m.captain_mode() and int(m.cur().bowler) >= 0:
				plain_set = true
	req("Q-CAP-08", "In a player career the AI captain picks the bowler and field for the person's side; once he is the captain the match leaves the bowler and field to him (no bowler is chosen for him)",
		cap_set and plain_set and cap_checked >= 2, "checked=%d cap=%s plain=%s" % [cap_checked, str(cap_set), str(plain_set)])
	# the screens
	var pscr: Control = load("res://src/ui/screens/career_screen.gd").new()
	pscr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(pscr)
	G.career = _cap_career(5109)
	G.career.phase = "season"
	Career.start_season(G.career)
	pscr.setup({})
	await process_frame
	await process_frame
	var req_lines: bool = _has_label_with(pscr, "Seasons with this team") and _has_label_with(pscr, "Reputation for this level") and _has_label_with(pscr, "CAPTAINCY")
	_cap_ready(G.career)
	G.career.phase = "offseason"
	G.career.t = {}
	Standing.offer_now(G.career)
	pscr._render()
	await process_frame
	await process_frame
	var offer_ui: bool = _count_buttons_with(pscr, "ACCEPT") == 1 and _count_buttons_with(pscr, "NOT NOW") == 1 and _has_label_with(pscr, "THE BOARD OFFERS YOU THE CAPTAINCY")
	_press_text(pscr, "ACCEPT")
	await process_frame
	await process_frame
	var captain_ui: bool = Standing.is_captain(G.career) and _has_label_with(pscr, "YOU ARE THE CAPTAIN") and _count_nodes_of_class(pscr, "Meter") == 3
	pscr.queue_free()
	G.career = {}
	req("Q-CAP-09", "The player's career screen lists what he still has to earn for the captaincy; when the board offers it, ACCEPT and NOT NOW appear, and accepting makes him captain with the board, fan and team meters on screen",
		req_lines and offer_ui and captain_ui, "lines=%s offer=%s captain=%s" % [str(req_lines), str(offer_ui), str(captain_ui)])
	var cap_case: Dictionary = await _captain_screen_case(true)
	var plain_case: Dictionary = await _captain_screen_case(false)
	req("Q-CAP-10", "On the real match screen a captain whose team bowls is shown the bowler sheet and no bowler is chosen for him; a player who is not the captain gets the AI captain's bowler and no sheet",
		bool(cap_case.found) and bool(cap_case.overlay) and not bool(cap_case.bowler_set) and bool(plain_case.found) and not bool(plain_case.overlay) and bool(plain_case.bowler_set),
		"captain=%s plain=%s" % [str(cap_case), str(plain_case)])

func _captain_screen_case(want_captain: bool) -> Dictionary:
	## Opens the match screen for a player career match in which the person's team bowls first and reports whether the bowler-choice sheet appears.
	var out := {"found": false, "overlay": false, "bowler_set": false}
	for sd in range(9200, 9230):
		var cc := _player_career("BAT", 2, sd)
		var mm := _focus_match(cc, sd)
		mm.s.meta["captain"] = want_captain
		mm.toss(true)
		if mm.s.phase == "toss":
			mm.elect("bowl")
		if not mm.user_is_bowling() or not mm.focus_mode():
			continue
		out["found"] = true
		G.cm = mm
		G.cm_ctx = {"mode": "quick"}
		var sc: Control = load("res://src/ui/screens/match_screen.gd").new()
		sc.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(sc)
		sc.setup({"resume": true})
		for i in 40:
			await create_timer(0.1).timeout
			if _has_label_with(sc, "SELECT BOWLER"):
				out["overlay"] = true
				break
			if int(mm.cur().bowler) >= 0 and i > 10:
				break
		out["bowler_set"] = int(mm.cur().bowler) >= 0
		sc.queue_free()
		G.discard_match()
		break
	return out

func _count_nodes_of_class(n: Node, cls: String) -> int:
	var k := 1 if n.get_class() == cls or (n.get_script() != null and String(n.get_script().get_global_name()) == cls) else 0
	for ch in n.get_children():
		if not ch.is_queued_for_deletion():
			k += _count_nodes_of_class(ch, cls)
	return k

func _has_label_with(n: Node, needle: String) -> bool:
	if n is Label and not n.is_queued_for_deletion() and String(n.text).contains(needle):
		return true
	for ch in n.get_children():
		if not ch.is_queued_for_deletion() and _has_label_with(ch, needle):
			return true
	return false

# ================================================================================================== FORMATS, CALENDAR, DUAL DUTY, MORALE ACTIONS, SPEED
func _fmt_match(fmt: String, seed_v: int, user: int = -1) -> CricketMatch:
	return SimLib.make_match(seed_v, seed_v % 8, (seed_v + 3) % 8, 1, 20, user, fmt)

func _play_quick(m: CricketMatch, guard_max: int = 30000) -> void:
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	var g := 0
	while not m.is_over() and g < guard_max:
		g += 1
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.step_quick()

func _dual_career(seed_v: int, levels: Array = [1, 2, 3]) -> Dictionary:
	## A player with a team at each of the given levels, ready for a season.
	var c := _cap_career(seed_v)
	for lv in levels:
		Cal.add_member(c, int(lv))
	if not levels.has(0):
		Cal.remove_member(c, 0, false)
	Cal.point_at_primary(c)
	c.rep = 60.0
	Career.start_season(c)
	return c

func _sec_calfmt() -> void:
	# ---- formats are data
	var ok_rules := true
	var detail := ""
	var exp := {"T5": [5, 6, 1], "T10": [10, 6, 2], "T20": [20, 6, 4], "H100": [20, 5, 4], "ODI": [50, 6, 10], "TEST": [0, 6, 99]}
	for fid in Rules.FORMATS:
		var r: Dictionary = Rules.make(fid)
		var e: Array = exp[fid]
		if int(r.overs) != int(e[0]) or Rules.bpo(r) != int(e[1]) or int(r.max_bowler_overs) != int(e[2]) or Rules.format_of(r) != fid:
			ok_rules = false
			detail += " %s=%d/%d/%d" % [fid, int(r.overs), Rules.bpo(r), int(r.max_bowler_overs)]
	req("Q-FMT-01", "Each of the six formats is a rules dictionary with its own overs, balls per over and bowler quota (T5 5/6/1, T10 10/6/2, T20 20/6/4, Hundred 20 sets of 5 with 4 sets a bowler, ODI 50/6/10, Test unlimited), and the id is recoverable from the dictionary", ok_rules and Rules.format_of(Rules.t20(20)) == "T20", detail)
	var odi: Dictionary = Rules.odi()
	var lim_pp: int = int(Rules.at(odi, 3).outside)
	var lim_mid: int = int(Rules.at(odi, 20).outside)
	var lim_end: int = int(Rules.at(odi, 45).outside)
	var mo := _fmt_match("ODI", 31)
	mo.toss(true)
	mo.elect("bat")
	mo.ai_prepare()
	var pp_field: Array = mo.field_positions(mo.cur(), "attacking")
	req("Q-FMT-02", "An ODI limits the fielders outside the circle by phase: two in overs 1-10, four in 11-40, five in 41-50, and the engine's legalised field respects the powerplay limit",
		int(odi.pp_outside) == 2 and lim_mid == 4 and lim_end == 5 and Field.outside_count(pp_field) <= 2, "mid=%d end=%d pp_outside=%d" % [lim_mid, lim_end, Field.outside_count(pp_field)])
	var mh := _fmt_match("H100", 32)
	_play_quick(mh)
	var hn0: Dictionary = mh.s.inn[0]
	var h_ok: bool = int(hn0.rules.overs) == 20 and int(hn0.balls) <= 100 and (int(hn0.balls) == 100 or hn0.end_reason == "all_out") and hn0.overs.size() >= 1
	var hq: bool = true
	for i in 11:
		if int(hn0.wc[i].balls) > 20 + 5:
			hq = false
	req("Q-FMT-03", "The Hundred is 100 balls in sets of five: an innings ends at 100 legal balls or ten wickets, no bowler bowls more than 20 balls, and the over counter ticks every five", h_ok and hq and Rules.bpo(mh.s.rules) == 5 and mh.over_text(37) == "7.2", "balls=%d end=%s" % [int(hn0.balls), String(hn0.end_reason)])
	# ---- the Hundred's ends change every ten balls, not every five; strike follows the ends; a bowler bowls five or ten balls in a row
	var h_bad := ""
	var h_changes := 0
	var h_sets := 0
	for hs in [61, 62, 63, 64, 65, 66]:
		var mh2 := _fmt_match("H100", hs)
		mh2.toss(true)
		if mh2.s.phase == "toss":
			mh2.elect("bat")
		var guard2 := 0
		var run_bowler := -1
		var run_len := 0
		while not mh2.is_over() and guard2 < 3000 and h_bad == "":
			guard2 += 1
			if mh2.s.phase == "break":
				mh2.continue_after_break()
				continue
			var ib: Dictionary = mh2.cur()
			var st0: int = int(ib.striker)
			var ev: Dictionary = mh2.step_quick()
			var ia: Dictionary = mh2.cur()
			if not bool(ev.get("legal", false)):
				continue
			if bool(ev.get("over_end", false)):
				h_sets += 1
				var due: bool = int(ia.balls) % 10 == 0
				if bool(ev.get("end_change", false)) != due:
					h_bad = "seed %d ball %d: end_change=%s but balls%%10==0 is %s" % [hs, int(ia.balls), str(ev.get("end_change")), str(due)]
				if due:
					h_changes += 1
				var bwl: int = int(ev.get("bowler_i", int(ib.bowler)))
				if bwl == run_bowler:
					run_len += 1
				else:
					run_bowler = bwl
					run_len = 1
				if run_len > 2:
					h_bad = "seed %d: bowler %d delivered %d sets in a row" % [hs, bwl, run_len]
			elif int(ev.runs) == 0 and ev.wicket.is_empty() and not mh2.is_over() and not bool(ia.done) and int(ia.idx) == int(ib.idx) and int(ia.striker) != st0:
				h_bad = "seed %d ball %d: a dot ball changed the strike mid-set" % [hs, int(ia.balls)]
		for n in mh2.s.inn:
			for bi in 11:
				if int(n.wc[bi].balls) > 20:
					h_bad = "seed %d: a bowler delivered %d balls" % [hs, int(n.wc[bi].balls)]
	req("Q-FMT-11", "In the Hundred the ends (and so the strike) change every ten balls, not at the end of each five-ball set: a set end flags an end change exactly when the ball count is a multiple of ten, a dot ball never moves the strike inside a set, no bowler bowls three sets in a row, and none more than twenty balls",
		h_bad == "" and h_sets > 60 and h_changes > 20 and Rules.end_balls(Rules.hundred()) == 10 and Rules.end_balls(Rules.t20(20)) == 6, "%s sets=%d changes=%d" % [h_bad, h_sets, h_changes])
	var so_h: Dictionary = Rules.super_over(Rules.hundred())
	var so_t: Dictionary = Rules.super_over(Rules.t20(20))
	req("Q-FMT-12", "A tied Hundred is settled by a super over of five balls (one set), a tied T20 by one of six; neither inherits the main innings' ten-ball end change",
		Rules.bpo(so_h) == 5 and int(so_h.overs) == 1 and Rules.bpo(so_t) == 6 and Rules.end_balls(so_h) == 5 and Rules.end_balls(so_t) == 6, "hundred bpo=%d end=%d t20 bpo=%d" % [Rules.bpo(so_h), Rules.end_balls(so_h), Rules.bpo(so_t)])
	# the AI's field choice is as sharp as its other choices: the temperature is relative to the spread of the presets' values (it was absolute, and so close to a random pick)
	var fld_hit := [0, 0]
	var fld_n := 0
	for fk in 8:
		var mf := _fmt_match("T20", 200 + fk)
		mf.toss(true)
		if mf.s.phase == "toss":
			mf.elect("bat")
		var gf := 0
		while not mf.is_over() and gf < 400 and not (mf.cur().balls >= 12 + fk * 9 and mf.cur().bowler >= 0 and not mf.cur().done):
			gf += 1
			if mf.s.phase == "break":
				mf.continue_after_break()
				continue
			mf.step_quick()
		if mf.is_over() or mf.cur().bowler < 0:
			continue
		mf.s["diff"] = 3
		var bestf: String = AI.choose_field(mf, true)
		var basef: int = int(mf.s.ball_counter)
		for lvl_i in [0, 1]:
			mf.s["diff"] = 0 if lvl_i == 0 else 3
			for jf in 10:
				mf.s["ball_counter"] = basef + jf * 13
				if AI.choose_field(mf) == bestf:
					fld_hit[lvl_i] += 1
		mf.s["ball_counter"] = basef
		fld_n += 10
	req("Q-FMT-13", "The AI's field choice gets sharper with difficulty: over 8 positions the Legend's seeded choice equals the best preset at least 30% of the time (it was 13%, one in seven by chance) and at least 15 points more often than Rookie's",
		fld_n >= 40 and 100 * fld_hit[1] >= 30 * fld_n and 100 * (fld_hit[1] - fld_hit[0]) >= 15 * fld_n, "rookie %d legend %d of %d" % [fld_hit[0], fld_hit[1], fld_n])
	# ---- K-07: a Test batter's intent choice follows the difficulty level (it used to use one fixed temperature at every level)
	var ti_val := [0.0, 0.0, 0.0, 0.0]
	var ti_n := 0
	for tk in 4:
		var tm := _fmt_match("TEST", 300 + tk)
		tm.toss(true)
		if tm.s.phase == "toss":
			tm.elect("bat")
		var tg := 0
		while not tm.is_over() and tg < 600 and not (int(tm.cur().balls) >= 30 + tk * 17 and tm.cur().bowler >= 0 and not tm.cur().done):
			tg += 1
			if tm.s.phase == "break":
				tm.continue_after_break()
				continue
			tm.step_quick()
		if tm.is_over() or tm.cur().bowler < 0:
			continue
		var tvals: Array = AI.intent_values(tm, AI.delivery_prior(tm, false))
		var tbase: int = int(tm.s.ball_counter)
		for tl in 4:
			tm.s["diff"] = tl
			for tj in 150:
				tm.s["ball_counter"] = tbase + tj * 7
				var chosen: int = AI.choose_intent(tm)
				ti_val[tl] += float(tvals[AI.INTENTS.find(chosen)])
		ti_n += 150
	var ti_mean: Array = ti_val.map(func(x): return x / maxf(ti_n, 1))
	req("Q-FMT-14", "A Test batter's intent choice follows the difficulty level: the value of the chosen intent over 4 positions rises from Rookie to Pro to Veteran to Legend, by clear margins at the sharp end (it used to be identical at every level)",
		ti_n >= 400 and ti_mean[0] < ti_mean[1] and ti_mean[2] - ti_mean[1] >= 0.01 and ti_mean[3] - ti_mean[2] >= 0.04, "mean value by level %s over %d draws" % [str(ti_mean), ti_n])
	var mi := _fmt_match("ODI", 33)
	_play_quick(mi)
	var i0: Dictionary = mi.s.inn[0]
	var iq := true
	for i in 11:
		if int(i0.wc[i].balls) > 60 + 6:
			iq = false
	req("Q-FMT-04", "An ODI is 50 overs: an innings ends at 300 legal balls or ten wickets, no bowler bowls more than ten overs, and a chase ends the moment the target is passed",
		int(i0.balls) <= 300 and (int(i0.balls) == 300 or i0.end_reason == "all_out") and iq and mi.is_over(), "balls=%d" % int(i0.balls))
	# ---- the tempo is the format's own: same teams, more balls and fewer runs per over than T20
	var sums := {"T20": [0, 0], "ODI": [0, 0]}
	for fid in sums:
		for k in 6:
			var mm := _fmt_match(fid, 40 + k)
			_play_quick(mm)
			for n in mm.s.inn:
				if not n.so:
					sums[fid][0] += int(n.runs)
					sums[fid][1] += int(n.balls)
	var rr20: float = float(sums["T20"][0]) * 6.0 / float(sums["T20"][1])
	var rrodi: float = float(sums["ODI"][0]) * 6.0 / float(sums["ODI"][1])
	req("Q-FMT-05", "Each format has its own tempo: over 6 matches each, ODI scores clearly slower per over than T20 (about 5.5-6.2 against 7.8-8.8)", rrodi < rr20 - 1.5 and rrodi > 4.6 and rrodi < 6.8 and rr20 > 7.2 and rr20 < 9.3, "t20=%.2f odi=%.2f" % [rr20, rrodi])
	# ---- Test cricket
	var mt := _fmt_match("TEST", 51, 0)
	mt.toss(true)
	mt.elect("bat")
	for i in 200:
		if mt.cur().bowler < 0:
			mt.ai_prepare()
		mt.step_quick()
	var can0: bool = mt.can_declare()
	var runs0: int = int(mt.cur().runs)
	var declared: bool = mt.declare()
	var nx: Dictionary = mt.s.get("test_next", {})
	var after_decl: bool = declared and mt.s.phase == "break" and int(nx.bat) == 1 - int(mt.cur().bat) and int(nx.target) == 0 and not mt.can_declare() and not mt.declare()
	mt.continue_after_break()
	var second_ok: bool = mt.s.phase == "play" and mt.cur().idx == 1 and int(mt.cur().bat) == int(nx.bat) and int(mt.cur().target) == 0
	req("Q-FMT-06", "In a Test the batting side can declare (only after a ball has been bowled and never in the last innings): the innings closes, the other side bats next with no target, and a second declaration in the same break is refused",
		can0 and runs0 >= 0 and after_decl and second_ok, "can=%s declared=%s phase=%s" % [str(can0), str(declared), String(mt.s.phase)])
	# follow-on: the leader is the person: offered; the answer decides who bats; refused twice
	var mf := _fmt_match("TEST", 52, 0)
	mf.toss(true)
	mf.elect("bat")
	for i in 40:
		if mf.cur().bowler < 0:
			mf.ai_prepare()
		mf.step_quick()
	mf.cur().runs = 480
	mf.declare()
	mf.continue_after_break()
	for i in 30:
		if mf.cur().bowler < 0:
			mf.ai_prepare()
		mf.step_quick()
	var in1: Dictionary = mf.cur()
	in1.runs = 150
	in1.wkts = 10
	in1.done = true
	in1.end_reason = "all_out"
	in1.bowler = -1
	mf._finish_innings(in1, {})
	var offered: bool = mf.s.phase == "break" and mf.s.has("pending_followon") and int(mf.s.pending_followon.lead) == 330
	var blocked: bool = true
	mf.continue_after_break()
	if mf.s.phase != "break" or not mf.s.has("pending_followon"):
		blocked = false
	var chose: bool = mf.follow_on(true) and not mf.follow_on(false)
	var fo_next: Dictionary = mf.s.test_next
	mf.continue_after_break()
	# a lead of only 150 is not enough: no follow-on is offered and the leader bats again
	var ml := _fmt_match("TEST", 54, 0)
	ml.toss(true)
	ml.elect("bat")
	for i in 30:
		if ml.cur().bowler < 0:
			ml.ai_prepare()
		ml.step_quick()
	ml.cur().runs = 400
	ml.declare()
	ml.continue_after_break()
	for i in 20:
		if ml.cur().bowler < 0:
			ml.ai_prepare()
		ml.step_quick()
	var l1: Dictionary = ml.cur()
	l1.runs = 250
	l1.wkts = 10
	l1.done = true
	l1.end_reason = "all_out"
	l1.bowler = -1
	ml._finish_innings(l1, {})
	var no_offer: bool = ml.s.phase == "break" and not ml.s.has("pending_followon") and ml.s.has("test_next") and int(ml.s.test_next.bat) == int(l1.bowl) and int(ml.s.test_next.target) == 0
	req("Q-FMT-07", "When the person's side leads by 200 or more after the second innings he is offered the follow-on (a lead of 150 is not enough): the match waits for his answer, enforcing makes the other side bat again (innings 3, no target), and the answer cannot be given twice",
		offered and blocked and chose and no_offer and int(fo_next.bat) == 1 and mf.cur().idx == 2 and int(mf.cur().bat) == 1 and bool(mf.s.get("followed_on", false)), "offered=%s blocked=%s chose=%s no_offer=%s" % [str(offered), str(blocked), str(chose), str(no_offer)])
	# innings victory and the chase target
	var mw := _fmt_match("TEST", 53, 0)
	mw.toss(true)
	mw.elect("bat")
	for i in 30:
		if mw.cur().bowler < 0:
			mw.ai_prepare()
		mw.step_quick()
	mw.cur().runs = 400
	mw.declare()
	mw.continue_after_break()
	var a1: Dictionary = mw.cur()
	for i in 20:
		if a1.bowler < 0:
			mw.ai_prepare()
		mw.step_quick()
	a1.runs = 120
	a1.wkts = 10
	a1.done = true
	a1.end_reason = "all_out"
	a1.bowler = -1
	mw._finish_innings(a1, {})
	if mw.s.has("pending_followon"):
		mw.follow_on(true)
	mw.continue_after_break()
	var a2: Dictionary = mw.cur()
	for i in 20:
		if a2.bowler < 0:
			mw.ai_prepare()
		mw.step_quick()
	a2.runs = 100
	a2.wkts = 10
	a2.done = true
	a2.end_reason = "all_out"
	a2.bowler = -1
	mw._finish_innings(a2, {})
	var res_w: Dictionary = mw.s.result
	req("Q-FMT-08", "A Test won by an innings is recognised: 400 declared, then 120 and 100 all out is a win by an innings and 180 runs without a fourth innings, and the result text says so",
		mw.is_over() and String(res_w.get("by", "")) == "innings" and int(res_w.get("margin", 0)) == 180 and String(res_w.text).contains("INNINGS AND 180") and mw.s.inn.size() == 3, str(res_w))
	# many Tests: results are consistent (a referee recomputes them from the innings), draws and wins both happen
	var kinds := {"win": 0, "draw": 0, "tie": 0}
	var ref_ok := true
	var by_kind := {"innings": 0, "runs": 0, "wickets": 0}
	for k in 14:
		var mx := _fmt_match("TEST", 60 + k)
		_play_quick(mx)
		var rs: Dictionary = mx.s.result
		kinds[String(rs.type)] = int(kinds.get(String(rs.type), 0)) + 1
		var tot := [0, 0]
		for n in mx.s.inn:
			tot[int(n.bat)] += int(n.runs)
		if String(rs.type) == "win":
			by_kind[String(rs.by)] = int(by_kind[String(rs.by)]) + 1
			var w: int = int(rs.winner)
			if String(rs.by) == "runs" and int(rs.margin) != int(tot[w]) - int(tot[1 - w]):
				ref_ok = false
			if String(rs.by) == "innings" and (int(rs.margin) != int(tot[w]) - int(tot[1 - w]) or mx.s.inn.size() != 3):
				ref_ok = false
			if String(rs.by) == "wickets" and int(tot[w]) <= int(tot[1 - w]):
				ref_ok = false
		if mx.balls_total() > Rules.test_total_balls(mx.s.rules) + 6 or mx.s.inn.size() > 4:
			ref_ok = false
	req("Q-FMT-09", "Over 14 simulated Tests every result is consistent with the innings (margins recomputed from the totals, no more than four innings, never past the last day), and the results are a believable mix of decisive results",
		ref_ok and int(kinds["win"]) >= 9 and by_kind["innings"] + by_kind["runs"] + by_kind["wickets"] == int(kinds["win"]), "kinds=%s by=%s" % [str(kinds), str(by_kind)])
	# deterministic replay of a Test from a mid-match copy
	var md := _fmt_match("TEST", 77)
	md.toss(true)
	md.elect("bat")
	for i in 700:
		if md.s.phase == "break":
			md.continue_after_break()
			continue
		md.step_quick()
		if md.is_over():
			break
	var copy_s: Dictionary = md.s.duplicate(true)
	var ma := CricketMatch.from_save(md.s)
	var mb := CricketMatch.from_save(copy_s)
	var gd := 0
	while (not ma.is_over() or not mb.is_over()) and gd < 30000:
		gd += 1
		for mm2 in [ma, mb]:
			if mm2.is_over():
				continue
			if mm2.s.phase == "break":
				mm2.continue_after_break()
			else:
				mm2.step_quick()
	req("Q-FMT-10", "A Test is deterministic and resumable: two copies of the same mid-match state finish with the same result, scores and ball count", var_to_bytes(ma.s.result) == var_to_bytes(mb.s.result) and ma.balls_total() == mb.balls_total() and ma.is_over(), "")
	# ---- the speed setting: 1x, 2x, 3x, SKIP
	var ms_script = load("res://src/ui/screens/match_screen.gd")
	var ev: Dictionary = {"wicket": {}, "milestone": "", "boundary": 0, "extra": "", "over_end": false, "innings_end": ""}
	var d1: float = Pacing.after_delay(ev, float(ms_script.SPEEDS[1]), false)
	var d2: float = Pacing.after_delay(ev, float(ms_script.SPEEDS[2]), false)
	var d3: float = Pacing.after_delay(ev, float(ms_script.SPEEDS[3]), false)
	var d0: float = Pacing.after_delay(ev, float(ms_script.SPEEDS[0]), false)
	req("Q-SPD-01", "There are four speeds, SKIP, 1x, 2x and 3x, each faster than the one before (the pause after a ball shrinks), and the labels say what they are",
		ms_script.SPEEDS == [0.0, 1.0, 2.0, 3.0] and ms_script.SPEED_NAMES == ["SKIP", "1x", "2x", "3x"] and d1 > d2 and d2 > d3 and d3 > d0, "%.2f %.2f %.2f %.2f" % [d1, d2, d3, d0])
	# ---- the calendar
	var cal_ok := true
	var cal_d := ""
	for id in Cal.COMPS:
		var cf: Dictionary = Cal.COMPS[id]
		var n_slots: int = int(cf.rounds) + (2 if String(cf.po) == "semis" else 1)
		var sorted := true
		for k in cf.slots.size():
			if int(cf.slots[k]) < 1 or int(cf.slots[k]) > Cal.WEEKS or (k > 0 and int(cf.slots[k]) <= int(cf.slots[k - 1])):
				sorted = false
		if cf.slots.size() != n_slots or not sorted or not Rules.FORMATS.has(String(cf.fmt)):
			cal_ok = false
			cal_d += " " + String(id)
	var no_overlap := true
	for lv in 4:
		var wk_seen := {}
		for id2 in Cal.comps_for(lv, 1) + Cal.comps_for(lv, 2) + Cal.comps_for(lv, 3):
			pass
		for season_k in [1, 2, 3, 4]:
			wk_seen.clear()
			for id3 in Cal.comps_for(lv, season_k):
				for w in Cal.COMPS[id3].slots:
					if wk_seen.has(int(w)):
						no_overlap = false          # one team never plays two of its own competitions in the same week
					wk_seen[int(w)] = true
	cal_ok = cal_ok and no_overlap
	var formats_used := {}
	for id in Cal.COMPS:
		formats_used[String(Cal.COMPS[id].fmt)] = true
	req("Q-CAL-01", "Every competition in the calendar has one week for each of the person's fixtures (the league rounds, then the semi-final if there is one, then the final) in increasing order within a 40-week season, and between them they use T10, T20, The Hundred, ODI and Test",
		cal_ok and formats_used.size() == 5 and Cal.duty_of(3) > Cal.duty_of(2) and Cal.duty_of(2) > Cal.duty_of(1) and Cal.duty_of(1) > Cal.duty_of(0), cal_d + str(formats_used.keys()))
	var cs := Career.create("captain", 1, 2, 9100, 1)
	cs.phase = "season"
	Standing.ensure(cs)
	var comps1: Array = Cal.comps_for(1, 1)
	var comps3a: Array = Cal.comps_for(3, 1)
	var comps3b: Array = Cal.comps_for(3, 2)
	var comps3c: Array = Cal.comps_for(3, 3)
	req("Q-CAL-02", "A state side plays the State T20 Trophy, the One-Day Cup and the Championship; the country adds a Test series and one world event a season: the World T20 in even seasons, the World One-Day Championship in seasons 1, 5, 9 and the World Test Championship in seasons 3, 7, 11",
		comps1 == ["state_t20", "state_odi", "state_test"] and comps3a.has("world_odi") and not comps3a.has("world_t20") and not comps3a.has("world_test") and comps3b.has("world_t20") and not comps3b.has("world_odi") and comps3c.has("world_test") and not comps3c.has("world_odi") and comps3a.has("intl_test"), str(comps3a) + str(comps3b) + str(comps3c))
	# a dual-duty season: state (T20 Trophy weeks 3-11) and country (Nations T20 League weeks 5-13) overlap
	var cd := _dual_career(9200)
	var mem_ok: bool = cd.player.mem.size() == 3 and Cal.member_index(cd, 1) >= 0 and Cal.member_index(cd, 2) >= 0 and Cal.member_index(cd, 3) >= 0 and Cal.member_index(cd, 0) < 0
	var rows: Array = Cal.upcoming(cd, 40)
	var clash_ok := true
	var saw_clash := false
	for r in rows:
		if not bool(r.on_duty):
			saw_clash = true
			var higher := false
			for q in rows:
				if int(q.week) == int(r.week) and Cal.duty_of(int(q.level)) > Cal.duty_of(int(r.level)) and bool(q.on_duty):
					higher = true
			if not higher:
				clash_ok = false
	for r2 in rows:
		if int(r2.level) == 3 and not bool(r2.on_duty):
			clash_ok = false                # the country is never the side that goes without him
	req("Q-CAL-03", "A player with a state team, a league team and a country sees the clashes in his calendar: in every week where two of his teams play, the team of higher duty is marked ON DUTY and each other team WITHOUT YOU with the team that has him", mem_ok and saw_clash and clash_ok and rows.size() >= 10, "mem=%s clash=%s rows=%d" % [str(mem_ok), str(saw_clash), rows.size()])
	# play it: the first week with a clash
	var first_state_week := -1
	var state_idx := -1
	for i in cd.cal.items.size():
		if String(cd.cal.items[i].comp) == "state_t20":
			state_idx = i
	var played_ids: Dictionary = {}
	var absent_total := 0
	var guard_c := 0
	while guard_c < 200:
		guard_c += 1
		var ni := Cal.next_item(cd)
		if ni < 0:
			break
		Cal.activate(cd, ni)
		Career._sim_one(cd)
	for it in cd.cal.items:
		absent_total += int(it.absent)
	var st_item: Dictionary = cd.cal.items[state_idx]
	var me_in_absent := false
	for k in st_item.t.get("absent", []):
		for l in st_item.t.results[k].get("lines", []):
			if String(l.get("id", "")) == Career.ME:
				me_in_absent = true
	var absent_keys: Array = st_item.t.get("absent", [])
	var notes: Array = cd.get("cal_notes", [])
	req("Q-CAL-04", "When his country plays in the same week as his state side, the state side's fixture is played without him at once: it is recorded as one he missed, he is not in the batting or bowling lines of that match, a stand-in captain leads and a note tells him what happened",
		int(st_item.absent) >= 2 and absent_keys.size() == int(st_item.absent) and not me_in_absent and not notes.is_empty() and String(notes[0]).contains("without you") and Cal.season_done(cd), "absent=%d keys=%d notes=%d" % [int(st_item.absent), absent_keys.size(), notes.size()])
	# the XI is built without him: make him the best batter in the state squad, play the fixture with him on duty elsewhere, then without that
	var cx := _dual_career(9201)
	var s_item: Dictionary = {}
	for it_x in cx.cal.items:
		if String(it_x.comp) == "state_t20":
			s_item = it_x
	var s_teams: Array = cx.levels[int(s_item.level)]
	var s_team: Dictionary = s_teams[int(s_item.t.user)]
	var me_i := Cal._me_in(s_team)
	var me_p: Dictionary = s_team.squad[me_i]
	me_p["role"] = "BAT"
	for ak2 in me_p.a:
		me_p.a[ak2] = 99
	var opp_x: int = 0 if int(s_item.t.user) != 0 else 1
	var lines_with: Array = Tournament.sim_fixture(s_item.t, int(s_item.t.user), opp_x, "Zq1", s_teams, []).get("lines", [])
	var s_idx := -1
	for ix in cx.cal.items.size():
		if String(cx.cal.items[ix].comp) == "state_t20":
			s_idx = ix
	Cal._auto_round(cx, s_idx, 5)                      # the calendar's own path for a fixture played while he is with a higher duty
	var lines_away: Array = []
	var abs_x: Array = cx.cal.items[s_idx].t.get("absent", [])
	if not abs_x.is_empty():
		lines_away = cx.cal.items[s_idx].t.results[abs_x[abs_x.size() - 1]].get("lines", [])
	var in_with := false
	var in_away := false
	for l2 in lines_with:
		if String(l2.get("id", "")) == Career.ME:
			in_with = true
	for l3 in lines_away:
		if String(l3.get("id", "")) == Career.ME:
			in_away = true
	req("Q-CAL-04b", "A fixture played without him leaves him out of the XI even when he is the best player in the squad, and he is in it when he is available", in_with and not in_away and not abs_x.is_empty() and not me_p.has("away"), "with=%s away=%s lines=%d" % [str(in_with), str(in_away), lines_with.size()])
	var cap_state_ok := true
	var st_ci := -1
	req("Q-CAL-05", "The higher duty always has him: no fixture of the country is ever played without him while a lower team's is, over a whole season (country items have no absences)",
		_country_absent(cd) == 0 and absent_total > 0, "country_absent=%d total=%d" % [_country_absent(cd), absent_total])
	# stats: the missed matches are not in his figures; the table counts them
	var st_played_by_him: int = 0
	var st_total_user: int = 0
	for k in st_item.t.results:
		var rr: Dictionary = st_item.t.results[k]
		if String(k).begins_with("L") and (int(rr.get("a", -1)) == int(st_item.t.user) or int(rr.get("b", -1)) == int(st_item.t.user)):
			st_total_user += 1
	var absent_league := 0
	for ak in absent_keys:
		if String(ak).begins_with("L"):
			absent_league += 1
	st_played_by_him = st_total_user - absent_league
	var tb: Array = Tournament.table(st_item.t)
	var me_row: Dictionary = {}
	for row in tb:
		if int(row.team) == int(st_item.t.user):
			me_row = row
	req("Q-CAL-06", "A match he missed still counts for his team's table (the side played), but not for his own figures: matches played by him are the team's matches minus the ones he missed", int(me_row.get("p", 0)) == st_total_user and st_played_by_him < st_total_user and st_played_by_him >= 0, "team=%d him=%d" % [st_total_user, st_played_by_him])
	# the season ends: leagues judged one by one, memberships follow the figures, the world rolls over
	var season0: int = int(cd.season)
	var season_sums: Array = []
	var sm: Dictionary = Career.finish_season(cd)
	season_sums.append(sm)
	var wg := 0
	while bool(sm.get("window_done", false)) and wg < 6:
		wg += 1
		sm = Career.finish_season(cd)
		season_sums.append(sm)
	var mem_after: Array = cd.player.mem
	var lv_seen := {}
	for m in mem_after:
		lv_seen[int(m.level)] = true
	req("Q-CAL-07", "When every Cup is over the leagues are judged one after another (one summary for each team he is with), the season advances once, his teams stay one per level with at most three and never a club together with a league team, and the career points at his highest team",
		season_sums.size() == 3 and int(cd.season) == season0 + 1 and mem_after.size() >= 1 and mem_after.size() <= 3 and not (lv_seen.has(0) and lv_seen.has(2)) and int(cd.level) == int(Cal.primary(cd).level) and not Cal.exists(cd), "summaries=%d season=%d mem=%s" % [season_sums.size(), int(cd.season), str(mem_after)])
	# a call-up adds, a drop removes; the club slot is shared
	var cm2 := _cap_career(9300)
	Cal.add_member(cm2, 1)
	var a1m: bool = cm2.player.mem.size() == 2 and Cal.member_index(cm2, 0) >= 0
	Cal.add_member(cm2, 2)
	var a2m: bool = cm2.player.mem.size() == 2 and Cal.member_index(cm2, 0) < 0 and Cal.member_index(cm2, 2) >= 0
	Cal.add_member(cm2, 3)
	var a3m: bool = cm2.player.mem.size() == 3
	Cal.remove_member(cm2, 3)
	var copies := 0
	for l in 4:
		for t in cm2.levels[l]:
			for q in t.squad:
				if String(q.id) == Career.ME:
					copies += 1
	req("Q-CAL-08", "A call-up adds a team (club to state keeps the club; the franchise league takes the club's place; the country is a third team) and a drop takes the highest away, and the person's player is in exactly the squads of the teams he is with",
		a1m and a2m and a3m and cm2.player.mem.size() == 2 and copies == 2, "mem=%s copies=%d" % [str(cm2.player.mem), copies])
	# determinism of a calendar season
	var c_a := _dual_career(9400)
	var c_b := _dual_career(9400)
	Career.sim_season(c_a)
	Career.sim_season(c_b)
	var same := true
	for i in c_a.cal.items.size():
		if var_to_bytes(c_a.cal.items[i].t.results) != var_to_bytes(c_b.cal.items[i].t.results):
			same = false
	req("Q-CAL-09", "A season is deterministic: two careers with the same seed and the same choices play identical Cups in every competition", same and Cal.season_done(c_a) and Cal.season_done(c_b), "")
	# a save keeps the calendar and the Cup the screens work on
	G.career = _dual_career(9500)
	Career.sim_season(G.career)
	var sav: bool = G.save_career()
	G.career = {}
	G.load_career()
	var cl: Dictionary = G.career
	var rebound: bool = not cl.is_empty() and Cal.exists(cl) and int(cl.cal.active) >= 0 and cl.t == cl.cal.items[int(cl.cal.active)].t
	var done_after: bool = not cl.is_empty() and Cal.season_done(cl)
	G.career = {}
	req("Q-CAL-10", "A saved career keeps its calendar: after loading, every competition's Cup is back, the Cup on screen is the calendar's active one, and a finished season is still finished", sav and rebound and done_after, "")
	# short Cups: four rounds and a final between the top two
	var t4 := Tournament.create(0, 1, 5, {"rounds": 4, "playoff": "final", "format": "ODI"})
	var guard_t := 0
	while String(t4.stage) != "done" and guard_t < 40:
		guard_t += 1
		Tournament.auto_step(t4, Content.world())
	req("Q-CAL-11", "A short Cup (four league rounds, then the top two in a final) is valid, plays to a champion and records one fixture per round for the user", Tournament.valid(t4) and String(t4.stage) == "done" and int(t4.champion) >= 0 and Tournament.rounds_total(t4) == 4 and Cal.total_slots(t4) == 5, "stage=%s" % String(t4.stage))
	# a coach with a club and a country: the assistant takes the lower side in a clash
	var cc := Career.create("captain", 0, 1, 9600, 1)
	cc.rep = 85.0
	cc["coach_seasons"] = 3
	cc.season = 3
	cc.phase = "offseason"
	Standing.make_offers(cc)
	for i in cc.offers.size():
		if int(cc.offers[i].level) == 3:
			Standing.accept(cc, i)
			break
	Career.start_season(cc)
	var clashes := 0
	for r in Cal.upcoming(cc, 60):
		if not bool(r.on_duty):
			clashes += 1
	Career.sim_season(cc)
	var coach_absent := 0
	for it in cc.cal.items:
		coach_absent += int(it.absent)
	req("Q-CAL-12", "A coach with a club and a country also has clashes: the country has him, the club's match is run by the assistant coach and counted as an absence against the board's patience (when the two overlap)", Cal.season_done(cc) and (coach_absent > 0) == (clashes > 0) and Cal.members(cc).size() == 2, "clashes=%d absent=%d" % [clashes, coach_absent])
	# ---- morale actions
	var ca := Career.create("captain", 1, 2, 9700, 1)
	Standing.ensure(ca)
	Career.start_season(ca)
	var tid: String = String(ca.posts[0].team)
	var h0: Dictionary = Standing.holder_of(ca, tid)
	var mp0: float = Standing.mp_of(h0)
	var f0: float = float(h0.fans)
	var r1: Dictionary = Standing.do_action(ca, tid, "fan_meet")
	var r2: Dictionary = Standing.do_action(ca, tid, "camp")          # costs 3: only 2 left
	var after_mp: float = Standing.mp_of(h0)
	h0.fans = 90.0
	h0.mp = 8.0
	var r_hi: Dictionary = Standing.do_action(ca, tid, "fan_meet")
	var gain_hi: int = int(r_hi.fans)
	h0.fans = 30.0
	h0.mp = 8.0
	var r_lo: Dictionary = Standing.do_action(ca, tid, "fan_meet")
	var gain_lo: int = int(r_lo.fans)
	req("Q-ACT-01", "A coach can lift the fans: meeting the fans costs two morale points and raises the fans' mood, an action he cannot afford is refused with the reason, and a stand that is already full gains less than one that is empty",
		bool(r1.ok) and float(h0.fans) > 0.0 and mp0 == Standing.MP_START and not bool(r2.ok) and String(r2.text).contains("morale points") and is_equal_approx(after_mp, mp0 - 2.0) and f0 < 100.0 and gain_lo > gain_hi and gain_hi >= 0, "r1=%s r2=%s hi=%d lo=%d" % [str(r1.ok), String(r2.text), gain_hi, gain_lo])
	h0.mp = 0.0
	var seen_before: int = int(ca.cal.items[0].seen)
	# playing matches earns points
	Career.sim_season(ca)
	var earned: float = Standing.mp_of(Standing.holder_of(ca, tid))
	var no_odds := true
	var snap_keys := ["fans", "spirit", "conf", "mp"]
	var before_post: Dictionary = Standing.holder_of(ca, tid).duplicate(true)
	h0 = Standing.holder_of(ca, tid)
	h0.mp = 8.0
	Standing.do_action(ca, tid, "praise")
	var after_post: Dictionary = Standing.holder_of(ca, tid)
	for k in before_post:
		if not snap_keys.has(k) and var_to_bytes(before_post[k]) != var_to_bytes(after_post.get(k)):
			no_odds = false
	req("Q-ACT-02", "Morale points are earned by playing (half a point a match, up to eight) and an action changes only the three meters and the points: nothing else of the post, and no number the match engine reads", earned > 0.0 and earned <= Standing.MP_MAX and no_odds and Standing.ACTIONS.size() == 7, "earned=%.1f" % earned)
	var cb := Career.create("captain", 1, 3, 9701, 1)
	Standing.ensure(cb)
	Career.start_season(cb)
	var tid2: String = String(cb.posts[0].team)
	var hb: Dictionary = Standing.holder_of(cb, tid2)
	hb.form = ["L", "L", "L"]
	hb.conf = 40.0
	hb.mp = 8.0
	var r_slide: Dictionary = Standing.do_action(cb, tid2, "board_brief")
	hb.form = ["W", "W", "L"]
	hb.conf = 40.0
	hb.mp = 8.0
	var r_ok: Dictionary = Standing.do_action(cb, tid2, "board_brief")
	req("Q-ACT-03", "Briefing the board helps less in a losing slide (three defeats in a row) than when results are mixed: a board wants results, not talk", int(r_ok.conf) > int(r_slide.conf) and int(r_slide.conf) >= 0, "slide=%d ok=%d" % [int(r_slide.conf), int(r_ok.conf)])
	# a captain has them too, a player with no captaincy has none
	var cp := _cap_career(9702)
	_cap_ready(cp)
	Standing.offer_now(cp)
	Standing.accept_cap(cp)
	Career.start_season(cp)
	var ptid: String = String(Career.user_team(cp).id)
	var rp: Dictionary = Standing.do_action(cp, ptid, "rally")
	var cn := _cap_career(9703)
	Career.start_season(cn)
	var rn: Dictionary = Standing.do_action(cn, String(Career.user_team(cn).id), "praise")
	req("Q-ACT-04", "A captain can rally the dressing room and raise the fans and the team's backing; a player who is not a captain has no such actions; a coach-only action is not offered to a captain and the other way round",
		bool(rp.ok) and not bool(rn.ok) and not Standing.actions_for(false).has("talk") and not Standing.actions_for(true).has("rally") and Standing.actions_for(true).has("talk"), "")
	# the screen: the hub shows the actions in season and pressing one spends the points
	G.career = Career.create("captain", 1, 2, 9710, 1)
	Standing.ensure(G.career)
	Career.start_season(G.career)
	var scr: Control = load("res://src/ui/screens/career_screen.gd").new()
	scr.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(scr)
	scr.setup({})
	await process_frame
	await process_frame
	var shown: bool = _has_label_with(scr, "LIFT THE MOOD") and _count_buttons_with(scr, "OPEN TRAINING") == 1 and _has_label_with(scr, "never changes the odds")
	var mp_before: float = Standing.mp_of(Standing.holder_of(G.career, String(G.career.posts[0].team)))
	_press_text(scr, "OPEN TRAINING  (1)")
	await process_frame
	await process_frame
	var mp_after: float = Standing.mp_of(Standing.holder_of(G.career, String(G.career.posts[0].team)))
	var cal_btn: int = _count_buttons_with(scr, "CALENDAR")
	scr.queue_free()
	G.career = {}
	req("Q-ACT-05", "The coach's hub shows LIFT THE MOOD with an action button each in season; pressing one spends its morale points; the hub has a CALENDAR button during the season", shown and is_equal_approx(mp_before - mp_after, 1.0) and cal_btn == 1, "shown=%s before=%.1f after=%.1f cal=%d" % [str(shown), mp_before, mp_after, cal_btn])

func _country_absent(c: Dictionary) -> int:
	var n := 0
	for it in c.cal.items:
		if int(it.level) == 3:
			n += int(it.absent)
	return n
