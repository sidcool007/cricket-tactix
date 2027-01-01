extends SceneTree
## Engine correctness tests. Run: godot --headless --script tests/run_tests.gd
var fails := 0
var checks := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", msg)

func _init() -> void:
	test_invariants()
	test_determinism_and_save()
	test_repertoire_and_rules()
	test_free_hit_and_extras()
	test_powerplay_field()
	test_super_over_and_result()
	test_daily_and_read_rule()
	test_save_recovery()
	test_input_hardening()
	test_intent_fidelity()
	test_cosmetic_rewards()
	test_xp_not_farmable()
	test_sim_over()
	test_analysis_consistency()
	test_ui_token_lint()
	print("\n%d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)

func test_daily_and_read_rule() -> void:
	print("Daily streak and predictability rule")
	ok(Streak.live(10, 4, 10) == 4, "streak alive on same day")
	ok(Streak.live(10, 4, 11) == 4, "streak alive next day")
	ok(Streak.live(10, 4, 12) == 0, "streak lapses after a missed day")
	ok(Streak.after_win(-1, 0, 100) == 1, "first win starts a streak")
	ok(Streak.after_win(99, 3, 100) == 4, "consecutive day extends")
	ok(Streak.after_win(100, 3, 100) == 3, "second win the same day does not extend")
	ok(Streak.after_win(90, 7, 100) == 1, "gap resets to one")
	# repeating an attacking intent raises the bowling side's skill bonus; ones and variety do not
	var m := SimLib.make_match(5, 0, 1, 1, 20)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	m.set_bowler(AI.quick_bowler(m, rng))
	if m.cur().field_stale:
		m.set_field(AI.quick_field(m))
	var dv: Dictionary = AI.quick_delivery(m, rng)
	ok(float(m.ball_ctx(4, dv).read_pen) == 0.0, "no read bonus on a fresh innings")
	for i in 3:
		m.play_ball(4, AI.quick_delivery(m, rng))
	ok(float(m.ball_ctx(4, dv).read_pen) > 0.0, "repeating intent 4 gives the bowlers a read")
	ok(float(m.ball_ctx(1, dv).read_pen) == 0.0, "intent 1 is never read")
	ok(float(m.ball_ctx(6, dv).read_pen) == 0.0, "switching intent clears the read")

func run_match(seed_v: int, a: int, b: int, diff: int = 1, overs: int = 20, collect: Array = []) -> CricketMatch:
	var m := SimLib.make_match(seed_v, a, b, diff, overs)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat" if seed_v % 2 == 0 else "bowl")
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		collect.append(m.step_quick())
	return m

func test_invariants() -> void:
	print("Scorecard invariants")
	for k in 60:
		var evs: Array = []
		var m := run_match(100 + k, k % 8, (k * 5 + 3) % 8 if (k * 5 + 3) % 8 != k % 8 else (k + 1) % 8, k % 4, [20, 10, 5][k % 3], evs)
		ok(m.is_over(), "match %d finished" % k)
		for n in m.s.inn:
			var bat_runs := 0
			var wk := 0
			for i in 11:
				bat_runs += n.bc[i].runs
			var ex: Dictionary = n.extras
			ok(bat_runs + ex.w + ex.nb + ex.b + ex.lb + ex.pre == n.runs, "m%d inn%d batter runs + extras == total (%d+%d vs %d)" % [k, n.idx, bat_runs, ex.w + ex.nb + ex.b + ex.lb, n.runs])
			var bowl_runs := 0
			var bowl_balls := 0
			var bw := 0
			for i in 11:
				bowl_runs += n.wc[i].runs
				bowl_balls += n.wc[i].balls
				bw += n.wc[i].wkts
				ok(n.wc[i].balls <= n.rules.max_bowler_overs * 6 + 6, "bowler quota respected")
			ok(bowl_runs == n.runs - ex.b - ex.lb - ex.pre, "bowler runs match innings (m%d inn%d: %d vs %d)" % [k, n.idx, bowl_runs, n.runs - ex.b - ex.lb])
			ok(bowl_balls == n.balls, "bowler balls == legal balls")
			var out_count := 0
			var runouts := 0
			for i in 11:
				if n.bc[i].state == "out":
					out_count += 1
					if String(n.bc[i].how).begins_with("run out"):
						runouts += 1
			ok(out_count == n.wkts, "dismissed batters == wickets")
			ok(bw == n.wkts - runouts, "bowler wickets exclude run-outs")
			ok(n.wkts <= n.rules.max_wickets, "wickets <= max")
			ok(n.balls <= n.rules.overs * 6, "balls <= max")
			ok(n.fow.size() == n.wkts, "FOW size")
			if n.target > 0 and n.end_reason == "overs":
				ok(n.runs < n.target, "chase not complete if overs end by overs")
		var r: Dictionary = m.s.result
		ok(r.has("type"), "result present")
		if r.type == "win" and m.s.inn.size() == 2:
			var f: Dictionary = m.s.inn[0]
			var s2: Dictionary = m.s.inn[1]
			if r.by == "runs":
				ok(f.runs - s2.runs == r.margin and s2.runs < s2.target, "win by runs margin")
			else:
				ok(s2.runs >= s2.target, "chase target reached")
		for ev in evs:
			ok(ev.runs >= 0, "non-negative runs")

func test_determinism_and_save() -> void:
	print("Determinism and save/restore")
	var a := run_match(777, 1, 2)
	var b := run_match(777, 1, 2)
	ok(var_to_bytes(a.s) == var_to_bytes(b.s), "same seed => identical match state")
	# interrupt mid-innings, round-trip through bytes, resume
	var m := SimLib.make_match(4242, 0, 3, 2)
	m.toss(false)
	if m.s.phase == "toss": m.elect("bat")
	var n := 0
	while n < 77:
		m.step_quick()
		n += 1
	var snap := var_to_bytes(m.s)
	var m2 := CricketMatch.from_save(bytes_to_var(snap))
	while not m.is_over():
		if m.s.phase == "break":
			m.continue_after_break()
			m2.continue_after_break()
			continue
		m.step_quick()
		m2.step_quick()
	ok(var_to_bytes(m.s) == var_to_bytes(m2.s), "resumed match is identical to uninterrupted match")
	ok(SaveStore.roundtrip_ok(m.s), "SaveStore checksum roundtrip")

func test_repertoire_and_rules() -> void:
	print("Repertoire and bowling rules")
	var w := Content.world()
	for t in w:
		for p in t.squad:
			var rep := Pl.repertoire(p)
			if not Pl.can_bowl(p):
				ok(rep.is_empty(), "non-bowler has no deliveries")
				continue
			ok(rep.size() >= 3 or Pl.is_spin(p), "%s has options" % p.name)
			for d in rep:
				if Pl.is_spin(p):
					ok(d in ["stock", "topspinner", "googly", "flipper", "slider", "arm_ball"], "spinner delivery valid")
					ok(d != "googly" or p.kind == "legspin", "only leg-spinners bowl googlies")
					ok(d != "flipper" or p.kind == "legspin", "flipper only for leg-spin")
				else:
					ok(d in ["yorker", "good", "full", "short", "bouncer", "slower"], "pace delivery valid")
	var m := SimLib.make_match(9, 0, 1, 1)
	m.toss(true)
	if m.s.phase == "toss": m.elect("bat")
	m.ai_prepare()
	var inn := m.cur()
	ok(inn.bowler >= 0, "AI chose a bowler")
	# bouncer limit
	var bi: int = inn.bowler
	var bouncer_ok := false
	for d in m.deliveries(bi):
		if d.type == "bouncer": bouncer_ok = true
	if bouncer_ok:
		inn.over_bouncers = 2
		var still := false
		for d in m.deliveries(bi):
			if d.type == "bouncer" and d.ok: still = true
		ok(not still, "bouncer disabled after limit")
	# over completion: after 6 legal balls bowler resets and strike rotates correctly
	inn.over_bouncers = 0
	var st0: int = inn.striker
	var legal := 0
	var swaps := 0
	while legal < 6:
		var ev := m.step_quick()
		if ev.legal: legal += 1
		if ev.over_end: break
	ok(inn.bowler == -1 and inn.last_bowler == bi, "bowler cleared at end of over, last bowler recorded")
	ok(inn.balls == 6 and inn.overs.size() == 2, "overs list advanced")

func test_free_hit_and_extras() -> void:
	print("Free hit and extras")
	var fh := 0
	var viol := 0
	var wides := 0
	var nbs := 0
	for k in 40:
		var evs: Array = []
		run_match(300 + k, k % 8, (k + 3) % 8, 1, 20, evs)
		var prev_nb := false
		for ev in evs:
			if ev.free_hit:
				fh += 1
				if not ev.wicket.is_empty() and ev.wicket.kind != "run_out":
					viol += 1
			if ev.extra == "wide": wides += 1; ok(not ev.legal, "wide is not a legal ball")
			if ev.extra == "noball": nbs += 1; ok(not ev.legal, "no-ball is not a legal ball")
	ok(fh > 0, "free hits occurred (%d)" % fh)
	ok(viol == 0, "no non-run-out dismissals on free hits")
	ok(wides > 20 and nbs > 0, "extras occur (w=%d nb=%d)" % [wides, nbs])

func test_powerplay_field() -> void:
	print("Fielding restrictions")
	var rules := Rules.t20()
	for id in Field.IDS:
		var pp := Field.positions(id, true, rules)
		ok(Field.outside_count(pp) <= 2, "%s legal in powerplay" % id)
		var np := Field.positions(id, false, rules)
		ok(Field.outside_count(np) <= 5, "%s legal outside powerplay" % id)
		ok(pp.size() == 9, "nine fielders")

func test_super_over_and_result() -> void:
	print("Ties and super overs")
	var found_tie := false
	for k in 400:
		var m := SimLib.make_match(5000 + k, k % 8, (k + 1) % 8, 1, 5)
		m.toss(true)
		if m.s.phase == "toss": m.elect("bat")
		var guard := 0
		while not m.is_over() and guard < 2000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		if m.s.inn.size() > 2:
			found_tie = true
			ok(m.s.inn[2].so and m.s.inn[2].rules.overs == 1, "super over is 1 over")
			ok(m.s.inn[2].rules.max_wickets == 2, "super over has 2 wickets")
			ok(m.s.result.type == "win" or m.s.super_n >= 3, "super over resolves the match or ends tied after 3")
			break
	ok(found_tie, "a tied match reached a super over")

func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()

func test_save_recovery() -> void:
	print("Save recovery")
	var slot := "unit_test_slot"
	var base := "user://%s.sav" % slot
	SaveStore.remove(slot)
	var m := run_match(321, 0, 1, 1, 5)
	var data := {"m": m.s, "ctx": {"mode": "quick"}}
	ok(SaveStore.roundtrip_ok(data), "pack/unpack round trip preserves a full match state")
	ok(SaveStore.write(slot, data), "write succeeds")
	var first := SaveStore.read(slot)
	ok(not first.is_empty() and var_to_bytes(first) == var_to_bytes(data), "read returns exactly what was written")
	# second write keeps the first as .bak
	var data2 := {"m": m.s, "ctx": {"mode": "quick", "n": 2}}
	ok(SaveStore.write(slot, data2), "second write succeeds")
	ok(FileAccess.file_exists(base + ".bak"), "previous good save kept as .bak")
	ok(not FileAccess.file_exists(base + ".tmp"), "no .tmp left after a clean write")
	# 1. truncated live file -> falls back to .bak
	var live := FileAccess.get_file_as_bytes(base)
	_raw(base, live.slice(0, live.size() / 2))
	var r1 := SaveStore.read(slot)
	ok(not r1.is_empty() and r1.ctx.get("n", 0) == 0, "truncated live save recovers from .bak")
	# 2. bit flip in the body
	var flipped := live.duplicate()
	flipped[flipped.size() / 2] = flipped[flipped.size() / 2] ^ 0x10
	ok(SaveStore.unpack(flipped).is_empty() or var_to_bytes(SaveStore.unpack(flipped)) == var_to_bytes(data2), "bit flip is rejected or harmless")
	# 3. interrupted write: valid newer .tmp, live file missing
	DirAccess.remove_absolute(base)
	_raw(base + ".tmp", live)
	var r3 := SaveStore.read(slot)
	ok(not r3.is_empty() and r3.ctx.get("n", 0) == 2, "valid leftover .tmp (killed before rename) is recovered")
	# 4. partial .tmp must never win over a good live file
	_raw(base, live)
	_raw(base + ".tmp", live.slice(0, 20))
	var r4 := SaveStore.read(slot)
	ok(not r4.is_empty() and r4.ctx.get("n", 0) == 2, "partial .tmp is ignored, live save wins")
	# 5. everything corrupt -> empty dictionary, no crash
	_raw(base, PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]))
	_raw(base + ".tmp", PackedByteArray())
	_raw(base + ".bak", PackedByteArray([0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff]))
	ok(SaveStore.read(slot).is_empty(), "all copies corrupt -> empty, not a crash")
	# 6. random garbage never crashes unpack
	var g := RandomNumberGenerator.new()
	g.seed = 11
	var survived := true
	for k in 200:
		var junk := PackedByteArray()
		for j in g.randi_range(0, 300):
			junk.append(g.randi() & 255)
		var d := SaveStore.unpack(junk)
		survived = survived and typeof(d) == TYPE_DICTIONARY
	ok(survived, "200 random byte blobs rejected without error")
	# 7. save from a newer build is refused, not misread
	var fut := {"magic": SaveStore.MAGIC, "version": SaveStore.VERSION + 1, "sha": "x", "len": 0, "body": PackedByteArray()}
	ok(SaveStore.unpack(var_to_bytes(fut)).is_empty(), "newer-version save refused")
	# 8. legacy v1 saves (engine hash checksum) still load
	var body := var_to_bytes(data)
	var v1 := {"magic": SaveStore.MAGIC, "version": 1, "crc": hash(body), "len": body.size(), "body": body}
	var r8 := SaveStore.unpack(var_to_bytes(v1))
	ok(not r8.is_empty(), "v1 save still readable")
	# 9. remove clears every copy
	SaveStore.remove(slot)
	ok(not FileAccess.file_exists(base) and not FileAccess.file_exists(base + ".tmp") and not FileAccess.file_exists(base + ".bak"), "remove deletes live, tmp and bak")
	# 10. checkpoint cost per delivery
	var t0 := Time.get_ticks_usec()
	for k in 20:
		SaveStore.write(slot, data)
	var per := (Time.get_ticks_usec() - t0) / 20.0 / 1000.0
	print("  checkpoint write: %.2f ms each (state %d bytes)" % [per, var_to_bytes(data).size()])
	ok(per < 40.0, "checkpoint write under 40 ms (%.1f)" % per)
	SaveStore.remove(slot)

