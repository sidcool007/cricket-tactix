extends RefCounted
## Captain AI: legality, determinism, fairness (public information only), situational
## judgement, difficulty ladder, strength over random play, and Stance-mode interrupts.
## AI matches are slow (about 1-2 s), so counts are small; seeds are fixed (no flakiness).

const Data = preload("res://engine/core/data.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")
const CaptainAI = preload("res://engine/ai/captain_ai.gd")
const Auto = preload("res://engine/ai/auto_play.gd")
const Scorecard = preload("res://engine/stats/scorecard.gd")
const Rng = preload("res://engine/core/rng.gd")

var nations: Dictionary = Data.nations()


func _engine(seed_v: int, swap := false, cond := "balanced"):
	var a: Dictionary = nations.aus if swap else nations.ind
	var b: Dictionary = nations.ind if swap else nations.aus
	return Engine_.new(Data.rules(), Data.model(), a, b, seed_v, Data.conditions(cond))


## Random policy: every choice uniform, always legal. The yardstick for "judgement".
class RandomAI extends RefCounted:
	var rng
	func _init(s: int) -> void:
		rng = Rng.new(s, 5)
	func toss_choice(_v) -> String:
		return "field"
	func choose_intent(_v, _f) -> int:
		return [1, 2, 3, 4, 6][rng.rand_int(5)]
	func choose_bowler(_v, legal: Array) -> String:
		return legal[rng.rand_int(legal.size())]
	func choose_ball(v) -> Dictionary:
		var reps: Array = v.players[v.bowler].bowling.repertoire
		return {"d": reps[rng.rand_int(reps.size())], "l": ["off", "stump", "leg"][rng.rand_int(3)],
			"m": ["control", "standard", "attack", "variation"][rng.rand_int(4)],
			"f": v.legal_fields[rng.rand_int(v.legal_fields.size())]}


func _win_rate(a_diff: String, other_kind: String, n: int) -> float:
	var wins := 0.0
	for i in n:
		var e = _engine(7000 + i, i % 2 == 1)
		var other
		if other_kind == "random":
			other = RandomAI.new(i + 40)
		else:
			other = CaptainAI.new(i + 40, other_kind)
		Auto.play_match(e, [CaptainAI.new(i + 1, a_diff), other])
		var w: int = e.result.get("winner", -1)
		wins += 1.0 if w == 0 else (0.5 if w == -1 else 0.0)
	return wins / float(n)


func test_ai_matches_are_legal_consistent_and_deterministic(t) -> void:
	for s in 2:
		var e1 = _engine(100 + s)
		var e2 = _engine(100 + s)
		Auto.play_match(e1, [CaptainAI.new(s, "normal"), CaptainAI.new(s + 9, "hard")])
		Auto.play_match(e2, [CaptainAI.new(s, "normal"), CaptainAI.new(s + 9, "hard")])
		t.ok(e1.is_complete(), "AI match completes")
		t.eq(Scorecard.verify(e1), [], "scorecard consistent for AI match")
		t.eq(e1.innings_scores, e2.innings_scores, "same seeds, same AI: same scores")
		t.eq(e1.decisions, e2.decisions, "same decision log")
		var replayed = Engine_.replay(Data.rules(), Data.model(), nations.ind, nations.aus, 100 + s, e1.decisions, Data.conditions("balanced"))
		t.eq(replayed.innings_scores, e1.innings_scores, "AI match replays exactly from its decision log")


func test_ai_uses_public_information_only(t) -> void:
	var e = _engine(5)
	e.do_toss(0, "bat")
	e.start_innings()
	e.set_bowler(e.legal_bowlers()[0])
	var v: Dictionary = e.view()
	for banned in ["rng", "seed", "seed_value", "batter_state", "conf", "decisions"]:
		t.ok(not v.has(banned), "view does not expose '%s'" % banned)
	t.ok(not v.has("delivery") and not v.has("intent"), "view has no current-ball delivery or intent")
	# Decisions must not change when hidden state (engine RNG, batter confidence) differs.
	var ai1 = CaptainAI.new(3, "hard")
	var plan1: Dictionary = ai1.choose_ball(e.view())
	var int1: int = ai1.choose_intent(e.view(), plan1.f)
	e.rng = Rng.new(999999, 3)
	e.batter_state[e.striker].conf = 5
	var ai2 = CaptainAI.new(3, "hard")
	var plan2: Dictionary = ai2.choose_ball(e.view())
	var int2: int = ai2.choose_intent(e.view(), plan2.f)
	t.eq(plan1, plan2, "bowling plan ignores hidden RNG/confidence")
	t.eq(int1, int2, "batting intent ignores hidden RNG/confidence")


func _view_at(e, over_balls: int, wk: int, runs: int, innings: int, target: int) -> Dictionary:
	var v: Dictionary = e.view()
	v.balls_left = 120 - over_balls
	v.legal_balls = over_balls
	v.wkts = wk
	v.runs = runs
	v.innings = innings
	v.target = target
	v.over = over_balls / 6
	v.striker_balls = 15
	v.phase = "powerplay" if v.over < 6 else ("death" if v.over >= 16 else "middle")
	v.required_rate = float(target - runs) * 6.0 / float(v.balls_left) if innings == 1 else 0.0
	v.pressure = 0.0
	return v


func _best_intent(ai, v: Dictionary, field := "balanced") -> int:
	var eus: Array = ai._intent_values(v, field, 1.0)
	var best := 0
	for i in 5:
		if eus[i] > eus[best]:
			best = i
	return [1, 2, 3, 4, 6][best]


