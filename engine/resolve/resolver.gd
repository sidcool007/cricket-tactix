extends RefCounted
## Delivery pipeline: execution -> extras -> batter response -> dismissal.
## Pure function of (model, context, rng). Knows nothing about UI or match flow.
## Choices only shift probabilities; they never decide outcomes.
##
## ctx: bowler, striker, delivery, intent, field, line, mode, free_hit, fielders,
##      keeper_id, cond (pitch/weather), bstate {balls, conf}, spell_balls,
##      pressure (0..1), field_avg {ground, throwing}, predict (0..1 repetition of this delivery).

const RUNS := [0, 1, 2, 3, 4, 6]  # outcome index -> bat runs (index 6 = wicket)
const KINDS := ["bowled", "lbw", "caught", "caught_behind", "stumped", "run_out", "hit_wicket"]


## Effective bowling quality for this ball: base ability + conditions - fatigue + form.
static func bowler_quality(model: Dictionary, b: Dictionary, cond: Dictionary, spell_balls: int) -> Dictionary:
	var pm: Dictionary = model.player_model
	var w: Dictionary = b.bowling
	var stamina := float(w.stamina) * float(b.get("fitness", 100)) / 100.0
	var fg: Dictionary = pm.fatigue
	var fatigue: float = maxf(0.0, float(spell_balls - int(fg.free_balls))) * (1.0 - stamina / 100.0) * fg.per_ball
	var main := float(w.main)
	var special := 0.0
	var acc := float(w.accuracy)
	if w.style == "pace":
		main += (float(cond.bounce) - 0.5) * pm.bounce_pace_points
		var cs := float(cond.swing)
		var ce := float(cond.seam)
		special = (float(w.swing) * (0.5 + cs) + float(w.seam) * (0.5 + ce)) / (1.0 + cs + ce)
	else:
		special = minf(100.0, main * (0.6 + 0.8 * float(cond.turn)))
		acc -= pm.dew_spin_accuracy_penalty * float(cond.dew)
	acc -= fatigue
	var bw: Dictionary = pm.bowl_weights
	var eff: float = bw.main * main + bw.accuracy * acc + bw.control * float(w.control) + bw.special * special
	eff += float(b.get("form", 0)) - fatigue * fg.to_eff
	return {"eff": eff, "acc": acc, "fatigue": fatigue}


## Batter strength for this ball. "hit" drives boundaries, "def" drives survival.
static func batter_quality(model: Dictionary, s: Dictionary, style: String, delivery: String,
		bstate: Dictionary, pressure: float) -> Dictionary:
	var pm: Dictionary = model.player_model
	var bat: Dictionary = s.batting
	var vs := float(bat.vs_pace if style == "pace" else bat.vs_spin)
	if delivery == "short" or delivery == "bouncer":
		vs = (1.0 - float(pm.matchup_blend)) * vs + float(pm.matchup_blend) * float(bat.vs_short)
	elif delivery == "yorker":
		vs = (1.0 - float(pm.matchup_blend)) * vs + float(pm.matchup_blend) * float(bat.vs_yorker)
	var common: float = (float(bstate.conf) - 50.0) * pm.confidence_to_skill \
		+ (float(s.mental.pressure_response) - 50.0) * pm.pressure_to_skill * pressure \
		+ float(s.get("form", 0))
	var hit: float = (float(bat.power) + float(bat.timing) + float(bat.placement) + vs) / 4.0 + common
	var def: float = (float(bat.technique) + vs) / 2.0 + common
	return {"hit": hit, "def": def}


static func resolve(model: Dictionary, rules: Dictionary, ctx: Dictionary, rng) -> Dictionary:
	var pm: Dictionary = model.player_model
	var bowler: Dictionary = ctx.bowler
	var striker: Dictionary = ctx.striker
	var delivery: String = ctx.delivery
	var intent: int = ctx.intent
	var style: String = bowler.bowling.style
	var mode: String = ctx.mode
	var bq := bowler_quality(model, bowler, ctx.cond, ctx.spell_balls)
	var acc: float = bq.acc
	var res := {"execution": "average", "extra": "", "bat_runs": 0, "extra_runs": 0,
		"boundary": "", "wicket": null, "dropped_catch": ""}

	# 1. Bowler execution quality (accuracy, delivery difficulty, plan mode).
	var diff := float(model.execution_difficulty.get(delivery, 1.0))
	var xp: Dictionary = execution_probs(model, acc, delivery, mode)
	var p_good: float = xp.good
	var p_poor: float = xp.poor
	var r: int = rng.rand_int(10000)
	if r < int(p_poor * 10000.0):
		res.execution = "poor"
	elif r < int((p_poor + p_good) * 10000.0):
		res.execution = "good"

	# 2. Wides and no-balls (line and mode change wide risk).
	var ex: Dictionary = model.extras
	var acc_f := 1.5 - acc / 100.0
	var p_wide: float = ex.wide_base * acc_f * diff * model.line_wide_mult[ctx.line] * model.mode_wide_mult[mode]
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

	# 3. Batter response: intent x delivery x line x mode x execution x field x skill x state.
	var mental: Dictionary = striker.mental
	var noise: float = float(rng.rand_int(2001) - 1000) / 1000.0 * (1.0 - float(mental.consistency) / 100.0) * pm.consistency_noise
	var weights: Array = outcome_weights(model, ctx, bq, res.execution, noise)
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


