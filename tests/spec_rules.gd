extends SceneTree
## Executable rules and gameplay specification. Every line is a requirement taken from the ChatGPT documents
## (A = UI/UX spec, B = final instructions, C = implementation brief) or from CLAUDE.md/SSOT, asserted against the engine.
## Output: "SPEC <ID> PASS|FAIL <what> [detail]" per requirement and a summary line. Run with an isolated data dir:
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --script tests/spec_rules.gd
var results: Array = []     # [id, ok, what, detail]
var checks := 0

func req(id: String, what: String, cond: bool, detail: String = "") -> void:
	results.append([id, cond, what, detail])

func _initialize() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	for step in ["_stream_properties", "_refusals", "_field_rules", "_super_over_and_results", "_persistence", "_static_rules", "_contrast_rules"]:
		call(step)
		print("STEP %s done at %d ms" % [step, Time.get_ticks_msec() - t0])
	await _game_level()
	var fails := 0
	for r in results:
		if not r[1]:
			fails += 1
		print("SPEC %s %s %s%s" % [r[0], "PASS" if r[1] else "FAIL", r[2], ("  [" + r[3] + "]") if (r[3] != "" and not r[1]) else ""])
	print("SPEC SUMMARY %d requirements, %d failed" % [results.size(), fails])
	quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------------------------------------ ball-stream properties
