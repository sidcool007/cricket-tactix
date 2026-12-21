extends RefCounted
## Rules enforcement, invariants, determinism, strike logic and recovery.

const Data = preload("res://engine/core/data.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")
const Policy = preload("res://tools/baseline_policy.gd")
const Scorecard = preload("res://engine/stats/scorecard.gd")
const Checkpoint = preload("res://engine/persistence/checkpoint.gd")


func _new_engine(seed_v: int, a := "ind", b := "aus"):
	var n: Dictionary = Data.nations()
	return Engine_.new(Data.rules(), Data.model(), n[a], n[b], seed_v)


func _played(seed_v: int, a := "ind", b := "aus"):
	var e = _new_engine(seed_v, a, b)
	Policy.new(seed_v + 1).play_match(e)
	return e


func test_full_match_completes_consistently(t) -> void:
	for s in 60:
		var e = _played(s)
		t.ok(e.is_complete(), "match completes (seed %d)" % s)
		t.eq(e.innings_scores.size(), 2, "two innings")
		t.eq(Scorecard.verify(e), [], "scorecard consistent (seed %d)" % s)
		var r: Dictionary = e.result
		var a: Dictionary = e.innings_scores[0]
		var b: Dictionary = e.innings_scores[1]
		match r.kind:
			"runs":
				t.ok(a.runs > b.runs and r.margin == a.runs - b.runs, "runs margin")
			"wickets":
				t.ok(b.runs > a.runs and r.margin == 10 - b.wkts, "wickets margin")
			"tie":
				t.eq(a.runs, b.runs, "tie means equal scores")
		if r.kind != "wickets":
			t.ok(b.runs <= a.runs, "chase never exceeds target without winning")


func test_rule_enforcement(t) -> void:
	var e = _new_engine(1)
	t.ok(e.set_bowler("aus_08").has("error"), "no bowling before toss/innings")
	e.do_toss(0, "bat")
	e.start_innings()
	t.eq(e.bat_team, 0, "toss winner chose to bat")
	var bowlers: Array = e.legal_bowlers()
	t.ok(not bowlers.is_empty(), "bowlers available")
	t.ok(e.set_bowler("aus_01").has("error"), "non-bowler rejected")
	var b: String = bowlers[0]
	t.eq(e.set_bowler(b), {}, "legal bowler accepted")
	var reps: Array = e.legal_deliveries(b)
	var style: String = e.player(b).bowling.style
	t.ok(e.play_ball("googly" if style == "pace" else "yorker", 4, "balanced").has("error"), "impossible delivery rejected")
	t.ok(e.play_ball(reps[0], 5, "balanced").has("error"), "intent 5 rejected")
	t.ok(e.play_ball(reps[0], 0, "balanced").has("error"), "intent 0 (no zero button) rejected")
	t.ok(e.play_ball(reps[0], 4, "death_overs").has("error"), "death preset rejected in powerplay")
	t.ok(e.play_ball(reps[0], 4, "boundary_protection").has("error"), "boundary_protection rejected in powerplay")
	t.eq(e.events.size(), 0, "rejected inputs change nothing")
	t.ok(not e.play_ball(reps[0], 4, "powerplay").has("error"), "valid ball accepted")


func test_bowler_limits_and_no_consecutive_overs(t) -> void:
	for s in 20:
		var e = _played(s)
		var by_over := {}
		for ev in e.events:
			var k := "%d_%d" % [ev.innings, ev.over]
			by_over[k] = ev.bowler
		for i in 2:
			for o in range(1, 20):
				var prev = by_over.get("%d_%d" % [i, o - 1])
				var cur = by_over.get("%d_%d" % [i, o])
				if prev != null and cur != null:
					t.ok(prev != cur, "same bowler in consecutive overs (seed %d)" % s)


func test_determinism_and_replay(t) -> void:
	var a = _played(123)
	var b = _played(123)
	t.eq(var_to_str(a.events), var_to_str(b.events), "same seed -> identical event log")
	var c = _played(124)
	t.ok(var_to_str(a.events) != var_to_str(c.events), "different seed -> different log")
	var n: Dictionary = Data.nations()
	var r = Engine_.replay(Data.rules(), Data.model(), n.ind, n.aus, 123, a.decisions)
	t.eq(var_to_str(r.events), var_to_str(a.events), "replay from decisions reproduces events")
	t.eq(r.result, a.result, "replay reproduces result")