func test_input_hardening() -> void:
	print("Input hardening")
	var m := SimLib.make_match(77, 0, 1, 1, 5, 0)
	var ev := m.play_ball(1, {"type": "good_length"})
	ok(ev.is_empty(), "play_ball before the toss is refused")
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	ok(m.play_ball(4, {"type": "good_length"}).is_empty(), "play_ball with no bowler selected is refused")
	m.set_bowler(AI.quick_bowler(m, RandomNumberGenerator.new()))
	m.set_field("banana")
	ok(Field.IDS.has(String(m.cur().field)), "unknown field preset ignored")
	var bc: int = m.s.ball_counter
	for bad_intent in [0, 5, 7, -1, 99]:
		ok(m.play_ball(bad_intent, {"type": "good_length"}).is_empty(), "intent %d refused" % bad_intent)
	ok(int(m.s.ball_counter) == bc, "refused calls consume no RNG state")
	var bc2: int = m.s.ball_counter
	ok(m.play_ball(2, {}).is_empty() and int(m.s.ball_counter) == bc2, "an empty delivery is refused (the engine does not repair illegal actions)")
	ok(m.play_ball(2, {"type": "banana"}).is_empty(), "a delivery outside the bowler's repertoire is refused")
	var legal_dv := {"type": "", "line": "stumps", "tactic": "none"}
	for d0 in m.deliveries(m.cur().bowler):
		if d0.ok:
			legal_dv["type"] = d0.type
			break
	var ev2 := m.play_ball(2, legal_dv)
	ok(not ev2.is_empty() and Pl.repertoire(m.bowler_p(ev2.bowler_i)).has(String(ev2.dtype)), "a legal delivery is bowled")
	var cur_b: int = m.cur().bowler
	ok(not m.set_bowler(cur_b), "re-selecting the bowler mid-over is refused (cannot reset the bouncer count)")
	var other: int = -1
	for b in m.available_bowlers():
		if b.ok and b.i != cur_b:
			other = b.i
			break
	ok(other >= 0 and not m.set_bowler(other), "changing bowler mid-over is refused")

