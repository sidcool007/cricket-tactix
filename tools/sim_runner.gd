extends SceneTree
## Headless batch simulator.
##   godot --headless --path . --script res://tools/sim_runner.gd -- --matches 500 --seed 1 [--ai hard]
## --ai easy|normal|hard plays both sides with the captain AI instead of the baseline policy.
## Reports aggregate stats, scorecard-invariant failures and throughput.
## Stats from the UNCALIBRATED model are diagnostics, not evidence of realism.

const Data = preload("res://engine/core/data.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")
const Policy = preload("res://tools/baseline_policy.gd")
const Scorecard = preload("res://engine/stats/scorecard.gd")
const Rng = preload("res://engine/core/rng.gd")
const CaptainAI = preload("res://engine/ai/captain_ai.gd")
const Auto = preload("res://engine/ai/auto_play.gd")


func _init() -> void:
	var matches := 200
	var seed_v := 1
	var ai_mode := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--matches":
			matches = int(args[i + 1])
		elif args[i] == "--seed":
			seed_v = int(args[i + 1])
		elif args[i] == "--ai":
			ai_mode = args[i + 1]
	var rules := Data.rules()
	var model := Data.model()
	var nations := Data.nations()
	var ids: Array = nations.keys()
	var pick := Rng.new(seed_v, 5)

	var legal := 0
	var dots := 0
	var fours := 0
	var sixes := 0
	var wickets := 0
	var extras := 0
	var innings_n := 0
	var total_runs := 0
	var phase_runs := {"powerplay": 0, "middle": 0, "death": 0}
	var phase_balls := {"powerplay": 0, "middle": 0, "death": 0}
	var intent_mix := {"powerplay": [0, 0, 0, 0, 0], "middle": [0, 0, 0, 0, 0], "death": [0, 0, 0, 0, 0]}
	var chase_wins := 0
	var ties := 0
	var failures: Array = []
	var t0 := Time.get_ticks_msec()

	for m in matches:
		var a: String = ids[pick.rand_int(ids.size())]
		var b: String = ids[pick.rand_int(ids.size())]
		while b == a:
			b = ids[pick.rand_int(ids.size())]
		var match_seed := seed_v * 100000 + m
		var e = Engine_.new(rules, model, nations[a], nations[b], match_seed)
		if ai_mode != "":
			Auto.play_match(e, [CaptainAI.new(match_seed + 1, ai_mode), CaptainAI.new(match_seed + 2, ai_mode)])
		else:
			Policy.new(match_seed + 1).play_match(e)
		var probs := Scorecard.verify(e)
		if not probs.is_empty():
			failures.append({"seed": match_seed, "problems": probs})
		for ev in e.events:
			if ev.legal:
				legal += 1
				intent_mix[ev.phase][[1, 2, 3, 4, 6].find(ev.intent)] += 1
				phase_balls[ev.phase] += 1
				if ev.total_runs == 0 and ev.wicket == null:
					dots += 1
			total_runs += ev.total_runs
			phase_runs[ev.phase] += ev.total_runs
			if ev.boundary == "4":
				fours += 1
			elif ev.boundary == "6":
				sixes += 1
			if ev.wicket != null:
				wickets += 1
			if ev.extra != "":
				extras += ev.extra_runs
		innings_n += e.innings_scores.size()
		if e.result.kind == "tie":
			ties += 1
		elif e.result.kind == "wickets":
			chase_wins += 1

	var secs := maxf(0.001, float(Time.get_ticks_msec() - t0) / 1000.0)
	print("matches=%d innings=%d legal_balls=%d" % [matches, innings_n, legal])
	print("avg_innings_total=%.1f  runs_per_over=%.2f" % [float(total_runs) / innings_n, float(total_runs) * 6.0 / legal])
	print("dot%%=%.1f  fours%%=%.1f  sixes%%=%.1f  wkts/ball=%.3f  extras/innings=%.1f" % [
		100.0 * dots / legal, 100.0 * fours / legal, 100.0 * sixes / legal,
		float(wickets) / legal, float(extras) / innings_n])
	for p in ["powerplay", "middle", "death"]:
		print("  rpo_%s=%.2f" % [p, float(phase_runs[p]) * 6.0 / maxi(1, phase_balls[p])])
	for p in ["powerplay", "middle", "death"]:
		var tot := float(maxi(1, phase_balls[p]))
		var m: Array = intent_mix[p]
		print("  intent%%_%s  1:%.0f 2:%.0f 3:%.0f 4:%.0f 6:%.0f" % [p, 100.0 * m[0] / tot, 100.0 * m[1] / tot, 100.0 * m[2] / tot, 100.0 * m[3] / tot, 100.0 * m[4] / tot])
	print("chase_success=%.1f%%  ties=%d" % [100.0 * chase_wins / matches, ties])
	print("invariant_failures=%d" % failures.size())
	for f in failures.slice(0, 3):
		print("  FAIL seed=%d %s" % [f.seed, str(f.problems)])
	print("throughput: %.1fs  %.1f matches/s  %.0f balls/s" % [secs, matches / secs, float(legal) / secs])
	quit(1 if failures.size() > 0 else 0)