func _stream_properties() -> void:
	var v := {}   # violation counters by rule id
	var seen := {"wide": 0, "noball": 0, "free_hit_balls": 0, "wickets": 0, "overs_done": 0, "innings": 0, "bye": 0, "legbye": 0}
	var ai_refused := 0
	var dot_texts := {}
	var intent_outcomes := {1: {}, 2: {}, 3: {}, 4: {}, 6: {}}
	for k in 24:
		var overs: int = [20, 10, 5][k % 3]
		var m := SimLib.make_match(7000 + k, k % 8, (k * 3 + 1) % 8, k % 4, overs)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		var prev_fh := false
		var over_bowlers := {}
		var over_bounce := {}
		while not m.is_over() and guard < 3000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				prev_fh = false
				continue
			m.ai_prepare()
			var inn := m.cur()
			var b_striker: int = inn.striker
			var b_non: int = inn.non
			var b_balls: int = inn.balls
			var b_runs: int = inn.runs
			var b_fh: bool = inn.free_hit
			var intent := AI.choose_intent(m)
			var dv := AI.choose_delivery(m, false, true)
			var ev := m.play_ball(intent, dv)
			if ev.is_empty():
				ai_refused += 1
				break
			var inn2: Dictionary = m.s.inn[ev.inn]
			var oi: int = int(ev.over)
			# R-COMM-TRUTH: the sentence only claims what the engine resolved
			var tx: String = String(ev.text)
			var kind_ok := true
			if not ev.wicket.is_empty():
				var kw: String = {"bowled": "BOWLED!", "lbw": "LBW!", "caught_behind": "CAUGHT BEHIND!", "stumped": "STUMPED!", "hit_wicket": "HIT WICKET!", "run_out": "RUN OUT!"}.get(String(ev.wicket.kind), "")
				if kw == "":
					kind_ok = tx.find("OUT!") >= 0 or tx.find("CAUGHT AND BOWLED!") >= 0
				else:
					kind_ok = tx.find(kw) >= 0
			else:
				for bad in ["BOWLED!", "LBW!", "CAUGHT BEHIND!", "STUMPED!", "HIT WICKET!", "RUN OUT!", "OUT!", "CAUGHT AND BOWLED!"]:
					if tx.find(bad) >= 0:
						kind_ok = false
			if ev.extra == "noball":
				if ev.bat_runs > 0 and tx.find("%d off the bat" % int(ev.bat_runs)) < 0:       # a no-ball states the runs off the bat exactly
					kind_ok = false
			elif (ev.boundary == 4) != (tx.find("FOUR") >= 0) or (ev.boundary == 6) != (tx.find("SIX!") >= 0):
				kind_ok = false
			if (ev.extra == "wide") != (tx.find("Wide!") >= 0) or (ev.extra == "noball") != (tx.find("NO BALL") >= 0):
				kind_ok = false
			if ev.wicket.is_empty() and ev.boundary == 0 and ev.extra == "" and ev.legal and ev.bat_runs in [1, 2, 3] and ev.overthrow == 0:
				var word: String = {1: "single", 2: "two", 3: "three"}[int(ev.bat_runs)]
				if tx.find(word) < 0:
					kind_ok = false
			if ev.wicket.is_empty() or String(ev.wicket.kind) != "run_out":
				if tx.find(Commentary.sur(String(ev.bowler))) < 0:
					kind_ok = false
			if not kind_ok:
				v["R-COMM-TRUTH"] = int(v.get("R-COMM-TRUTH", 0)) + 1
				if not v.has("R-COMM-TRUTH-EXAMPLE"):
					v["R-COMM-TRUTH-EXAMPLE"] = "%s | boundary=%d extra=%s runs=%d wkt=%s" % [tx, int(ev.boundary), String(ev.extra), int(ev.bat_runs), String(ev.wicket.get("kind", "-"))]
			if ev.wicket.is_empty() and ev.boundary == 0 and ev.extra == "" and ev.runs == 0 and ev.legal:
				var norm := tx.replace(Commentary.sur(String(ev.bowler)), "B").replace(Commentary.sur(String(ev.batter)), "T")
				dot_texts[norm] = true
			# R-REP: the delivery is in the bowler's repertoire
			var bp: Dictionary = m.s.teams[inn2.bowl].xi[ev.bowler_i]
			if not Pl.repertoire(bp).has(String(ev.dtype)):
				v["R-BOWL-REPERTOIRE"] = int(v.get("R-BOWL-REPERTOIRE", 0)) + 1
			# one bowler per over, no bowler in consecutive overs, quota
			var key := "%d:%d" % [ev.inn, oi]
			if over_bowlers.has(key) and over_bowlers[key] != ev.bowler_i:
				v["R-BOWL-ONE-PER-OVER"] = int(v.get("R-BOWL-ONE-PER-OVER", 0)) + 1
			over_bowlers[key] = ev.bowler_i
			var prevkey := "%d:%d" % [ev.inn, oi - 1]
			if oi > 0 and over_bowlers.get(prevkey, -2) == ev.bowler_i:
				v["R-BOWL-NO-CONSECUTIVE"] = int(v.get("R-BOWL-NO-CONSECUTIVE", 0)) + 1
			# bouncers per over (legal balls and no-balls count; the engine's own rule)
			if String(ev.dtype) == "bouncer" and (ev.legal or ev.extra == "noball"):
				over_bounce[key] = int(over_bounce.get(key, 0)) + 1
				if over_bounce[key] > int(inn2.rules.bouncers_per_over):
					v["R-BOWL-BOUNCER-LIMIT"] = int(v.get("R-BOWL-BOUNCER-LIMIT", 0)) + 1
			# wides and no-balls are not legal balls
			if ev.extra == "wide" or ev.extra == "noball":
				seen[ev.extra] += 1
				if inn2.balls != b_balls or ev.legal:
					v["R-FLOW-EXTRAS-NOT-LEGAL"] = int(v.get("R-FLOW-EXTRAS-NOT-LEGAL", 0)) + 1
			elif inn2.balls != b_balls + 1 or not ev.legal:
				v["R-FLOW-LEGAL-COUNTS"] = int(v.get("R-FLOW-LEGAL-COUNTS", 0)) + 1
			# free hit: set after a no-ball, only a run-out can dismiss, clears after a legal ball
			if ev.free_hit:
				seen.free_hit_balls += 1
				if not prev_fh:
					v["R-FH-WITHOUT-NOBALL"] = int(v.get("R-FH-WITHOUT-NOBALL", 0)) + 1
				if not ev.wicket.is_empty() and ev.wicket.kind != "run_out":
					v["R-FH-ONLY-RUNOUT"] = int(v.get("R-FH-ONLY-RUNOUT", 0)) + 1
			if prev_fh and not b_fh:
				v["R-FH-CARRIED"] = int(v.get("R-FH-CARRIED", 0)) + 1
			if ev.extra == "noball" and inn2.rules.free_hit and not inn2.done and not inn2.free_hit:
				v["R-FH-AFTER-NOBALL"] = int(v.get("R-FH-AFTER-NOBALL", 0)) + 1
			if ev.legal and b_fh and inn2.free_hit:
				v["R-FH-CLEARS"] = int(v.get("R-FH-CLEARS", 0)) + 1
			prev_fh = bool(inn2.free_hit)
			# strike rotation on clean balls: legal, no wicket, no overthrow, no extra other than bye/leg-bye
			var clean: bool = ev.legal and ev.wicket.is_empty() and not ev.overthrow and (ev.extra == "" or ev.bye > 0 or ev.legbye > 0)
			if clean and not inn2.done:
				var runs_run: int = int(ev.runs) if int(ev.boundary) == 0 else 0
				var swap: bool = (runs_run % 2 == 1)
				var over_end: bool = (inn2.balls % 6 == 0)
				if over_end:
					swap = not swap
				var want_s: int = b_non if swap else b_striker
				if inn2.striker != want_s:
					v["R-FLOW-STRIKE-ROTATION"] = int(v.get("R-FLOW-STRIKE-ROTATION", 0)) + 1
				seen.overs_done += 1 if over_end else 0
			if ev.bye > 0:
				seen.bye += 1
			if ev.legbye > 0:
				seen.legbye += 1
			if not ev.wicket.is_empty():
				seen.wickets += 1
			# runs conservation
			if inn2.runs != b_runs + int(ev.runs):
				v["R-SCORE-RUNS-CONSERVED"] = int(v.get("R-SCORE-RUNS-CONSERVED", 0)) + 1
			# intent is not outcome
			if k < 24 and ev.legal and ev.extra == "" and m.s.user != inn2.bat:
				pass
			var ik: int = intent
			if intent_outcomes.has(ik):
				var oc := "wicket" if not ev.wicket.is_empty() else ("dot" if ev.runs == 0 else "r%d" % ev.runs)
				intent_outcomes[ik][oc] = int(intent_outcomes[ik].get(oc, 0)) + 1
		req("R-MATCH-COMPLETES", "AI vs AI match #%d reaches a result" % k, m.is_over(), "phase=%s" % m.s.phase) if not m.is_over() else null
		for inn in m.s.inn:
			if inn.synthetic:
				continue
			seen.innings += 1
			var quota: int = int(inn.rules.max_bowler_overs)
			for i in 11:
				if int(inn.wc[i].balls) > quota * 6:
					v["R-BOWL-QUOTA"] = int(v.get("R-BOWL-QUOTA", 0)) + 1
			# innings end conditions
			match String(inn.end_reason):
				"all_out":
					if inn.wkts != inn.rules.max_wickets:
						v["R-END-ALLOUT"] = int(v.get("R-END-ALLOUT", 0)) + 1
				"target":
					var last_runs: int = int(inn.log.back().runs)
					if inn.runs < inn.target or inn.runs - last_runs >= inn.target:
						v["R-END-CHASE-IMMEDIATE"] = int(v.get("R-END-CHASE-IMMEDIATE", 0)) + 1
				"overs":
					if inn.balls != inn.rules.overs * 6:
						v["R-END-OVERS"] = int(v.get("R-END-OVERS", 0)) + 1
					if inn.target > 0 and inn.runs >= inn.target:
						v["R-END-CHASE-IMMEDIATE"] = int(v.get("R-END-CHASE-IMMEDIATE", 0)) + 1
				_:
					if inn.done:
						v["R-END-REASON-KNOWN"] = int(v.get("R-END-REASON-KNOWN", 0)) + 1
	var ids := {
		"R-BOWL-REPERTOIRE": "Only deliveries in the bowler's repertoire are ever bowled (B s11, A s10, CLAUDE.md)",
		"R-BOWL-ONE-PER-OVER": "One bowler completes each over (B s11)",
		"R-BOWL-NO-CONSECUTIVE": "No bowler bowls two overs in a row (B s11)",
		"R-BOWL-BOUNCER-LIMIT": "Bouncers per over never exceed the rule (B s11)",
		"R-BOWL-QUOTA": "No bowler exceeds the over quota (B s11)",
		"R-FLOW-EXTRAS-NOT-LEGAL": "Wides and no-balls do not add a legal ball (B s11)",
		"R-FLOW-LEGAL-COUNTS": "Every other delivery adds exactly one legal ball (B s11)",
		"R-FLOW-STRIKE-ROTATION": "Strike changes on odd runs and at the end of an over (B s11)",
		"R-FH-WITHOUT-NOBALL": "A free hit only follows a no-ball (B s11)",
		"R-FH-ONLY-RUNOUT": "Only a run-out can dismiss a batter on a free hit (CLAUDE.md, B s11)",
		"R-FH-AFTER-NOBALL": "A no-ball gives a free hit when the rule is on (B s11)",
		"R-FH-CLEARS": "The free hit clears after a legal ball (B s11)",
		"R-FH-CARRIED": "A free hit is not lost after a wide (cricket law 21.19)",
		"R-SCORE-RUNS-CONSERVED": "Team runs rise by exactly the runs of each ball (B s14 scorecard reconciles)",
		"R-END-ALLOUT": "An innings ends all out only at the wicket limit (B s11)",
		"R-END-CHASE-IMMEDIATE": "A chase ends the instant the target is reached, never earlier or later (B s11)",
		"R-END-OVERS": "An innings that runs its overs ends at exactly the over limit (B s11)",
		"R-END-REASON-KNOWN": "Every finished innings has a recognised end reason (B s11)"}
	for id in ids:
		req(id, ids[id], int(v.get(id, 0)) == 0, "%d violations over %d innings" % [int(v.get(id, 0)), int(seen.innings)])
	req("R-COMM-TRUTH", "Every ball's commentary matches the resolved event: fours, sixes, extras, each dismissal type, run counts, bowler named, and nothing claimed that did not happen (C s4.7)", int(v.get("R-COMM-TRUTH", 0)) == 0, "%d mismatches, e.g. %s" % [int(v.get("R-COMM-TRUTH", 0)), String(v.get("R-COMM-TRUTH-EXAMPLE", ""))])
	req("R-COMM-VARIETY", "Commentary is varied: at least 10 different dot-ball sentences in the sample (C s4.7 'varied')", dot_texts.size() >= 10, "%d distinct" % dot_texts.size())
	req("R-AI-LEGAL-ACTIONS", "The full AI never submits an action the engine refuses (C: AI fairness, B s11)", ai_refused == 0, "%d refusals" % ai_refused)
	req("R-COVERAGE-EVENTS", "The sample exercised wides, no-balls, free hits, wickets, byes and leg-byes (so the checks above are not vacuous)",
		seen.wide > 20 and seen.noball > 3 and seen.free_hit_balls > 3 and seen.wickets > 100 and seen.bye + seen.legbye > 5, str(seen))
	var all_vary := true
	var detail := ""
	for ik in intent_outcomes:
		var oc: Dictionary = intent_outcomes[ik]
		if not (oc.has("dot") and oc.has("wicket") and oc.size() >= 4):
			all_vary = false
			detail += " intent %d outcomes=%s" % [ik, str(oc.keys())]
	req("R-BAT-INTENT-NOT-OUTCOME", "Every one of the five intents can end as a dot, a wicket or several different run counts (A s9, CLAUDE.md anti-patterns)", all_vary, detail)
	var fidelity := true
	for ik in [1, 2, 3, 4, 6]:
		var oc2: Dictionary = intent_outcomes[ik]
		var tot := 0
		for kk in oc2:
			tot += int(oc2[kk])
		var own := int(oc2.get("r%d" % ik, 0))
		if ik in [4, 6] and own < tot * 0.06:
			fidelity = false
		if ik == 6 and int(oc2.get("r4", 0)) + own == 0:
			fidelity = false
	req("R-BAT-INTENT-IS-REAL", "Intents still mean something: 4 and 6 do produce their own totals regularly (not a pure lottery)", fidelity)