func test_wicket_value_changes_the_right_call(t) -> void:
	var e = _engine(5)
	e.do_toss(0, "bat")
	e.start_innings()
	e.set_bowler(e.legal_bowlers()[0])
	var ai = CaptainAI.new(1, "hard")
	var late: int = _best_intent(ai, _view_at(e, 114, 3, 150, 0, 0))     # last over: wickets are cheap
	var mid: int = _best_intent(ai, _view_at(e, 60, 3, 70, 0, 0))
	var deep: int = _best_intent(ai, _view_at(e, 66, 7, 80, 0, 0))       # 7 down: wickets are dear
	t.ok(late >= mid, "swings harder at the death than mid-innings (%d vs %d)" % [late, mid])
	t.ok(mid >= deep, "protects wickets when 7 down (%d vs %d)" % [mid, deep])
	t.ok(late > deep, "the call differs between the death and 7 down (%d vs %d)" % [late, deep])
	# A deep field makes boundaries costly: it never pushes the batter to swing harder.
	var v_mid := _view_at(e, 60, 3, 70, 0, 0)
	var bal: int = _best_intent(ai, v_mid, "balanced")
	var prot: int = _best_intent(ai, v_mid, "boundary_protection")
	t.ok(prot <= bal, "boundary protection does not raise the intent (%d vs %d)" % [prot, bal])
	var attack_f: int = _best_intent(ai, v_mid, "attacking")
	t.ok(attack_f <= 6 and attack_f >= prot, "attacking field is not safer to slog against than boundary protection")


func test_chase_target_changes_the_right_call(t) -> void:
	var e = _engine(5)
	e.do_toss(0, "bat")
	e.start_innings()
	e.set_bowler(e.legal_bowlers()[0])
	var ai = CaptainAI.new(1, "hard")
	var easy: int = _best_intent(ai, _view_at(e, 90, 3, 100, 1, 112))    # 12 off 30
	var hard: int = _best_intent(ai, _view_at(e, 90, 3, 100, 1, 175))    # 75 off 30
	t.ok(hard > easy, "a steep ask forces bigger intents than a small one (%d vs %d)" % [hard, easy])


func test_stance_shifts_risk_and_difficulty_never_breaks_rules(t) -> void:
	var e = _engine(5)
	e.do_toss(0, "bat")
	e.start_innings()
	e.set_bowler(e.legal_bowlers()[0])
	var hard_ai = CaptainAI.new(11, "hard")
	var states := [[60, 3, 70], [66, 5, 80], [30, 1, 40], [90, 6, 100], [100, 2, 120]]
	var tot := {"defend": 0, "balanced": 0, "attack": 0}
	for st in states:
		var v: Dictionary = _view_at(e, st[0], st[1], st[2], 0, 0)
		var picks := {}
		for name in ["defend", "balanced", "attack"]:
			var eus: Array = hard_ai._intent_values(v, "balanced", float(CaptainAI.BAT_WICKET_SCALE[name]))
			var best := 0
			for i in 5:
				if eus[i] > eus[best]:
					best = i
			picks[name] = best
			tot[name] += best
		t.ok(picks.defend <= picks.balanced and picks.balanced <= picks.attack, "stance ordering holds at %s: %s" % [str(st), str(picks)])
	t.ok(tot.defend < tot.attack, "attack stance swings harder than defend overall: %s" % str(tot))
	for diff in ["easy", "normal", "hard"]:
		var ai = CaptainAI.new(2, diff)
		var plan: Dictionary = ai.choose_ball(e.view())
		t.ok(plan.d in e.legal_deliveries(e.bowler), "%s AI picks a delivery the bowler can bowl" % diff)
		t.ok(plan.f in e.legal_field_presets(), "%s AI picks a legal field" % diff)


func test_ai_beats_random_and_difficulty_ladder_holds(t) -> void:
	var vs_random := _win_rate("hard", "random", 12)
	t.ok(vs_random >= 0.75, "hard AI beats random play (%.2f)" % vs_random)
	var vs_easy := _win_rate("hard", "easy", 14)
	t.ok(vs_easy >= 0.6, "hard AI beats easy AI (%.2f)" % vs_easy)


func test_stance_mode_interrupts_never_skip_a_wicket(t) -> void:
	var e = _engine(21)
	var ais := [CaptainAI.new(1, "normal"), CaptainAI.new(2, "normal")]
	var reasons := {}
	var guard := 0
	while not e.is_complete():
		guard += 1
		if guard > 600:
			break
		var why: String = Auto.play_until_interrupt(e, ais)
		reasons[why] = int(reasons.get(why, 0)) + 1
	t.ok(e.is_complete(), "stance play reaches the end")
	var wk := 0
	for ev in e.events:
		if ev.wicket != null:
			wk += 1
	t.eq(int(reasons.get("wicket", 0)) + int(reasons.get("match_over", 0)) >= wk, true, "every wicket paused play")
	t.ok(int(reasons.get("over_end", 0)) + int(reasons.get("powerplay_over", 0)) >= 25, "overs end pauses play")
	# A wicket on the 6th ball reports "wicket" instead, so one or two powerplay pauses are valid.
	var pp := int(reasons.get("powerplay_over", 0))
	t.ok(pp >= 1 and pp <= 2, "powerplay end pauses at most once per innings (%d)" % pp)
	t.eq(int(reasons.get("match_over", 0)), 1, "match end reported once")