## A player who picks 2 or 3 must see 2 or 3 as the single most likely scoring outcome (the "I pressed 3 and got 1" regression).
func test_intent_fidelity() -> void:
	for intent in [1, 2, 3]:
		var row: Dictionary = Resolver.BASE[intent]
		var key := str(intent)
		var mine: float = row[key]
		var best_other := 0.0
		for k in ["1", "2", "3"]:
			if k != key:
				best_other = maxf(best_other, row[k])
		ok(mine > best_other, "intent %d: its own run count is the most likely scoring result (%.2f vs %.2f)" % [intent, mine, best_other])
	for intent in Resolver.BASE:
		var tot := 0.0
		for k in Resolver.BASE[intent]:
			tot += Resolver.BASE[intent][k]
		ok(tot > 0.9 and tot < 1.1, "intent %d outcome weights are a sane relative distribution (%.3f; the sampler normalises)" % [intent, tot])

## Cosmetic rewards must be level-gated, ordered, and have a safe default; they never touch the engine.
func test_cosmetic_rewards() -> void:
	var trails: Array = Trails.LIST
	ok(trails.size() >= 4 and String(trails[0].id) == "gold" and int(trails[0].lv) == 1, "first trail is the free default")
	var prev := 0
	var ids := {}
	for t in trails:
		ok(int(t.lv) > prev or prev == 0, "trail %s unlocks at a later level than the one before" % t.id)
		prev = int(t.lv)
		ids[t.id] = true
	ok(ids.size() == trails.size(), "trail ids are unique")
	ok(Trails.color_for("legend", 1) == Trails.LIST[0].col, "a locked trail falls back to the free default")
	ok(Trails.color_for("nonsense", 99) == Trails.LIST[0].col, "an unknown trail id falls back to the free default")
	ok(Trails.color_for("ice", 2) == Trails.LIST[1].col, "an unlocked trail is honoured")
	ok(Trails.unlocked_between(1, 4).size() == 2, "levelling 1 to 4 unlocks exactly two trails")
	ok(Trails.unlocked_between(4, 4).is_empty(), "no level change unlocks nothing")