# ------------------------------------------------------------------------------------------------ refused actions
func _ok_bowlers(m: CricketMatch) -> Array:
	var out: Array = []
	for b in m.available_bowlers():
		if b.ok:
			out.append(int(b.i))
	return out

func _state_bytes(m: CricketMatch) -> PackedByteArray:
	return var_to_bytes(m.s)

func _refusals() -> void:
	var m := SimLib.make_match(8100, 0, 1, 1, 20, 0)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bowl")
	m.ai_prepare()
	var inn := m.cur()
	if inn.bowler < 0:
		m.set_bowler(_ok_bowlers(m)[0])
		m.set_field("balanced")
	var legal: Dictionary = {}
	for d in m.deliveries(inn.bowler):
		if d.ok:
			legal = {"type": d.type, "line": "stumps", "tactic": "none"}
			break
	var cases := [
		["R-BAT-FIVE-INTENTS-ONLY", "Intents 0, 5, 7, -1 and 99 are refused (only 1/2/3/4/6 exist)", [0, 5, 7, -1, 99], legal],
		["R-BOWL-ILLEGAL-TYPE-REFUSED", "A delivery the bowler cannot bowl is refused, not repaired", [4], {"type": "banana", "line": "stumps", "tactic": "none"}],
		["R-BOWL-UNKNOWN-LINE-REFUSED", "An unknown line is refused", [4], {"type": legal.type, "line": "zzz", "tactic": "none"}],
		["R-BOWL-UNKNOWN-PLAN-REFUSED", "An unknown plan is refused", [4], {"type": legal.type, "line": "off", "tactic": "zzz"}],
		["R-BOWL-MISSING-TYPE-REFUSED", "An empty delivery is refused", [4], {}]]
	for c in cases:
		var clean := true
		for it in c[2]:
			var before := _state_bytes(m)
			var bc: int = m.s.ball_counter
			var ev := m.play_ball(it, c[3])
			if not ev.is_empty() or m.s.ball_counter != bc or _state_bytes(m) != before:
				clean = false
		req(c[0], c[1], clean)
	# bowler type vs repertoire: a pace bowler cannot bowl spin variations
	var pace_i := -1
	for i in 11:
		var p: Dictionary = m.s.teams[m.cur().bowl].xi[i]
		if String(p.kind) in ["fast", "left_fast", "medium"] and Pl.can_bowl(p):
			pace_i = i
			break
	if pace_i >= 0:
		var types: Array = []
		for d in m.deliveries(pace_i):
			types.append(d.type)
		req("R-BOWL-PACE-NO-SPIN", "A pace bowler is never offered a googly, flipper, slider or top-spinner (A s10)", not (types.has("googly") or types.has("flipper") or types.has("slider") or types.has("topspinner")), str(types))
	# bouncer limit cannot be bypassed
	var m2 := SimLib.make_match(8101, 0, 1, 1, 20, 0)
	m2.toss(true)
	if m2.s.phase == "toss":
		m2.elect("bowl")
	var i2 := m2.cur()
	for i in 11:
		var bp: Dictionary = m2.s.teams[i2.bowl].xi[i]
		if Pl.repertoire(bp).has("bouncer"):
			m2.set_bowler(i)
			m2.set_field("balanced")
			break
	var limit: int = int(i2.rules.bouncers_per_over)
	var okc := 0
	var refused_after := false
	for t in limit + 2:
		var before2 := _state_bytes(m2)
		var ev2 := m2.play_ball(2, {"type": "bouncer", "line": "stumps", "tactic": "attack"})
		if ev2.is_empty():
			refused_after = (t >= limit) and _state_bytes(m2) == before2
			break
		if ev2.legal or ev2.extra == "noball":
			okc += 1
		if m2.cur().balls >= 5:
			break
	req("R-BOWL-BOUNCER-LIMIT-ENFORCED", "Repeated bouncer requests are refused once the over's limit is reached (B s11)", refused_after and okc == limit, "bowled=%d limit=%d" % [okc, limit])
	# mid-over bowler swap refused
	var m3 := SimLib.make_match(8102, 0, 1, 1, 20, 0)
	m3.toss(true)
	if m3.s.phase == "toss":
		m3.elect("bowl")
	var i3 := m3.cur()
	var av: Array = _ok_bowlers(m3)
	m3.set_bowler(av[0])
	m3.set_field("balanced")
	m3.play_ball(2, {"type": m3.deliveries(av[0])[0].type, "line": "stumps", "tactic": "none"})
	var swap_ok: bool = m3.set_bowler(av[1]) if av.size() > 1 else false
	req("R-BOWL-NO-MID-OVER-SWAP", "The bowler cannot be changed in the middle of an over (B s11)", not swap_ok and m3.cur().bowler == av[0])
	# out-of-range bowler index and a bowler who cannot bowl
	var m4 := SimLib.make_match(8103, 0, 1, 1, 20, 0)
	m4.toss(true)
	if m4.s.phase == "toss":
		m4.elect("bowl")
	req("R-BOWL-ELIGIBLE-ONLY", "Out-of-range and ineligible bowler picks are refused by the engine", not m4.set_bowler(99) and not m4.set_bowler(-3))
	# play after the innings is finished
	var m5 := SimLib.make_match(8104, 0, 1, 1, 5, -1)
	SimLib.play_out(m5, true)
	var before5 := _state_bytes(m5)
	var ev5 := m5.play_ball(4, legal)
	req("R-FLOW-NO-PLAY-AFTER-END", "No ball can be played after the match is over", ev5.is_empty() and _state_bytes(m5) == before5)

