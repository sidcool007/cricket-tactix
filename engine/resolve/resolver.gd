extends RefCounted
## Delivery pipeline: execution -> extras -> batter response -> dismissal.
## Pure function of (model, context, rng). Knows nothing about UI or match flow.
## Choices only shift probabilities; they never decide outcomes.

const RUNS := [0, 1, 2, 3, 4, 6]  # outcome index -> bat runs (index 6 = wicket)
const KINDS := ["bowled", "lbw", "caught", "caught_behind", "stumped", "run_out", "hit_wicket"]


static func resolve(model: Dictionary, rules: Dictionary, ctx: Dictionary, rng) -> Dictionary:
	var bowler: Dictionary = ctx.bowler
	var bwl: Dictionary = bowler.bowling
	var striker: Dictionary = ctx.striker
	var delivery: String = ctx.delivery
	var intent: int = ctx.intent
	var style: String = bwl.style
	var acc := float(bwl.accuracy) + float(bowler.get("form", 0))
	var res := {"execution": "average", "extra": "", "bat_runs": 0, "extra_runs": 0,
		"boundary": "", "wicket": null, "dropped_catch": ""}

	# 1. Bowler execution quality.
	var diff := float(model.execution_difficulty.get(delivery, 1.0))
	var ep: Dictionary = model.execution_probs
	var p_good := clampf((ep.good_base + ep.good_per_accuracy * acc) / diff, 0.02, 0.9)
	var p_poor := maxf(ep.poor_min, ep.poor_base + ep.poor_per_accuracy * acc) * diff
	var r: int = rng.rand_int(10000)
	if r < int(p_poor * 10000.0):
		res.execution = "poor"
	elif r < int((p_poor + p_good) * 10000.0):
		res.execution = "good"

	# 2. Wides and no-balls.
	var ex: Dictionary = model.extras
	var acc_f := 1.5 - acc / 100.0
	var p_wide: float = ex.wide_base * acc_f * diff
	if res.execution == "poor":
		p_wide *= ex.poor_wide_mult
	var p_nb: float = (ex.noball_pace if style == "pace" else ex.noball_spin) * acc_f
	r = rng.rand_int(100000)
	if r < int(p_wide * 100000.0):
		res.extra = "wide"
		res.extra_runs = int(rules.wide_runs)
		return res
	if r < int((p_wide + p_nb) * 100000.0):
		res.extra = "no_ball"
		res.extra_runs = int(rules.no_ball_runs)
	var restricted: bool = ctx.free_hit or res.extra == "no_ball"

	# 3. Batter response: intent x delivery x execution x field x skill.
	var bat: Dictionary = striker.batting
	var vs := float(bat.vs_pace if style == "pace" else bat.vs_spin)
	var bform := float(striker.get("form", 0))
	var bowl_eff := float(bwl.skill) * 0.7 + float(bwl.accuracy) * 0.3 + float(bowler.get("form", 0))
	var kb := ((float(bat.power) + float(bat.timing) + vs) / 3.0 + bform - bowl_eff) / 100.0
	var kw := ((float(bat.technique) + vs) / 2.0 + bform - bowl_eff) / 100.0
	var sk: Dictionary = model.skill
	var f_bound := clampf(1.0 + sk.boundary_per_point * kb, sk.clamp_min, sk.clamp_max)
	var f_dot := clampf(1.0 - sk.dot_per_point * kb, sk.clamp_min, sk.clamp_max)
	var f_wkt := clampf(1.0 - sk.wicket_per_point * kw, sk.clamp_min, sk.clamp_max)
	var base: Array = model.intent_base[str(intent)]
	var dm: Array = model.delivery_mult[delivery]
	var em: Array = model.execution_mult[res.execution]
	var fm: Array = model.field_mult[ctx.field]
	var weights: Array = []
	for i in 7:
		var w := float(base[i]) * float(dm[i]) * float(em[i]) * float(fm[i])
		if i == 0:
			w *= f_dot
		elif i == 4 or i == 5:
			w *= f_bound
		elif i == 6:
			w *= f_wkt
		weights.append(int(round(w * 100.0)))
	var outcome: int = rng.weighted_index(weights)

	if outcome != 6:
		res.bat_runs = RUNS[outcome]
	else:
		_resolve_wicket(model, ctx, delivery, intent, style, restricted, res, rng)

	if res.bat_runs == 4 or res.bat_runs == 6:
		res.boundary = str(res.bat_runs)

	# 4. Byes / leg-byes only on an otherwise dead legal ball.
	if res.extra == "" and res.wicket == null and res.bat_runs == 0 and res.dropped_catch == "":
		r = rng.rand_int(100000)
		if r < int(ex.bye * 100000.0):
			res.extra = "bye"
			res.extra_runs = 1
		elif r < int((ex.bye + ex.leg_bye) * 100000.0):
			res.extra = "leg_bye"
			res.extra_runs = 1
	return res


static func _resolve_wicket(model: Dictionary, ctx: Dictionary, delivery: String, intent: int,
		style: String, restricted: bool, res: Dictionary, rng) -> void:
	var table: Dictionary = model.wicket_kind_weights[style].get(delivery, model.wicket_kind_weights[style].get("default"))
	var kw: Array = []
	for k in KINDS:
		var w := float(table[k])
		if k == "run_out":
			w *= float(model.run_out_intent_mult[str(intent)])
		if k == "stumped" and ctx.keeper_id == "":
			w = 0.0
		kw.append(int(round(w * 10.0)))
	var kind: String = KINDS[rng.weighted_index(kw)]
	var fielders: Array = ctx.fielders
	var fielder := ""
	match kind:
		"caught":
			fielder = fielders[rng.rand_int(fielders.size())].id
		"caught_behind", "stumped":
			fielder = ctx.keeper_id if ctx.keeper_id != "" else fielders[rng.rand_int(fielders.size())].id
		"run_out":
			fielder = fielders[rng.rand_int(fielders.size())].id
	# Free hit / no-ball: only a run-out can dismiss. The ball is a dot instead.
	if restricted and kind != "run_out":
		return
	if kind == "caught" or kind == "caught_behind":
		var catching := 60.0
		for f in fielders:
			if f.id == fielder:
				catching = float(f.fielding.catching)
		var c: Dictionary = model.catching
		var p_drop := maxf(c.drop_min, c.drop_base + c.drop_per_catching * catching)
		if rng.chance(p_drop):
			res.dropped_catch = fielder
			return
	if kind == "run_out":
		res.bat_runs = maxi(0, intent - 1) if intent <= 3 else 0
	res.wicket = {"kind": kind, "batter": ctx.striker.id, "fielder": fielder}