## XP is cosmetic, but it must not reward the shortest possible match: a T5 win pays well under half of a T20 win.
func test_xp_not_farmable() -> void:
	# Same performance scaled to the match length (a T5 side scores about a quarter of a T20 side's runs).
	var t20 := Progress.match_xp(true, 160, 6, 14, 6, 1, 20)
	var t10 := Progress.match_xp(true, 80, 3, 7, 3, 1, 10)
	var t5 := Progress.match_xp(true, 40, 1, 3, 1, 1, 5)
	ok(t5 < t10 and t10 < t20, "XP grows with match length (%d < %d < %d)" % [t5, t10, t20])
	# Per minute of play (T5 is about a quarter of a T20) the short game must not pay more.
	ok(t5 * 4 <= t20 * 1.3, "a T5 win does not out-earn a T20 win per unit of play time (%d x4 vs %d)" % [t5, t20])
	ok(Progress.match_xp(false, 0, 0, 0, 0, 0, 20) > 0, "even a heavy loss earns some XP")
	ok(Progress.match_xp(true, 500, 10, 40, 40, 3, 20) < 1000, "one match can never grant a huge XP jump")

## SIM OVER must stop at the end of the current over, never start the next one, and never pick a bowler/field for the player.
func test_sim_over() -> void:
	var overs_run := 0
	var violations := 0
	for k in 12:
		var user := k % 2
		var m := SimLib.make_match(9000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 2) % 8, 1, 20, user)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 3 == 0 else "bowl")
		var rng := RandomNumberGenerator.new()
		rng.seed = 700 + k
		var guard := 0
		while not m.is_over() and guard < 600:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.ai_prepare()
			var inn := m.cur()
			if m.s.user >= 0 and m.user_is_bowling() and inn.bowler < 0:
				ok(not SimOver.can_start(m), "SIM OVER cannot start before the player has chosen this over's bowler")
				m.set_bowler(AI.choose_bowler(m))
				m.set_field(AI.quick_field(m))
			if m.s.user < 0 or not SimOver.can_start(m):
				# AI v AI or nothing to do: play one ball the normal way
				var iv0 := AI.choose_intent(m)
				m.play_ball(iv0, AI.choose_delivery(m, false, true))
				continue
			if rng.randf() < 0.5:
				# play a manual ball instead so SIM OVER also starts mid-over
				m.step_user_bat(AI.quick_intent(m, rng)) if m.user_is_batting() else m.step_user_bowl(AI.quick_delivery(m, rng))
				continue
			var until := SimOver.target_over(m)
			var start_balls: int = inn.balls
			var stopped_by_wicket := false
			var inn_idx: int = m.s.cur
			while SimOver.decide(m, until) == "ball":
				if m.user_is_bowling() and m.cur().bowler < 0:
					violations += 1
					break
				var ev: Dictionary = m.step_user_bat(AI.quick_intent(m, rng)) if m.user_is_batting() else m.step_user_bowl(AI.quick_delivery(m, rng))
				if not ev.wicket.is_empty():
					stopped_by_wicket = true
					break
			overs_run += 1
			var after := m.cur()
			if m.s.cur == inn_idx and m.s.phase == "play" and not stopped_by_wicket:
				ok(after.balls / 6 <= until and after.balls <= until * 6, "SIM OVER never plays past the end of the over (balls %d, target over %d)" % [after.balls, until])
				if after.balls == until * 6 and m.user_is_bowling():
					ok(after.bowler < 0, "after SIM OVER the next over's bowler is still unchosen (no silent decision)")
			ok(after.balls - start_balls <= 6 or m.s.cur != inn_idx, "SIM OVER plays at most one over of legal balls")
	ok(overs_run > 20, "the SIM OVER test exercised many overs (%d)" % overs_run)
	ok(violations == 0, "SIM OVER never played a ball without a bowler in place")
	# a stale or illegal bowler pick is refused by the engine at commit time
	var m2 := SimLib.make_match(321, 0, 1, 1, 20, 0)
	m2.toss(true)
	if m2.s.phase == "toss":
		m2.elect("bowl")
	m2.ai_prepare()
	if m2.user_is_bowling():
		ok(not m2.set_bowler(99), "engine refuses an out-of-range bowler index")
		var first := AI.choose_bowler(m2)
		ok(m2.set_bowler(first), "engine accepts a legal bowler")