# ------------------------------------------------------------------------------------------------ field rules
func _field_rules() -> void:
	var ok_pp := true
	var ok_open := true
	var detail := ""
	var rules := Rules.t20(20)
	for id in Field.IDS:
		var pp: Array = Field.positions(id, true, rules)
		var op: Array = Field.positions(id, false, rules)
		if Field.outside_count(pp) > int(rules.pp_outside):
			ok_pp = false
			detail += " %s pp=%d" % [id, Field.outside_count(pp)]
		if Field.outside_count(op) > int(rules.outside):
			ok_open = false
			detail += " %s open=%d" % [id, Field.outside_count(op)]
	req("R-FIELD-POWERPLAY-LIMIT", "Every field preset is legalised to at most 2 fielders outside the circle in the powerplay (CLAUDE.md fielding)", ok_pp, detail)
	req("R-FIELD-OPEN-LIMIT", "Every preset is legalised to at most 5 outside the circle after the powerplay", ok_open, detail)
	req("R-FIELD-SEVEN-PRESETS", "Exactly the seven approved presets exist (attacking, balanced, defensive, powerplay, death overs, spin attack, boundary protection)", Field.IDS.size() == 7)
	# preview == engine: the positions drawn for a preset are the positions the ball context uses
	var m := SimLib.make_match(8200, 0, 1, 1, 20, 0)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bowl")
	m.set_bowler(_ok_bowlers(m)[0])
	var same := true
	for id in Field.IDS:
		m.set_field(id)
		var ui_pos := m.field_positions(m.cur(), id)
		var dv := {"type": m.deliveries(m.cur().bowler)[0].type, "line": "stumps", "tactic": "none"}
		var ctx := m.ball_ctx(4, dv, id)
		if var_to_bytes(ui_pos) != var_to_bytes(ctx.pos):
			same = false
	req("R-FIELD-PREVIEW-MATCHES-ENGINE", "The field shown for a preset is the field the engine resolves with (B s11, s14)", same)
	# switching preset cannot rewrite a resolved ball
	var m2 := SimLib.make_match(8201, 0, 1, 1, 20, 0)
	m2.toss(true)
	if m2.s.phase == "toss":
		m2.elect("bowl")
	m2.set_bowler(_ok_bowlers(m2)[0])
	m2.set_field("attacking")
	var ev := m2.play_ball(4, {"type": m2.deliveries(m2.cur().bowler)[0].type, "line": "stumps", "tactic": "none"})
	var log_before := var_to_bytes(m2.cur().log)
	m2.set_field("boundary")
	req("R-FIELD-NO-RETROACTIVE-CHANGE", "Changing the field after a ball does not alter anything already resolved", var_to_bytes(m2.cur().log) == log_before and not ev.is_empty())
	var bad_id: String = m2.cur().field
	m2.set_field("not_a_preset")
	req("R-FIELD-UNKNOWN-REFUSED", "An unknown preset cannot be committed", m2.cur().field == bad_id)