func test_strike_and_free_hit_oracle(t) -> void:
	## Independent re-derivation of strike changes, free hits and wickets from events.
	for s in 80:
		var e = _played(1000 + s, "pak", "rsa")
		var evs: Array = e.events
		var seen_nb := false
		for i in evs.size() - 1:
			var ev: Dictionary = evs[i]
			var nx: Dictionary = evs[i + 1]
			if ev.innings != nx.innings:
				continue
			if ev.extra == "no_ball":
				seen_nb = true
				t.ok(nx.free_hit, "ball after no-ball is a free hit")
			if ev.free_hit and ev.extra == "":
				t.ok(not nx.free_hit, "free hit consumed by a legal ball")
			if ev.free_hit or ev.extra == "no_ball":
				t.ok(ev.wicket == null or ev.wicket.kind == "run_out", "only run-out on free hit / no-ball")
			if ev.wicket == null and ev.extra != "wide":
				var swap: int = ev.bat_runs + (ev.extra_runs if ev.extra in ["bye", "leg_bye"] else 0)
				var end_of_over: bool = ev.legal and (ev.ball_in_over == 5)
				var odd: bool = swap % 2 == 1
				var expect_striker: String = ev.non_striker if (odd != end_of_over) else ev.striker
				t.eq(nx.striker, expect_striker, "striker after odd runs / over end")
			if ev.extra == "wide" and ev.wicket == null:
				t.eq(nx.striker, ev.striker, "wide does not change strike")
			if ev.legal:
				t.ok(ev.ball_in_over == (ev.score_after.balls - 1) % 6, "ball_in_over consistent")
		var last: Dictionary = evs[evs.size() - 1]
		t.ok(last.innings_end != "", "final event ends the innings")
		for ev in evs:
			if ev.innings_end == "overs_complete":
				t.eq(ev.score_after.balls, 120, "overs_complete only after 120 legal balls")
			if ev.innings_end == "all_out":
				t.eq(ev.score_after.wkts, 10, "all_out only at 10 wickets")
			if ev.innings_end == "target_reached":
				t.eq(ev.innings, 1, "target only in the chase")
				t.ok(ev.score_after.runs >= e.target, "target_reached means target met")


func test_snapshot_resume_equals_uninterrupted(t) -> void:
	var n: Dictionary = Data.nations()
	for s in 12:
		var full = _played(500 + s)
		# Interrupt at a random fully-resolved delivery, restore from snapshot, finish.
		var cut: int = 20 + (s * 37) % 180
		var e = _new_engine(500 + s)
		var pol = Policy.new(500 + s + 1)
		var tt: Dictionary = pol.toss()
		e.do_toss(tt.winner, tt.choice)
		while not e.is_complete() and e.events.size() < cut:
			if e.status == "innings_ready" or e.status == "innings_break":
				e.start_innings()
			if e.status == "need_bowler":
				e.set_bowler(pol.pick_bowler(e))
			var b: Dictionary = pol.pick_ball(e)
			e.play_ball(b.d, b.i, b.f, b.l, b.m)
		var snap: Dictionary = str_to_var(var_to_str(e.to_dict()))   # full serialisation round trip
		var resumed = Engine_.from_dict(snap)
		t.eq(var_to_str(resumed.to_dict()), var_to_str(e.to_dict()), "snapshot round-trips exactly")
		# finish resumed with the same policy stream position
		while not resumed.is_complete():
			if resumed.status == "innings_ready" or resumed.status == "innings_break":
				resumed.start_innings()
			if resumed.status == "need_bowler":
				resumed.set_bowler(pol.pick_bowler(resumed))
			var b2: Dictionary = pol.pick_ball(resumed)
			resumed.play_ball(b2.d, b2.i, b2.f, b2.l, b2.m)
		t.eq(var_to_str(resumed.events), var_to_str(full.events), "resumed match == uninterrupted match (cut %d)" % cut)


func test_checkpoint_file_safety(t) -> void:
	var path := "user://test_checkpoint.ctx"
	Checkpoint.delete(path)
	var e1 = _new_engine(9)
	e1.do_toss(1, "field")
	t.ok(Checkpoint.save(path, e1.to_dict()), "save ok")
	e1.start_innings()
	t.ok(Checkpoint.save(path, e1.to_dict()), "second save ok (keeps .bak)")
	var loaded: Dictionary = Checkpoint.load_latest(path)
	t.eq(loaded.status, "need_bowler", "latest checkpoint loaded")
	# Corrupt the main file: loader must fall back to the previous good checkpoint.
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	f.seek(f.get_length() - 10)
	f.store_string("CORRUPTED!")
	f.close()
	var fallback: Dictionary = Checkpoint.load_latest(path)
	t.eq(fallback.status, "innings_ready", "corrupt file falls back to .bak")
	# Truncated file.
	var g := FileAccess.open(path, FileAccess.WRITE)
	g.store_string("CTX1 deadbeef\npartial")
	g.close()
	Checkpoint.delete(path + ".bak")
	t.ok(Checkpoint.load_latest(path).is_empty(), "truncated file with no backup yields empty, no crash")
	Checkpoint.delete(path)