## The analysis tables must add up to the scorecard: it is derived from the same events, so any drift is a bug.
func test_analysis_consistency() -> void:
	for k in 6:
		var m := SimLib.make_match(4100 + k, k % 8, (k + 3) % 8, 1, [5, 10, 20][k % 3])
		SimLib.play_out(m, true)
		for inn in m.s.inn:
			if inn.synthetic or inn.log.is_empty():
				continue
			var rows := AnalysisView.phase_table(inn)
			var runs := 0
			var balls := 0
			var wk := 0
			for r in rows:
				runs += r.runs
				balls += r.balls
				wk += r.wkts
			ok(runs == int(inn.runs), "analysis runs by phase add up to the innings total (%d vs %d)" % [runs, inn.runs])
			ok(balls == int(inn.balls), "analysis legal balls add up to the innings balls (%d vs %d)" % [balls, inn.balls])
			ok(wk == int(inn.wkts), "analysis wickets by phase add up to wickets lost (%d vs %d)" % [wk, inn.wkts])
			var groups := CommentaryView.over_groups(inn)
			var gr := 0
			var gw := 0
			var gb := 0
			for g in groups:
				gr += g.runs
				gw += g.wkts
				gb += g.balls.size()
			ok(gr == int(inn.runs) and gw == int(inn.wkts) and gb == inn.log.size(), "commentary groups reconcile with the scorecard (runs %d/%d, wkts %d/%d, balls %d/%d)" % [gr, inn.runs, gw, inn.wkts, gb, inn.log.size()])
			var mix := AnalysisView.bowling_mix(inn)
			var mb := 0
			var mr := 0
			for d in mix:
				mb += mix[d].balls
			ok(mb == int(inn.balls), "bowling mix covers every legal ball (%d vs %d)" % [mb, inn.balls])
			var kinds := AnalysisView.wicket_kinds(inn)
			var kc := 0
			for q in kinds:
				kc += kinds[q]
			ok(kc == int(inn.wkts), "dismissal kinds add up to wickets lost (%d vs %d)" % [kc, inn.wkts])

## Design-system lint: UI chrome must take colours from Tok. Raw Color("...") literals are only allowed in illustration code
## (field, hero art, logo mark, coin, backdrops, splash screens) where the colours are part of a drawing, not of the interface.
func test_ui_token_lint() -> void:
	var art := ["field_view.gd", "modes_screen.gd", "menu_screen.gd", "fox_mark.gd", "backdrop.gd", "studio_splash.gd", "splash_screen.gd", "coin.gd", "tok.gd", "avatar.gd", "floodlit.gd", "floodlit_art.gd"]
	var bad: Array = []
	var stack := ["res://src/ui"]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".gd") or art.has(f):
				continue
			var txt := FileAccess.get_file_as_string(d + "/" + f)
			var n := 0
			for ln in txt.split("\n"):
				if ln.find("Color(\"") >= 0 and not ln.strip_edges().begins_with("#"):
					n += 1
			if n > 0:
				bad.append("%s (%d)" % [f, n])
		for sub in DirAccess.get_directories_at(d):
			stack.append(d + "/" + sub)
	ok(bad.is_empty(), "UI chrome uses tokens, no raw Color(\"..\") literals outside illustration files: %s" % str(bad))