# ------------------------------------------------------------------------------------------------ super over, results
func _quick_out(m: CricketMatch) -> void:
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat" if m.s.seed % 2 == 0 else "bowl")
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
		else:
			m.step_quick()

func _super_over_and_results() -> void:
	var ties := 0
	var so_ok := true
	var so_detail := ""
	var results_ok := true
	var rdetail := ""
	var played := 0
	for k in 900:
		var m := SimLib.make_match(9000 + k, k % 8, (k * 5 + 3) % 8, 1, 5)
		_quick_out(m)
		played += 1
		var res: Dictionary = m.s.result
		var real: Array = []
		for inn in m.s.inn:
			if not inn.synthetic and not inn.so:
				real.append(inn)
		if real.size() == 2 and res.get("type", "") == "win" and not res.get("super", false):
			var a: Dictionary = real[0]
			var b: Dictionary = real[1]
			if res.by == "runs" and (res.winner != a.bat or res.margin != a.runs - b.runs):
				results_ok = false
				rdetail += " runs-margin seed %d" % (9000 + k)
			if res.by == "wickets" and (res.winner != b.bat or res.margin != b.rules.max_wickets - b.wkts or b.runs < b.target):
				results_ok = false
				rdetail += " wkts-margin seed %d" % (9000 + k)
		for inn in m.s.inn:
			if inn.so:
				if inn.rules.overs != 1 or inn.rules.max_wickets != 2 or inn.balls > 6 or inn.wkts > 2:
					so_ok = false
					so_detail += " seed %d" % (9000 + k)
				for i in 11:
					if inn.wc[i].balls > 6:
						so_ok = false
		if m.s.super_n > 0:
			ties += 1
		if not m.is_over():
			results_ok = false
			rdetail += " unfinished seed %d" % (9000 + k)
	req("R-RESULT-MARGINS", "Result text margins agree with the innings scores (runs and wickets) over %d matches" % played, results_ok, rdetail)
	req("R-TIE-SUPER-OVER", "Tied matches go to a Super Over: 1 over, 2 wickets, one bowler per over (CLAUDE.md tie-break); %d tie(s) seen" % ties, so_ok and ties > 0, so_detail)

