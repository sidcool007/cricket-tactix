class_name AI
extends RefCounted
## Opposition AI + coach hints. Uses only public information: match state, the human's observed
## history, conditions and the field. Difficulty changes decision noise and history-reading, never outcomes.

const INTENTS := [1, 2, 3, 4, 6]
const DRES := [1.0, .936, .851, .749, .627, .49, .349, .22, .119, .047, 0.0]  # resource-by-wickets-lost shape (approximate, NOT official DLS)
const LINES := ["stumps", "off", "leg"]

static func lvl(m: CricketMatch) -> Dictionary:
	return Difficulty.get_level(m.s.diff)

# ---- value model: projected final score / win chance --------------------------------------
static func resources(f: float, wl: int, max_w: int) -> float:
	var idx := clampi(roundi(float(wl) * 10.0 / float(max_w)), 0, 10)
	var fw: float = 1.0 - (1.0 - DRES[idx]) * pow(f, 0.6)
	return pow(f, 0.9) * fw

static func test_value(m: CricketMatch, inn: Dictionary, runs: int, wl: int, balls: int) -> float:
	## Value of a Test position to the side batting. There is no overs limit, so a wicket is worth a number of runs and time is what presses.
	## In the last innings the value is a mix of winning and drawing chances; before that it is runs less the cost of wickets, with a lead
	## making the side hurry as the match runs out. Public facts only.
	var B: int = Rules.bpo(inn.rules)
	var left: int = m.balls_left(inn) - (balls - int(inn.balls))
	var idx: int = int(inn.idx)
	if int(inn.target) > 0:
		if runs >= int(inn.target):
			return 40.0
		if wl >= int(inn.rules.max_wickets):
			return 0.0
		if left <= 0:
			return 14.0
		var need: float = float(int(inn.target) - runs)
		var wk_left: float = float(int(inn.rules.max_wickets) - wl)
		var cap: float = (0.60 - 0.04 * float(wl)) * float(left)            # what the side can score in the time left with these wickets in hand
		var p_win: float = 1.0 / (1.0 + exp(-(cap - need) / maxf(18.0 + 0.04 * float(left), 1.0) * 1.1))
		var p_surv: float = 1.0 / (1.0 + exp(-(wk_left * 55.0 - float(left)) / 70.0))
		return 40.0 * p_win + 14.0 * maxf(p_surv - p_win, 0.0)
	var accel := 0.0
	if idx >= 2 and m.test_lead() > 0:
		accel = clampf((150.0 - float(left) / float(B)) / 150.0, 0.0, 1.0) * 0.9
	return float(runs) * (1.0 + accel) - 30.0 * float(wl)

static func state_value(m: CricketMatch, inn: Dictionary, runs: int, wl: int, balls: int) -> float:
	if Rules.is_test(inn.rules):
		return test_value(m, inn, runs, wl, balls)
	var B: int = Rules.bpo(inn.rules)
	var maxb: int = inn.rules.overs * B
	var left := maxb - balls
	var f := float(left) / float(maxb)
	var par: float = float(m.s.venue.par) * Rules.par_k(inn.rules) * 0.97
	if inn.so:
		par = 12.0
	var res := resources(f, wl, inn.rules.max_wickets)
	var proj := float(runs) + par * res
	if inn.target <= 0:
		return proj
	if runs >= inn.target:
		return 40.0
	if wl >= inn.rules.max_wickets or left <= 0:
		return 0.0
	var sigma: float = (2.4 * sqrt(float(left)) + 3.0) * (1.0 + 0.5 * float(maxb) / 600.0)
	var z: float = (proj - inn.target + 0.5) / sigma
	return 40.0 / (1.0 + exp(-1.7 * z))

static func outcome_value(m: CricketMatch, inn: Dictionary, pr: Dictionary) -> float:
	## Expected batter-side value after one delivery with outcome probabilities `pr`.
	var v := 0.0
	var b: int = inn.balls + 1
	for k in ["dot", "1", "2", "3", "4", "6"]:
		var runs: int = 0 if k == "dot" else int(k)
		v += pr[k] * state_value(m, inn, inn.runs + runs, inn.wkts, b)
	v += pr["W"] * state_value(m, inn, inn.runs, inn.wkts + 1, b)
	return v