## Relative weights (dot, 1, 2, 3, 4, 6, wicket) for the batter's response. Pure function:
## no RNG, so the AI can reuse it to estimate expected outcomes.
static func outcome_weights(model: Dictionary, ctx: Dictionary, bq: Dictionary, execution: String, noise: float) -> Array:
	var pm: Dictionary = model.player_model
	var bowler: Dictionary = ctx.bowler
	var striker: Dictionary = ctx.striker
	var delivery: String = ctx.delivery
	var intent: int = ctx.intent
	var style: String = bowler.bowling.style
	var mode: String = ctx.mode
	var mental: Dictionary = striker.mental
	var bt := batter_quality(model, striker, style, delivery, ctx.bstate, ctx.pressure)
	# Repetition: a batter who has seen the same delivery repeatedly reads it.
	var read: float = float(ctx.predict) * pm.predictability_to_skill * (1.5 - float(bowler.bowling.variation) / 100.0) * float(model.mode_predict[mode])
	var kb: float = (bt.hit - bq.eff) / 100.0 + noise + read
	var kw: float = (bt.def - bq.eff) / 100.0 + noise + read
	var sk: Dictionary = model.skill
	var cond: Dictionary = ctx.cond
	var f_bound := clampf(1.0 + sk.boundary_per_point * kb, sk.clamp_min, sk.clamp_max)
	var f_dot := clampf(1.0 - sk.dot_per_point * kb, sk.clamp_min, sk.clamp_max)
	var f_wkt := clampf(1.0 - sk.wicket_per_point * kw, sk.clamp_min, sk.clamp_max)
	# conditions: quick outfield / small ground / dew help the batter
	f_bound *= 1.0 + pm.outfield_bound * (float(cond.outfield) - 0.5) - pm.boundary_size_bound * (float(cond.boundary_size) - 0.5) + pm.dew_bound * float(cond.dew)
	# settling in: new batters are more vulnerable; temperament shortens it
	var settle: float = minf(1.0, float(ctx.bstate.balls) / float(pm.settle_balls))
	f_wkt *= 1.0 + (1.0 - settle) * (pm.settle_wicket_base - pm.settle_wicket_per_temperament * float(mental.temperament))
	if intent >= 4:  # aggression only matters when going big
		f_bound *= 1.0 + (float(mental.aggression) - 50.0) * pm.aggression_bound
		f_wkt *= 1.0 + (float(mental.aggression) - 50.0) * pm.aggression_wicket
	var f_run: float = 1.0 + (float(striker.batting.running) - 50.0) * pm.running_runs - (float(ctx.field_avg.ground) - 58.0) * pm.ground_runs
	var base: Array = model.intent_base[str(intent)]
	var dm: Array = model.delivery_mult[delivery]
	var em: Array = model.execution_mult[execution]
	var emd: Dictionary = model.execution_mult_delivery.get(delivery, {})
	if emd.has(execution):
		em = emd[execution]
	var fm: Array = model.field_mult[ctx.field]
	var lm: Array = model.line_mult[ctx.line]
	var mm: Array = model.mode_mult[mode]
	var ph: Array = model.phase_mult[ctx.get("phase", "middle")]
	var weights: Array = []
	for i in 7:
		var w: float = float(base[i]) * float(dm[i]) * float(em[i]) * float(fm[i]) * float(lm[i]) * float(mm[i]) * float(ph[i])
		if i == 0:
			w *= f_dot
		elif i == 1 or i == 2 or i == 3:
			w *= f_run
		elif i == 4 or i == 5:
			w *= f_bound
		else:
			w *= f_wkt
		weights.append(int(round(w * 100.0)))
	return weights

static func execution_probs(model: Dictionary, acc: float, delivery: String, mode: String) -> Dictionary:
	var diff := float(model.execution_difficulty.get(delivery, 1.0))
	var ep: Dictionary = model.execution_probs
	var me: Dictionary = model.mode_exec[mode]
	var p_good := clampf((ep.good_base + ep.good_per_accuracy * acc) / diff + me.good, 0.02, 0.9)
	var p_poor := clampf(maxf(ep.poor_min, ep.poor_base + ep.poor_per_accuracy * acc) * diff + me.poor, 0.02, 0.6)
	return {"good": p_good, "poor": p_poor}


## Expected probabilities (dot, 1, 2, 3, 4, 6, wicket) for ctx, averaged over bowler execution
## quality, with no batter noise. Used by the AI to compare options; not used for outcomes.
static func expected_probs(model: Dictionary, ctx: Dictionary) -> Array:
	var bq := bowler_quality(model, ctx.bowler, ctx.cond, int(ctx.spell_balls))
	var xp := execution_probs(model, bq.acc, ctx.delivery, ctx.mode)
	var out := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var parts := [["poor", xp.poor], ["good", xp.good], ["average", 1.0 - xp.poor - xp.good]]
	for part in parts:
		var w: Array = outcome_weights(model, ctx, bq, part[0], 0.0)
		var tot := 0.0
		for x in w:
			tot += float(x)
		if tot <= 0.0:
			continue
		for i in 7:
			out[i] += float(part[1]) * float(w[i]) / tot
	return out


static func _resolve_wicket(model: Dictionary, ctx: Dictionary, delivery: String, intent: int,
		style: String, restricted: bool, res: Dictionary, rng) -> void:
	var pm: Dictionary = model.player_model
	var table: Dictionary = model.wicket_kind_weights[style].get(delivery, model.wicket_kind_weights[style].get("default"))
	var lk: Dictionary = model.line_kind_mult[ctx.line]
	var kw: Array = []
	for k in KINDS:
		var w: float = float(table[k]) * float(lk.get(k, 1.0))
		if k == "run_out":
			w *= float(model.run_out_intent_mult[str(intent)])
			w *= maxf(0.2, 1.0 - (float(ctx.striker.batting.running) - 50.0) * pm.running_runout)
			w *= 1.0 + (float(ctx.field_avg.throwing) - 58.0) * pm.throwing_runout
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