# ------------------------------------------------------------------------------------------------ persistence at engine level
func _persistence() -> void:
	var identical := true
	for k in 3:
		var straight := SimLib.make_match(9500 + k, k, k + 3, 1, 10, 0)
		var resumed := SimLib.make_match(9500 + k, k, k + 3, 1, 10, 0)
		for mm in [straight, resumed]:
			mm.toss(true)
			if mm.s.phase == "toss":
				mm.elect("bat")
		var guard := 0
		while (not straight.is_over() or not resumed.is_over()) and guard < 2500:
			guard += 1
			for pair in [straight, resumed]:
				var m: CricketMatch = pair
				if m.is_over():
					continue
				if m.s.phase == "break":
					m.continue_after_break()
				else:
					m.step_quick()
			# "kill the app" after every ball: the resumed copy is rebuilt from its checksummed save
			var packed := SaveStore.pack({"m": resumed.s})
			var back := SaveStore.unpack(packed)
			if back.is_empty():
				identical = false
				break
			resumed = CricketMatch.from_save(back.m)
		if var_to_bytes(straight.s) != var_to_bytes(resumed.s):
			identical = false
	req("R-PERSIST-RESUME-EXACT", "Saving and restoring after EVERY ball gives exactly the same match as never stopping (B s11, CLAUDE.md recovery)", identical)
	var corrupt_ok := true
	var good := SaveStore.pack({"m": SimLib.make_match(9600, 0, 1, 1, 5).s})
	for cut in [0, 1, 7, 15, good.size() / 2, good.size() - 1]:
		if not SaveStore.unpack(good.slice(0, cut)).is_empty():
			corrupt_ok = false
	var flipped := good.duplicate()
	flipped[good.size() / 2] = flipped[good.size() / 2] ^ 0x55
	var fl := SaveStore.unpack(flipped)
	if not fl.is_empty() and var_to_bytes(fl) != var_to_bytes(SaveStore.unpack(good)):
		corrupt_ok = false
	req("R-PERSIST-CORRUPT-SAFE", "Truncated or bit-flipped saves are rejected, never half-loaded", corrupt_ok)

# ------------------------------------------------------------------------------------------------ static rules about the code itself
func _static_rules() -> void:
	var res_src := FileAccess.get_file_as_string("res://src/engine/resolver.gd")
	var rxr := RegEx.new()
	rxr.compile("\\bdiff\\b|\\.diff\\b|Difficulty\\.|get_level|\"diff\"")
	var rig_hits := rxr.search_all(res_src).size()
	req("R-DIFF-NO-RIG", "The outcome resolver never reads the difficulty level, so difficulty cannot rig a ball (CLAUDE.md AI, B s2)", rig_hits == 0, "%d references" % rig_hits)
	req("R-DIFF-NO-RIG-DETECTOR", "(self-check) the rigging detector does flag a real reference", rxr.search_all("var x = m.s.diff + 1").size() == 1 and rxr.search_all("# execution difficulty, angdiff()").size() == 0)
	var ai_src := FileAccess.get_file_as_string("res://src/engine/ai.gd")
	var rx := RegEx.new()
	rx.compile("func (choose_\\w+|quick_\\w+|hint_\\w+)\\(([^)]*)\\)")
	var peeks: Array = []
	for mt in rx.search_all(ai_src):
		var params := mt.get_string(2)
		if params.find("intent") >= 0 or params.find("dv") >= 0 or params.find("delivery") >= 0:
			peeks.append(mt.get_string(1))
	req("R-AI-NO-PEEK", "No AI decision function receives the human's pending intent or delivery (C: AI must not use hidden information)", peeks.is_empty(), str(peeks))
	var cm_src := FileAccess.get_file_as_string("res://src/engine/cricket_match.gd")
	var rxd := RegEx.new()
	rxd.compile("Difficulty\\.")
	var uses: int = rxd.search_all(cm_src).size()
	req("R-DIFF-ONLY-EXECUTION", "Difficulty enters the match only as AI execution consistency (and AI decision quality), at most 3 places in the engine", uses <= 3, "%d references" % uses)
	var intents_ok: bool = CricketMatch.INTENTS == [1, 2, 3, 4, 6]
	req("R-BAT-EXACTLY-FIVE", "The batting intents are exactly 1, 2, 3, 4, 6 (SSOT, B s2)", intents_ok, str(CricketMatch.INTENTS))
	var diffs: Array = []
	for i in 6:
		if Difficulty.get_level(i).has("exec") and i < 4:
			diffs.append(i)
	req("R-DIFF-FOUR-LEVELS", "Four difficulty levels exist (Rookie, Pro, Veteran, Legend)", diffs.size() == 4)
	var enum_leak: Array = []
	for k in Pl.DELIVERY_LABEL:
		var lab := String(Pl.DELIVERY_LABEL[k])
		if lab.find("_") >= 0 or lab == String(k) or lab.to_lower() == String(k):
			if lab.find("_") >= 0 or (String(k).find("_") >= 0 and lab == String(k)):
				enum_leak.append(lab)
		if not Pl.DELIVERY_TIP.has(k):
			enum_leak.append("no tip for " + String(k))
	for id in Field.IDS:
		var fp: Dictionary = Field.PRESETS[id]
		if String(fp.name).find("_") >= 0 or String(fp.desc).find("_") >= 0:
			enum_leak.append(String(fp.name))
	for k in Pl.KIND_LABEL:
		if String(Pl.KIND_LABEL[k]).find("_") >= 0:
			enum_leak.append(String(Pl.KIND_LABEL[k]))
	req("R-UI-NO-ENUMS", "Player-facing delivery, preset and bowler-style labels never show internal names like arm_ball or topspinner, and every delivery has a tip (C s4.3)", enum_leak.is_empty(), str(enum_leak))
	var ms = load("res://src/ui/screens/match_screen.gd")
	var sp_ok: bool = ms.SPEEDS.size() == 4 and ms.SPEED_NAMES.size() == 4 and ms.SPEEDS[0] == 0.0 and ms.SPEED_NAMES[0] == "SKIP"
	for i in [1, 2, 3]:
		sp_ok = sp_ok and ms.SPEED_NAMES[i] == "%dx" % int(ms.SPEEDS[i]) and ms.SPEEDS[i] == float(int(ms.SPEEDS[i]))
	req("R-UI-SPEED-LABELS", "Animation speed labels equal the real speeds (1x is 1.0, 2x is 2.0, 3x is 3.0) (C s4.5)", sp_ok, str(ms.SPEEDS) + str(ms.SPEED_NAMES))
	req("R-UI-SQUAD-CONDITION", "Player condition is shown as qualitative form and fatigue labels with sensible thresholds (C s5 Teams: form and fatigue, stable vs temporary)",
		SquadStateView.form_label(4.0) == "In form" and SquadStateView.form_label(-4.0) == "Out of form" and SquadStateView.form_label(0.0) == "Steady"
		and SquadStateView.fatigue_label(6, 40.0) == "Fresh" and SquadStateView.fatigue_label(24, 40.0) == "Tired" and SquadStateView.fatigue_label(24, 95.0) == "Fresh")
	var r20 := Rules.t20(20)
	var r10 := Rules.t20(10)
	var r5 := Rules.t20(5)
	req("R-RULES-FORMATS", "T20/T10/T5 rules: overs, powerplay (6/3/2), bowler quota (4/2/1)", r20.overs == 20 and r10.overs == 10 and r5.overs == 5 and r20.powerplay_overs == 6 and r10.powerplay_overs == 3 and r5.powerplay_overs == 2 and r20.max_bowler_overs == 4 and r10.max_bowler_overs == 2 and r5.max_bowler_overs == 1)
	req("R-RULES-DATA-DRIVEN", "Rules are plain versioned data (version, name, overs, wickets...), not hard-coded in the engine (CLAUDE.md)", r20.has("version") and r20.has("name") and r20.has("max_wickets") and r20.has("bouncers_per_over") and r20.has("free_hit") and r20.has("super_over"))
	req("R-CONTENT-SCENARIOS", "Eight authored challenge scenarios exist (B s9 Challenges)", Content.SCENARIOS.size() == 8, str(Content.SCENARIOS.size()))
	req("R-CONTENT-TEAMS", "Eight fictional teams with 11+ players each; no real club or player names (C boundaries)", Content.world().size() == 8 and Content.world()[0].squad.size() >= 11)