static func _softmax_pick(vals: Array, tau: float, rng: RandomNumberGenerator, blunder: float) -> int:
	if blunder > 0.0 and rng.randf() < blunder:
		return rng.randi() % vals.size()
	var mx: float = vals.max()
	var w: Array = []
	for v in vals:
		w.append(exp((v - mx) / maxf(tau, 0.001)))
	return Resolver.sample_weights(w, rng)

static func _rng(m: CricketMatch, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (int(m.s.seed) * 31 + int(m.s.ball_counter) * 977 + salt * 131) & 0x7fffffffffff
	return r

# ---- priors -------------------------------------------------------------------------------------
static func delivery_prior(m: CricketMatch, human_bowler: bool) -> Array:
	## [[delivery, weight]...] what the batter expects from this bowler.
	var inn := m.cur()
	var reps := Pl.repertoire(m.bowler_p(inn.bowler))
	var cnt := {}
	for d in reps:
		cnt[d] = 1.0
	if human_bowler:
		var seen := 0
		for k in range(inn.hist.size() - 1, -1, -1):
			if inn.hist[k].b == inn.bowler and seen < 12 and cnt.has(inn.hist[k].d):
				cnt[inn.hist[k].d] += 1.0 + (1.0 if seen < 4 else 0.0)
				seen += 1
	var out: Array = []
	var t := 0.0
	for d in reps:
		t += cnt[d]
	for d in reps:
		out.append([d, cnt[d] / t])
	return out

static var prob_model: String = "full"      # "full": Resolver.expected (every fielding sector, the batter's execution integrated out), what resolve() really does;
											# "quick": Resolver.probs, the old three-sector neutral approximation (kept for the benchmark in tests/ai_resolver.gd)

static func _pr(c: Dictionary) -> Dictionary:
	## The outcome chances every strategic choice is judged on. Measured (docs/qa/AI_RESOLVER_VALIDATION.md): the quick model picked a different best
	## batting intent from the observed frequencies in 33% of T20 states against 17% for this one, losing six times the value.
	return Resolver.probs(c) if prob_model == "quick" else Resolver.expected(c, true)

static func _ctx_for(m: CricketMatch, intent: int, d: String, line: String, tactic: String, preset: String = "") -> Dictionary:
	return m.ball_ctx(intent, {"type": d, "line": line, "tactic": tactic}, preset)

static func intent_values(m: CricketMatch, prior: Array) -> Array:
	var inn := m.cur()
	var out: Array = []
	for i in INTENTS:
		var v := 0.0
		for pd in prior:
			var pr := _pr(_ctx_for(m, i, pd[0], "stumps", "none"))
			v += pd[1] * outcome_value(m, inn, pr)
		out.append(v)
	return out

static func choose_intent(m: CricketMatch, best_only: bool = false) -> int:
	var inn := m.cur()
	var human_bowler: bool = m.s.user == inn.bowl
	var vals := intent_values(m, delivery_prior(m, human_bowler))
	if best_only:
		return INTENTS[vals.find(vals.max())]
	var L := lvl(m)
	var rng := _rng(m, 1)
	if Rules.is_test(inn.rules):
		return test_intent(m, vals, rng)
	# free hits: AI knows it can swing hard
	return INTENTS[_softmax_pick(vals, L.tau * 4.0, rng, L.blunder)]

static func test_intent(m: CricketMatch, vals: Array, rng: RandomNumberGenerator) -> int:
	## A Test batter plays himself in: the value model picks the shot but a settled-in rhythm (defence first) is blended in so an innings is not a sprint.
	var inn := m.cur()
	var w: Array = [.52, .26, .12, .08, .02]
	var card: Dictionary = inn.bc[inn.striker]
	if int(card.balls) < 12:
		w = [.66, .22, .07, .04, .01]
	var L := lvl(m)
	if float(L.blunder) > 0.0 and rng.randf() < float(L.blunder):
		return INTENTS[rng.randi() % INTENTS.size()]                 # a mistake, as at every other format (Rookie 12%, Pro 4%, Veteran 1.2%)
	# The temperature follows the difficulty level: Pro keeps the calibrated 2.2, Rookie is looser and Veteran and Legend sharper (K-07: it used to be 2.2 at every level).
	var temp: float = 2.2 * float(L.tau) / 0.22
	# The settled-in rhythm is a habit the model's values can override: a sharper AI leans on it less (Pro keeps the calibrated weights), a Rookie more.
	var habit: float = [1.5, 1.0, 0.75, 0.5][clampi(int(m.s.diff), 0, 3)]
	var mx: float = vals.max()
	var tot := 0.0
	var mix: Array = []
	for k in INTENTS.size():
		var e: float = exp((vals[k] - mx) / maxf(temp, 0.05)) * pow(float(w[k]), habit)
		mix.append(e)
		tot += e
	return INTENTS[Resolver.sample_weights(mix, rng)]

static func _intent_dist(m: CricketMatch, human_batter: bool) -> Array:
	## What the bowler expects the batter to do: rational prior blended with observed habits.
	var inn := m.cur()
	var vals: Array = intent_values(m, delivery_prior(m, false))
	var mx: float = vals.max()
	var p: Array = []
	var t := 0.0
	for v in vals:
		var e := exp((v - mx) / 1.6)
		p.append(e)
		t += e
	for k in p.size():
		p[k] /= t
	if human_batter:
		var h: Array = m.s.hist.intents
		var n := h.size()
		if n > 0:
			var read: float = lvl(m).read * float(n) / (float(n) + 4.0)
			var f: Array = [0.5, 0.5, 0.5, 0.5, 0.5]
			for x in h:
				f[INTENTS.find(x)] += 1.0
			var ft := 0.0
			for x in f:
				ft += x
			for k in p.size():
				p[k] = (1.0 - read) * p[k] + read * f[k] / ft
	return p

static func _candidates(m: CricketMatch, fast: bool) -> Array:
	var inn := m.cur()
	var out: Array = []
	var bowler: Dictionary = m.bowler_p(inn.bowler)
	var pp: bool = m.in_powerplay(inn)
	var want_wkts: bool = pp or (inn.target == 0 and inn.balls / Rules.bpo(inn.rules) < int(inn.rules.overs * 0.7))
	for dd in m.deliveries(inn.bowler):
		if not dd.ok:
			continue
		for ln in (["stumps", "off"] if fast else LINES):
			out.append({"type": dd.type, "line": ln, "tactic": "attack" if want_wkts else "control"})
	return out

static func choose_delivery(m: CricketMatch, best_only: bool = false, fast: bool = false, coach: bool = false) -> Dictionary:
	var inn := m.cur()
	var human_batter: bool = m.s.user == inn.bat
	var cands := _candidates(m, fast)
	var p := _intent_dist(m, human_batter)
	var vals: Array = []
	for c in cands:
		var v := 0.0
		for k in INTENTS.size():
			var pr := _pr(_ctx_for(m, INTENTS[k], c.type, c.line, c.tactic))
			v += p[k] * outcome_value(m, inn, pr)
		vals.append(-v)  # bowler minimises batter value
	if coach:
		# The coach is a good assistant, not an oracle: a seeded pick among the three best options.
		var order: Array = range(vals.size())
		order.sort_custom(func(a, b): return vals[a] > vals[b])
		var r := _rng(m, 7).randf()
		var rank := 0 if r < 0.40 else (1 if r < 0.75 else 2)
		return cands[order[mini(rank, order.size() - 1)]]
	if best_only:
		return cands[vals.find(vals.max())]
	var L := lvl(m)
	return cands[_softmax_pick(vals, L.tau * 4.0, _rng(m, 2), L.blunder)]

static func choose_field(m: CricketMatch, best_only: bool = false) -> String:
	var inn := m.cur()
	var bowler: Dictionary = m.bowler_p(inn.bowler)
	var reps: Array = m.deliveries(inn.bowler).filter(func(d): return d.ok).map(func(d): return d.type)
	var use: Array = reps.slice(0, 3)
	var human_batter: bool = m.s.user == inn.bat
	var p := _intent_dist(m, human_batter)
	var vals: Array = []
	for preset in Field.IDS:
		var v := 0.0
		for d in use:
			for k in INTENTS.size():
				var pr := _pr(_ctx_for(m, INTENTS[k], d, "stumps", "none", preset))
				v += p[k] * outcome_value(m, inn, pr) / use.size()
		vals.append(-v)
	if best_only:
		return Field.IDS[vals.find(vals.max())]
	var L := lvl(m)
	# The presets differ by about 0.12 in value where intents and deliveries differ by about 0.7, so the same absolute temperature made this choice close to a
	# random pick at every level (measured: the seeded choice equalled the best preset in 13 to 17% of draws, one in seven by chance). The temperature is
	# relative to the spread of the options, as sharp as the intent choice (0.74 is the typical spread of the intent values) at the same level.
	var spread: float = maxf(float(vals.max()) - float(vals.min()), 0.02)
	return Field.IDS[_softmax_pick(vals, L.tau * 4.0 * spread / 0.74, _rng(m, 3), L.blunder)]

static func choose_bowler(m: CricketMatch) -> int:
	var inn := m.cur()
	var overs: int = inn.rules.overs
	var B: int = Rules.bpo(inn.rules)
	var over: int = inn.balls / B
	var pp: bool = over < inn.rules.powerplay_overs
	var dov: int = Rules.death_overs(inn.rules)
	var death: bool = dov > 0 and over >= overs - dov
	var avail: Array = m.available_bowlers().filter(func(b): return b.ok)
	var rng := _rng(m, 4)
	var st: Dictionary = m.batter(inn.striker)
	var vals: Array = []
	var ranked: Array = avail.duplicate()
	ranked.sort_custom(func(x, y): return Pl.bowl_ovr(x.p) > Pl.bowl_ovr(y.p))
	for b in avail:
		var p: Dictionary = b.p
		var sc: float = Pl.bowl_ovr(p)
		var a: Dictionary = p.a
		if pp and Pl.is_pace(p):
			sc += 3.0 + (a.swing - 55.0) * 0.08 * float(m.s.venue.swing)
		if death:
			sc += (a.variation + a.accuracy - 100.0) * 0.07
		if not pp and not death and Pl.is_spin(p):
			sc += 3.0 * float(m.s.venue.turn)
		if Pl.is_spin(p):
			sc += (60.0 - st.a.vs_spin) * 0.08
		else:
			sc += (60.0 - st.a.vs_pace) * 0.08
		if Rules.is_test(inn.rules):
			var bowled_ov: float = float(inn.wc[b.i].balls) / float(B)
			sc -= minf(bowled_ov, 40.0) * 0.5                       # spells are rotated: a tired bowler is rested
			if int(inn.balls) < 36 and Pl.is_pace(p):
				sc += 4.0                                           # the new ball goes to the quicks
		else:
			sc += (b.left / float(B)) * 0.9
		var rank := ranked.find(b)
		if over < overs - 7 and rank < 2 and b.left <= 2 * B and overs >= 20:
			sc -= 6.0  # hold back the best bowlers for later
		if inn.wc[b.i].balls == 0 and overs >= 20:
			sc -= 0.0
		vals.append(sc)
	if avail.is_empty():
		return -1
	var L := lvl(m)
	return avail[_softmax_pick(vals, 1.2 + L.tau * 8.0, rng, L.blunder)].i

# ---- coach hints ---------------------------------------------------------------------------------
static func hint_intent(m: CricketMatch) -> Dictionary:
	## The recommended intent comes from the model's values. The written reason is chosen AFTER it and may never argue against it: a reason that
	## pushes aggression is only given for an aggressive pick (4 or 6) and one that urges caution only for a cautious pick (1 to 3). Where the situation
	## suggests one thing and the model prefers the other, the reason says so plainly instead of repeating the situation's usual advice.
	## "stance" is what the reason claims ("aggressive", "cautious" or "neutral"); tests check it against "intent".
	var inn := m.cur()
	var vals := intent_values(m, delivery_prior(m, m.s.user == inn.bowl))
	var best: int = INTENTS[vals.find(vals.max())]
	var info := m.info()
	var attack: bool = best >= 4
	var why := ""
	var stance := "neutral"
	if inn.free_hit:
		if attack:
			why = "Free hit: they cannot dismiss you except by run out. Swing hard."
			stance = "aggressive"
		else:
			why = "Free hit: only a run out can dismiss you, but the %d is still the best value here." % best
			stance = "cautious"
	elif info.chasing and info.rrr >= 11.0 and info.left <= 36:
		if attack:
			why = "Need %.1f an over. Time to take the game on." % info.rrr
			stance = "aggressive"
		else:
			why = "Need %.1f an over, but the model rates the big shots as costing more than they gain right now." % info.rrr
			stance = "cautious"
	elif info.chasing and info.rrr <= 6.5:
		if attack:
			why = "Comfortable rate, but this matchup rewards attacking: the %d is worth the risk." % best
			stance = "aggressive"
		else:
			why = "Comfortable rate. Keep wickets in hand and rotate."
			stance = "cautious"
	elif inn.dot_streak >= 3:
		why = "%d dots in a row. Pressure is building, find a release." % inn.dot_streak
	elif inn.wkts >= 6 and best <= 2:
		why = "Lower order is thin. Protect your wickets."
		stance = "cautious"
	elif attack:
		why = "This matchup favours aggression right now."
		stance = "aggressive"
	else:
		why = "Build the innings. Rotating strike keeps the scoreboard ticking."
		stance = "cautious"
	return {"intent": best, "why": why, "stance": stance}

static func hint_delivery(m: CricketMatch) -> Dictionary:
	var inn := m.cur()
	var c := choose_delivery(m, false, true, true)
	var why := ""
	var info := m.info()
	if inn.free_hit:
		why = "Free hit: keep it tight, avoid width."
	elif c.type == "yorker":
		why = "Yorker: hardest to hit, but risky if you miss your length."
	elif c.type in ["bouncer", "short"]:
		why = "Test the batter with pace and bounce."
	elif c.type == "slower":
		why = "Change the pace: aggressive batters mistime it."
	elif c.type in ["googly", "flipper", "arm_ball", "topspinner", "slider"]:
		why = "A variation will upset the batter's rhythm."
	else:
		why = "Hit the deck hard and make them earn it."
	if info.powerplay and Pl.is_pace(m.bowler_p(inn.bowler)):
		why += " New-ball swing is a wicket threat."
	return {"type": c.type, "line": c.line, "tactic": c.tactic, "why": why}

# ---- cheap heuristics for background simulation (other fixtures in a tournament) ------------------
static func quick_intent(m: CricketMatch, rng: RandomNumberGenerator) -> int:
	var inn := m.cur()
	var info := m.info()
	var over: int = inn.balls / Rules.bpo(inn.rules)
	var dov: int = Rules.death_overs(inn.rules)
	var w: Array
	if Rules.is_test(inn.rules):
		return INTENTS[Resolver.sample_weights(_test_weights(m, info), rng)]
	var long_form: bool = int(inn.rules.overs) >= 40            # 50-over cricket: build first, hit at the end
	if over < inn.rules.powerplay_overs:
		w = [.32, .22, .22, .17, .07] if long_form else [.20, .15, .20, .30, .15]
	elif dov > 0 and over >= inn.rules.overs - dov:
		w = [.12, .10, .20, .30, .28] if long_form else [.10, .10, .20, .30, .30]
		if long_form and over < inn.rules.overs - 5:
			w = [.22, .16, .22, .26, .14]
	else:
		w = [.40, .26, .20, .10, .04] if long_form else [.28, .20, .22, .20, .10]
	if info.chasing:
		var r: float = info.rrr
		if r > 10.0:
			w = [.05, .08, .17, .38, .32]
		elif r > 8.5:
			w = [.12, .13, .2, .33, .22]
		elif r < 6.0:
			w = [.35, .25, .2, .15, .05]
	if inn.wkts >= 7 and info.left > 18:
		w = [.40, .25, .2, .1, .05]
	if inn.free_hit:
		w = [.0, .0, .1, .3, .6]
	return INTENTS[Resolver.sample_weights(w, rng)]

static func _test_weights(m: CricketMatch, info: Dictionary) -> Array:
	var inn := m.cur()
	var card: Dictionary = inn.bc[inn.striker]
	var w: Array = [.50, .26, .13, .08, .03]
	if int(card.balls) < 12:
		w = [.64, .22, .08, .05, .01]
	var left_ov: int = m.balls_left(inn) / Rules.bpo(inn.rules)
	var idx: int = int(inn.idx)
	if info.chasing:
		var rrr: float = float(info.rrr)
		if rrr > 4.2 and left_ov < 40:
			w = [.20, .20, .22, .26, .12]
		elif rrr > 3.4 and left_ov < 70:
			w = [.34, .24, .18, .17, .07]
		elif rrr < 2.0:
			w = [.62, .24, .09, .04, .01]
	elif idx >= 2 and m.test_lead() > 150 and left_ov < 130:
		w = [.30, .22, .20, .20, .08]
	if int(inn.wkts) >= 7 and not info.chasing:
		w = [.62, .24, .09, .04, .01]
	if inn.free_hit:
		w = [.0, .05, .15, .30, .50]
	return w

static func quick_delivery(m: CricketMatch, rng: RandomNumberGenerator) -> Dictionary:
	var inn := m.cur()
	var over: int = inn.balls / Rules.bpo(inn.rules)
	var ok: Array = m.deliveries(inn.bowler).filter(func(d): return d.ok)
	var w: Array = []
	var death: bool = Rules.death_overs(inn.rules) > 0 and over >= inn.rules.overs - Rules.death_overs(inn.rules)
	for d in ok:
		var x := 1.0
		match d.type:
			"yorker": x = 2.4 if death else 0.6
			"slower": x = 1.6 if death else 0.7
			"good": x = 2.0
			"full": x = 1.2
			"short": x = 0.8
			"bouncer": x = 0.5
			"stock": x = 2.4
		w.append(x)
	var pick: Dictionary = ok[Resolver.sample_weights(w, rng)]
	return {"type": pick.type, "line": ["stumps", "off", "off"][rng.randi() % 3], "tactic": "attack" if over < inn.rules.powerplay_overs else "control"}

static func quick_field(m: CricketMatch) -> String:
	var inn := m.cur()
	var over: int = inn.balls / Rules.bpo(inn.rules)
	return Field.suggest_for(m.bowler_p(inn.bowler), over, inn.rules)

static func quick_bowler(m: CricketMatch, rng: RandomNumberGenerator) -> int:
	var avail: Array = m.available_bowlers().filter(func(b): return b.ok)
	var w: Array = []
	var test: bool = Rules.is_test(m.cur().rules)
	for b in avail:
		if test:
			var rested: float = 1.0 / (1.0 + float(m.cur().wc[b.i].balls) / (8.0 * float(Rules.bpo(m.cur().rules))))
			w.append(maxf(1.0, Pl.bowl_ovr(b.p) - 30.0) * rested)
		else:
			w.append(maxf(1.0, Pl.bowl_ovr(b.p) - 30.0) * (1.0 + b.left / 12.0))
	return avail[Resolver.sample_weights(w, rng)].i