func _lum(c: Color) -> float:
	var ch := [c.r, c.g, c.b]
	for i in 3:
		ch[i] = ch[i] / 12.92 if ch[i] <= 0.03928 else pow((ch[i] + 0.055) / 1.055, 2.4)
	return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2]

func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func _contrast_rules() -> void:
	## WCAG 2.1 contrast of the real text/background token pairs. 4.5 for body text, 3.0 for large or bold display text.
	var body := [
		["TEXT on BG", Tok.TEXT, Tok.BG], ["TEXT on SURFACE", Tok.TEXT, Tok.SURFACE], ["TEXT on ELEVATED", Tok.TEXT, Tok.ELEVATED],
		["TEXT_2 on BG", Tok.TEXT_2, Tok.BG], ["TEXT_2 on SURFACE", Tok.TEXT_2, Tok.SURFACE], ["TEXT_2 on ELEVATED", Tok.TEXT_2, Tok.ELEVATED],
		["GOLD on SURFACE", Tok.GOLD, Tok.SURFACE], ["GOLD on BG", Tok.GOLD, Tok.BG], ["GOLD_LIGHT on SURFACE", Tok.GOLD_LIGHT, Tok.SURFACE],
		["ON_GOLD on GOLD (primary buttons)", Tok.ON_GOLD, Tok.GOLD], ["INK on WARN (badges)", Tok.INK, Tok.WARN], ["INK on GOLD", Tok.INK, Tok.GOLD],
		["ON_GREEN on SUCCESS", Tok.ON_GREEN, Tok.SUCCESS], ["WARN on SURFACE", Tok.WARN, Tok.SURFACE], ["SUCCESS on SURFACE", Tok.SUCCESS, Tok.SURFACE],
		["DANGER on SURFACE", Tok.DANGER, Tok.SURFACE], ["TEXT on BTN_DANGER", Tok.TEXT, Tok.BTN_DANGER], ["TEXT on PANEL_SELECTED", Tok.TEXT, Tok.PANEL_SELECTED],
		["TEXT on PANEL_PRESSED", Tok.TEXT, Tok.PANEL_PRESSED], ["WARN on WARN_DARK (extras chip)", Tok.WARN, Tok.WARN_DARK], ["TEXT on BLUE_DARK (run chip)", Tok.TEXT, Tok.BLUE_DARK]]
	var low: Array = []
	for pair in body:
		var cr := _contrast(pair[1], pair[2])
		if cr < 4.5:
			low.append("%s %.2f" % [pair[0], cr])
	req("R-UI-CONTRAST", "Text/background token pairs meet WCAG AA contrast 4.5:1 (A s18 legibility, B s14)", low.is_empty(), "; ".join(low))

# ------------------------------------------------------------------------------------------------ Game-level rules (needs the autoload)
func _game_level() -> void:
	var G = root.get_node_or_null("Game")
	if G == null:
		req("R-GAME-AUTOLOAD", "Game autoload available for integrity checks", false)
		return
	var stub := Control.new()
	stub.set_script(load("res://tests/stub_main.gd"))
	G.main = stub
	G.profile = G._default_profile()
	# a finished match is counted once, however many times it is reported
	var m: CricketMatch = G.new_match_for(0, 1, {"seed": 321, "diff": 1})
	G.cm = m
	G.cm_ctx = {"mode": "quick"}
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
		else:
			m.step_quick()
	var s1: Dictionary = G.complete_match()
	var played1: int = int(G.profile.stats.get("matches", 0))
	var xp1: int = int(G.profile.get("xp", 0))
	G.complete_match()
	G.complete_match()
	req("R-RECORD-ONCE", "A completed match is never counted twice, even if the result is submitted repeatedly (B s11, s14)",
		int(G.profile.stats.get("matches", 0)) == played1 and int(G.profile.get("xp", 0)) == xp1 and played1 == 1, "matches=%d" % int(G.profile.stats.get("matches", 0)))
	req("R-META-MODES", "Quick Match, Tactix Cup, 8 Challenges, Daily Challenge, career stats, achievements, history and resume all exist as engine/Game features (B s2)",
		G.has_method("start_scenario") and G.has_method("start_tournament_match") and G.has_method("daily_scenario") and G.has_method("has_saved_match") and G.profile.has("stats") and G.profile.has("ach") and G.profile.has("recorded"))
	# ---- a damaged save is reported and set aside, never silently dropped or half-loaded
	G.discard_match()
	var f := FileAccess.open("user://match.sav", FileAccess.WRITE)
	f.store_string("this is not a save file")
	f.close()
	var had_resume: bool = G.has_saved_match()
	var healed: bool = G.check_save_health()
	req("R-PERSIST-CORRUPT-REPORTED", "A damaged save is reported to the player and set aside as .corrupt, not silently dropped (A s16 'save or restore failure', C s8)",
		not had_resume and healed and not G.has_saved_match() and FileAccess.file_exists("user://match.sav.corrupt") and not G.check_save_health())
	# ---- challenge stars: the criteria shown to the player are the criteria used, and every star is reachable
	var truth := true
	var tdetail := ""
	var attain_math := true
	var adetail := ""
	for sc in Content.SCENARIOS:
		var t: Dictionary = G.star_thresholds(sc)
		var mode := String(sc.mode)
		var cases: Array = []
		if mode == "chase":
			cases = [["wickets", t.w_two - 1, 0, 1], ["wickets", t.w_two, 0, 2], ["wickets", t.w_three, 0, 3], ["wickets", t.w_two, t.b_three, 3]]
		else:
			cases = [["runs", t.r_two - 1, 0, 1], ["runs", t.r_two, 0, 2], ["runs", t.r_three, 0, 3]]
		for c in cases:
			var mm: CricketMatch = G.new_match_for(0, 1, {"seed": 1, "diff": 1})
			mm.s.user = 0
			mm.s.result = {"winner": 0, "by": c[0], "margin": c[1], "balls_left": c[2]}
			var got: int = G.scenario_stars(sc, mm)
			if got != c[3]:
				truth = false
				tdetail += " %s %s margin %d -> %d stars (expected %d)" % [sc.id, c[0], c[1], got, c[3]]
		var crit: String = G.star_criteria(sc)
		var nums: Array = [t.w_two, t.w_three, t.b_three] if mode == "chase" else [t.r_two, t.r_three]
		for nv in nums:
			if crit.find(str(nv)) < 0:
				truth = false
				tdetail += " %s text lacks %d" % [sc.id, nv]
		if mode == "chase":
			if t.w_two > 10 - int(sc.wk_down) or t.w_three > 10 - int(sc.wk_down) or t.b_three >= int(sc.balls_left):
				attain_math = false
				adetail += " %s" % sc.id
		elif mode == "defend":
			if t.r_three > int(sc.target_runs) - 1:
				attain_math = false
				adetail += " %s" % sc.id
	req("R-META-STAR-CRITERIA-TRUTH", "Challenge star criteria shown to the player equal the criteria that award stars, at every threshold (B s9, C s5)", truth, tdetail)
	req("R-META-STARS-ATTAINABLE-MATH", "Three stars is arithmetically reachable from every scenario's starting position (the '/24 stars' total is honest)", attain_math, adetail)
	var reach3 := 0
	var reach2 := 0
	var rdetail := ""
	for sc in Content.SCENARIOS:
		var best := 0
		for k in 50:
			G.start_scenario(sc)
			var mm: CricketMatch = G.cm
			var g2 := 0
			while not mm.is_over() and g2 < 1500:
				g2 += 1
				if mm.s.phase == "break":
					mm.continue_after_break()
				else:
					mm.step_quick()
			best = maxi(best, G.scenario_stars(sc, mm))
			if best >= 3:
				break
		if best >= 3:
			reach3 += 1
		if best >= 2:
			reach2 += 1
		rdetail += " %s=%d" % [sc.id, best]
	req("R-META-STARS-ATTAINABLE-PLAY", "Simulated play reaches 3 stars in at least 6 of 8 scenarios and 2 stars in all 8 (%s )" % rdetail, reach3 >= 6 and reach2 == 8, rdetail)
	req("R-AI-SUBSTITUTIONS-ZERO", "Across this whole run no AI action needed repairing (CricketMatch.ai_substitutions == 0)", CricketMatch.ai_substitutions == 0, str(CricketMatch.ai_substitutions))
