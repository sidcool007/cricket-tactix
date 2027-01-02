class_name Resolver
extends RefCounted
## Pure delivery resolution. Given a context dictionary and an RNG it returns a structured result.
## It never touches UI, animation or persistence. See docs/MATCH_ENGINE.md for the pipeline.

const INTENTS := [1, 2, 3, 4, 6]

# Base outcome weights per batting intent (neutral skills, neutral conditions).
const BASE := {
	1: {"dot": .31, "1": .53, "2": .08, "3": .01, "4": .04, "6": .005, "W": .018, "RO": .004},
	2: {"dot": .26, "1": .21, "2": .36, "3": .04, "4": .06, "6": .015, "W": .030, "RO": .013},
	3: {"dot": .29, "1": .11, "2": .17, "3": .23, "4": .09, "6": .018, "W": .036, "RO": .020},
	4: {"dot": .27, "1": .16, "2": .09, "3": .02, "4": .31, "6": .060, "W": .052, "RO": .004},
	6: {"dot": .29, "1": .07, "2": .04, "3": .01, "4": .15, "6": .305, "W": .100, "RO": .000},
}

# Which skills drive each intent.
const INTENT_SKILL := {
	1: {"technique": .30, "timing": .25, "placement": .25, "running": .20},
	2: {"timing": .25, "placement": .25, "running": .35, "technique": .15},
	3: {"timing": .30, "placement": .40, "running": .15, "power": .15},
	4: {"timing": .35, "power": .30, "placement": .25, "technique": .10},
	6: {"power": .45, "timing": .30, "placement": .15, "technique": .10},
}

# Delivery properties: wk = wicket-taking multiplier, dot = dot multiplier, risk = execution difficulty.
const DEL := {
	"good": {"pace": true, "wk": 1.0, "dot": 1.05, "risk": .10},
	"full": {"pace": true, "wk": 1.08, "dot": .88, "risk": .18},
	"yorker": {"pace": true, "wk": 1.30, "dot": 1.25, "risk": .50},
	"short": {"pace": true, "wk": 1.10, "dot": 1.0, "risk": .20},
	"bouncer": {"pace": true, "wk": 1.22, "dot": 1.18, "risk": .32},
	"slower": {"pace": true, "wk": 1.22, "dot": 1.08, "risk": .30},
	"stock": {"pace": false, "wk": 1.0, "dot": 1.05, "risk": .08},
	"topspinner": {"pace": false, "wk": 1.12, "dot": 1.0, "risk": .16},
	"googly": {"pace": false, "wk": 1.30, "dot": 1.05, "risk": .36},
	"flipper": {"pace": false, "wk": 1.28, "dot": 1.18, "risk": .40},
	"slider": {"pace": false, "wk": 1.10, "dot": 1.10, "risk": .20},
	"arm_ball": {"pace": false, "wk": 1.18, "dot": 1.08, "risk": .24},
}

# Batter-favour by (intent, delivery). Positive helps the batter: more runs, fewer wickets.
const FIT := {
	1: {"good": 0.0, "full": .10, "yorker": -.08, "short": .10, "bouncer": -.10, "slower": 0.0, "stock": .05, "topspinner": 0.0, "googly": -.10, "flipper": -.10, "slider": 0.0, "arm_ball": -.05},
	2: {"good": 0.0, "full": .10, "yorker": -.15, "short": .10, "bouncer": -.10, "slower": -.05, "stock": .05, "topspinner": 0.0, "googly": -.10, "flipper": -.15, "slider": 0.0, "arm_ball": -.05},
	3: {"good": -.05, "full": .15, "yorker": -.20, "short": .10, "bouncer": -.15, "slower": -.10, "stock": .05, "topspinner": 0.0, "googly": -.15, "flipper": -.15, "slider": -.05, "arm_ball": -.10},
	4: {"good": -.12, "full": .25, "yorker": -.28, "short": .05, "bouncer": -.25, "slower": -.15, "stock": .05, "topspinner": -.05, "googly": -.20, "flipper": -.25, "slider": -.10, "arm_ball": -.15},
	6: {"good": -.22, "full": .15, "yorker": -.38, "short": .18, "bouncer": -.18, "slower": -.25, "stock": .14, "topspinner": 0.0, "googly": -.25, "flipper": -.30, "slider": -.15, "arm_ball": -.20},
}

# Where the ball goes, by intent (sector order: straight, midwicket, square leg, fine leg, behind, third man, point, cover).
const SECTOR_BASE := {
	1: [.14, .16, .14, .10, .04, .12, .14, .16],
	2: [.12, .16, .14, .08, .04, .14, .16, .16],
	3: [.12, .15, .14, .09, .04, .13, .16, .17],
	4: [.21, .17, .09, .03, .02, .05, .15, .28],
	6: [.30, .27, .11, .02, .01, .02, .05, .22],
}


# ---------------------------------------------------------------------------------------------
static func bat_eff(c: Dictionary) -> float:
	var p: Dictionary = c.batter
	var a: Dictionary = p.a
	var w: Dictionary = INTENT_SKILL[c.intent]
	var s := 0.0
	for k in w:
		s += a[k] * w[k]
	var vs: float
	match c.dtype:
		"short", "bouncer": vs = a.vs_short
		"yorker": vs = a.vs_yorker
		"slower": vs = (a.vs_pace + a.timing) * 0.5
		_: vs = a.vs_pace if DEL[c.dtype].pace else a.vs_spin
	s = 0.65 * s + 0.35 * vs
	var settled := minf(float(c.bat_balls), 18.0) / 18.0
	s += c.bat_form + settled * CAL.settle + c.bat_conf
	var pr: float = c.pressure
	s -= pr * 13.0
	var fr: float = float(c.get("frac", float(c.over) / 20.0))
	s += clampf((fr - 0.5) / 0.5, 0.0, 1.0) * 3.0  # softer ball, set batters
	s += clampf((fr - 0.75) / 0.25, 0.0, 1.0) * CAL.death  # death overs: freer hitting, tired attack
	if c.intent >= 2 and c.get("non"):
		s += (c.non.a.running - 60.0) * 0.04  # a quick partner helps
	return s

static func bow_eff(c: Dictionary) -> float:
	var b: Dictionary = c.bowler
	var a: Dictionary = b.a
	var v: Dictionary = c.venue
	var d: Dictionary = DEL[c.dtype]
	var s: float
	if d.pace:
		var new_ball := clampf(1.15 - float(c.get("frac", float(c.over) / 20.0)) * 20.0 / 18.0, 0.35, 1.0)
		s = a.pace * .30 + a.accuracy * .28 + a.swing * clampf(v.swing * new_ball * 1.3, .3, 1.2) * .16 + a.control * .16 + a.variation * .10
		if c.dtype == "bouncer" or c.dtype == "short":
			s += (v.bounce - 1.0) * 22.0
		if c.dtype == "yorker":
			s = s * .7 + a.accuracy * .3
		if c.dtype == "slower":
			s = s * .65 + a.variation * .35
		if c.venue.get("dew", false) and c.inn_no == 1:
			s -= 2.5  # wet ball: harder to grip
	else:
		var turn: float = v.turn * (1.0 + float(c.wear) * 0.45)
		s = a.spin * turn * .34 + a.accuracy * .28 + a.control * .14 + a.variation * .24
		if c.dtype != "stock":
			s = s * .75 + a.variation * .25
		if c.venue.get("dew", false) and c.inn_no == 1:
			s -= 4.0
	s -= c.bowl_fat
	s += c.bowl_morale
	match c.tactic:
		"control": s += 1.5
		"attack": s -= 1.0
	return s

static func sector_weights(c: Dictionary) -> Array:
	var w: Array = SECTOR_BASE[c.intent].duplicate()
	match c.line:
		"leg":
			for k in [1, 2, 3]: w[k] *= 1.7
			for k in [5, 6, 7]: w[k] *= .55
		"off":
			for k in [5, 6, 7]: w[k] *= 1.55
			for k in [1, 2, 3]: w[k] *= .65
		_:
			w[0] *= 1.4; w[1] *= 1.15; w[7] *= 1.1
	match c.dtype:
		"short", "bouncer":
			w[1] *= 1.5; w[2] *= 1.6; w[5] *= 1.3; w[4] *= 2.0
		"yorker":
			w[0] *= 1.5; w[3] *= 1.3; w[5] *= 1.2
		"full":
			w[0] *= 1.3; w[7] *= 1.3; w[1] *= 1.1
	# placement skill steers the ball toward the gaps in the field
	var pl: float = float(c.batter.a.placement) / 100.0
	var cover: Array = c.cov
	var tot := 0.0
	for k in 8:
		var cv: Array = cover[k]
		var guard: float = cv[0] * .5 + cv[1] * .8 + cv[2] * .9 + cv[3] * 1.0
		w[k] *= exp(pl * 1.3 * (0.6 - minf(guard, 1.4)))
		tot += w[k]
	for k in 8:
		w[k] /= tot
	return w

# Calibration knobs (see docs/CALIBRATION.md). offset recentres skill edge so equal teams are neutral.
static var CAL := {"offset": 50, "skill": 0.3, "close": 2.2, "b4": 0.84, "b6": 0.85, "w": 0.55, "fit": 0.5, "death": 32.0, "tail": 45.0, "mid": -0.28,
	# the batter's momentum and settling in (K-09 knobs: the cap was 7 and settling in 5, which let set batters run away with hundreds about twice as often as cricket does; retuned to 4 and 3, see docs/qa/STATISTICS_CREDIBILITY.md): a boundary, a scoring shot and a dot move his confidence; it is capped; settling in is worth "settle" over his first 18 balls
	"conf_b": 1.6, "conf_r": 0.5, "conf_d": 0.3, "conf_cap": 4.0, "settle": 3.0}
static var _neutral_cache: Dictionary = {}

static func _fm(cv: Array, fq: float, intent: int) -> Array:
	var close: float = cv[0]
	var ring: float = cv[1]
	var mid: float = cv[2]
	var deep: float = cv[3]
	var gap := 1.3 if (deep + mid < 0.18 and ring < 0.35) else 1.0
	return [gap / (1.0 + (.85 * deep + .35 * mid) * fq), 1.0 / (1.0 + .22 * deep), 1.0 / (1.0 + .38 * ring * fq),
		gap / (1.0 + (.5 * ring + .35 * mid) * fq), gap / (1.0 + (.4 * ring + .5 * mid) * fq), 1.0 + .28 * ring,
		(1.0 + CAL.close * close) * ((1.0 + .5 * deep) if intent >= 4 else 1.0)]

static func _neutral(intent: int) -> Array:
	## Field effects are expressed relative to an average (balanced) field so base tables stay neutral.
	if not _neutral_cache.has(intent):
		var cov := Field.coverage(Field.positions("balanced", false, Rules.t20()))
		var acc := [0.0, 0.0, 0.0, 0.0]
		for k in 8:
			for j in 4:
				acc[j] += cov[k][j] / 8.0
		_neutral_cache[intent] = _fm(acc, 1.0, intent)
	return _neutral_cache[intent]

static func dist(c: Dictionary, sector: int, eq: float = 0.0, raw_edge: float = INF) -> Dictionary:
	## raw_edge (optional) is bat_eff - bow_eff when the caller has already worked it out; it does not depend on sector or execution.
	var b: Dictionary = BASE[c.intent]
	var d: Dictionary = DEL[c.dtype]
	var raw: float = raw_edge if raw_edge != INF else bat_eff(c) - bow_eff(c)
	var gap: float = (raw - CAL.offset) / 50.0 * CAL.skill
	var off_mid: float = gap - CAL.mid          # CAL.mid is the gap of two equal players; ordinary pairings barely move, big mismatches count for more
	var gap_w: float = gap + CAL.tail * off_mid * off_mid * off_mid     # only wickets and dots feel the extra weight of a big mismatch; run-scoring keeps its calibrated slope
	var edge: float = gap + float(FIT[c.intent][c.dtype]) * CAL.fit - eq * 1.2
	# Decision-driven effects are applied outside the skill compression so tactics keep their full weight:
	# a bowler repeating a delivery (rep_pen) helps the batter, a batter repeating an intent (read_pen) helps the bowler.
	edge += (c.rep_pen - float(c.get("read_pen", 0.0))) / 50.0
	match c.line:
		"off": if c.intent >= 4: edge -= .05
		"leg": edge += .06
		"stumps": if c.intent <= 2: edge -= .02
	match c.tactic:
		"attack": edge -= 0.0
	edge = clampf(edge, -1.0, 1.0)
	var edge_w: float = clampf(edge + (gap_w - gap), -1.0, 1.0)     # same edge plus the mismatch weight
	var cv: Array = c.cov[sector]
	var fq: float = c.fq  # team fielding quality factor ~1.0
	var fm := _fm(cv, fq, c.intent)
	var nm := _neutral(c.intent)
	var mb := exp(1.55 * edge)
	var ms := exp(1.85 * edge)
	var mr := exp(0.45 * edge)
	var md: float = exp(-1.0 * edge_w) * d.dot * fm[5] / nm[5]
	var mw: float = exp(-1.65 * edge_w) * d.wk
	var m4: float = mb * fm[0] / nm[0] * c.venue.outfield * CAL.b4
	var m6: float = ms * fm[1] / nm[1] / float(c.venue.size) * CAL.b6
	var m1: float = mr * fm[2] / nm[2]
	var m2: float = mr * fm[3] / nm[3]
	var m3: float = mr * fm[4] / nm[4]
	var ro: float = b.RO * (1.0 + .5 * cv[1]) * clampf(1.35 - float(c.batter.a.running) / 100.0 + (1.0 - fq) * .2, .5, 1.6)
	var wk: float = b.W * mw * fm[6] / nm[6] * CAL.w
	var pr: float = c.pressure
	wk *= 1.0 + pr * .9 * (1.0 - float(c.batter.a.temperament) / 170.0)
	if c.dtype == "short" or c.dtype == "bouncer":
		wk *= 1.0 + .1 * (c.venue.bounce - 1.0) * 3.0
	if c.rep_n >= 2:
		wk *= pow(0.92, c.rep_n - 1)
	if c.free_hit:
		wk = 0.0
	var out := {
		"dot": b.dot * md, "1": b["1"] * m1, "2": b["2"] * m2, "3": b["3"] * m3,
		"4": b["4"] * m4, "6": b["6"] * m6, "W": wk, "RO": ro,
	}
	var tp: Dictionary = c.get("tempo", {})            # the format's own tempo (ODI and Test bat longer and score slower per ball)
	if not tp.is_empty():
		out["dot"] *= float(tp.dot)
		out["1"] *= float(tp.run)
		out["2"] *= float(tp.run)
		out["3"] *= float(tp.run)
		out["4"] *= float(tp.b4)
		out["6"] *= float(tp.b6)
		out["W"] *= float(tp.w)
		out["RO"] *= float(tp.w)
	return out

static func exec_spread(c: Dictionary) -> float:
	var a: Dictionary = c.bowler.a
	var d: Dictionary = DEL[c.dtype]
	var sp: float = (.20 + d.risk * .24) * (1.3 - float(a.accuracy) / 190.0 - float(a.control) / 400.0)
	match c.tactic:
		"attack": sp *= 1.18
		"control": sp *= .82
	sp *= c.exec_mult
	return sp

static func sample_weights(w: Array, rng: RandomNumberGenerator) -> int:
	var t := 0.0
	for x in w:
		t += x
	var r := rng.randf() * t
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			return i
	return w.size() - 1

static func probs(c: Dictionary) -> Dictionary:
	## Normalised outcome probabilities averaged over the likeliest sectors (used by AI and hints).
	var sw := sector_weights(c)
	var order := [0, 1, 2, 3, 4, 5, 6, 7]
	order.sort_custom(func(x, y): return sw[x] > sw[y])
	var out := {"dot": 0.0, "1": 0.0, "2": 0.0, "3": 0.0, "4": 0.0, "6": 0.0, "W": 0.0}
	var tw := 0.0
	for j in 3:
		var k: int = order[j]
		var d := dist(c, k)
		var t := 0.0
		for key in d:
			t += d[key]
		for key in out:
			out[key] += sw[k] * d[key] / t
		out["W"] += sw[k] * d["RO"] / t
		tw += sw[k]
	for key in out:
		out[key] /= tw
	return out

const _GH_X := [-2.856970, -1.355626, 0.0, 1.355626, 2.856970]       # 5-point Gauss-Hermite nodes and weights for a normal variable
const _GH_W := [0.01125741, 0.2220760, 0.5333333, 0.2220760, 0.01125741]
const _GH3_X := [-1.732051, 0.0, 1.732051]                      # 3-point version: about 40% cheaper, used where a rounded figure is enough
const _GH3_W := [0.1666667, 0.6666667, 0.1666667]

static func expected(c: Dictionary, fast: bool = false) -> Dictionary:
	## The chances that resolve() really produces for this context: every fielding sector weighted as in play, and the batter's execution
	## (a normal spread, the same one resolve() draws from) integrated out. Wides are excluded. Pure arithmetic, no random numbers.
	## Keys: dot (no runs off the bat, including byes), 1, 2, 3, 4, 6, W (any dismissal, run-outs included). Sums to 1.
	var sw := sector_weights(c)
	var tw := 0.0
	for w in sw:
		tw += float(w)
	var spread := exec_spread(c)
	var raw_edge: float = bat_eff(c) - bow_eff(c)
	var out := {"dot": 0.0, "1": 0.0, "2": 0.0, "3": 0.0, "4": 0.0, "6": 0.0, "W": 0.0}
	for k in 8:
		var sk: float = float(sw[k]) / tw
		var nodes: Array = _GH3_X if fast else _GH_X
		var wts: Array = _GH3_W if fast else _GH_W
		for g in nodes.size():
			var d := dist(c, k, float(nodes[g]) * spread, raw_edge)
			var t := 0.0
			for key in d:
				t += float(d[key])
			var wt: float = sk * float(wts[g]) / t
			for key in ["dot", "1", "2", "3", "4", "6"]:
				out[key] += wt * float(d[key])
			out["W"] += wt * (float(d["W"]) + float(d["RO"]))
	return out

# ---------------------------------------------------------------------------------------------
static func resolve(c: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var r := {"extra": "", "extra_runs": 0, "bat_runs": 0, "bye": 0, "legbye": 0, "overthrow": 0, "wicket": {}, "boundary": 0,
		"sector": 0, "angle": 0.0, "dist": 0.1, "quality": "", "legal": true}
	var spread := exec_spread(c)
	var eq := rng.randfn(0.0, spread)
	if eq < -spread * 1.0 and eq < -.2:
		r.quality = "loose"
	elif eq > spread * 1.0 and eq > .2:
		r.quality = "peach"
	# extras: wide / no-ball
	var pl: float = {"leg": 1.3, "off": 1.0, "stumps": .55}[c.line]
	var pw := (.020 + spread * .14) * pl
	if c.dtype == "bouncer": pw *= 1.7
	if c.dtype == "yorker": pw *= 1.2
	pw = minf(pw, .13)
	var pn := .004 + (spread * .02 if DEL[c.dtype].pace else .002) + (.012 if r.quality == "loose" and c.dtype == "yorker" else 0.0)
	if rng.randf() < pw:
		r.extra = "wide"
		r.legal = false
		if rng.randf() < .07:
			r.extra_runs = [1, 1, 2, 4][rng.randi() % 4]
		r.dist = 0.05
		return r
	var noball := rng.randf() < pn
	if noball:
		r.extra = "noball"
		r.legal = false
	var cc: Dictionary = c.duplicate()
	if noball or c.free_hit:
		cc.free_hit = true
	var sw := sector_weights(cc)
	var sector := sample_weights(sw, rng)
	r.sector = sector
	var d := dist(cc, sector, eq)
	var keys := ["dot", "1", "2", "3", "4", "6", "W", "RO"]
	var w: Array = []
	for k in keys:
		w.append(d[k])
	var o: String = keys[sample_weights(w, rng)]
	r.angle = Field.SECTOR_CENTERS[sector] + rng.randf_range(-22.0, 22.0)
	match o:
		"dot":
			if rng.randf() < .045 + (.025 if c.dtype in ["flipper", "arm_ball", "yorker"] else 0.0):
				if rng.randf() < .35:
					r.legbye = 1
				else:
					r.bye = 1
			r.dist = rng.randf_range(0.02, 0.18)
		"1", "2", "3":
			r.bat_runs = int(o)
			r.dist = {"1": .45, "2": .7, "3": .88}[o] + rng.randf_range(-.08, .08)
			if rng.randf() < .012 + c.fq_over * 0.01:
				r.overthrow = [1, 1, 2, 4][rng.randi() % 4]
		"4":
			r.bat_runs = 4
			r.boundary = 4
			r.dist = 1.0
		"6":
			r.bat_runs = 6
			r.boundary = 6
			r.dist = 1.2
		"W":
			r.wicket = _wicket(cc, sector, rng)
			r.dist = r.wicket.get("dist", 0.1)
			if r.wicket.has("angle"):
				r.angle = r.wicket.angle
		"RO":
			r.bat_runs = [0, 1, 1][rng.randi() % 3] if c.intent <= 1 else [0, 1, 1, 2][rng.randi() % 4]
			r.wicket = {"kind": "run_out", "bowler_credit": false, "who": "striker" if rng.randf() < .62 else "non", "runs": r.bat_runs}
			r.dist = rng.randf_range(.35, .75)
	return r

static func _wicket(c: Dictionary, sector: int, rng: RandomNumberGenerator) -> Dictionary:
	var w := {"bowled": .20, "caught": .50, "lbw": .12, "caught_behind": .08, "stumped": .01, "hit_wicket": .002}
	var spin: bool = not DEL[c.dtype].pace
	match c.dtype:
		"yorker": w.bowled = .44; w.lbw = .24; w.caught *= .4
		"full": w.bowled = .28; w.lbw = .14
		"short", "bouncer": w.bowled = .03; w.lbw = .01; w.caught = .78; w.caught_behind = .16
		"slower": w.bowled = .17; w.caught = .66
		"flipper", "arm_ball": w.bowled = .30; w.lbw = .26; w.caught *= .6
	if spin:
		w.caught_behind *= .5
		w.stumped = .07 if c.intent >= 3 else .03
	match c.line:
		"stumps": w.lbw *= 1.7; w.bowled *= 1.3; w.caught *= .8; w.caught_behind *= .4
		"off": w.caught_behind *= 1.8; w.caught *= 1.1; w.bowled *= .7; w.lbw *= .6
		"leg": w.lbw *= .8; w.stumped *= .5; w.caught_behind *= .5
	if sector == 4 or sector == 5:
		w.caught_behind *= 3.0
	if c.intent >= 4:
		w.lbw *= .6
	var keys: Array = w.keys()
	var ws: Array = []
	for k in keys:
		ws.append(w[k])
	var kind: String = keys[sample_weights(ws, rng)]
	var res := {"kind": kind, "bowler_credit": true}
	match kind:
		"caught":
			var pos: Array = c.pos
			var fw: Array = []
			var ang: float = Field.SECTOR_CENTERS[sector] + rng.randf_range(-20.0, 20.0)
			for p in pos:
				var prox := maxf(0.04, 1.0 - Field.angdiff(p[1], ang) / 70.0)
				var kl := Field.klass(p[2])
				var kw: float = [1.0, .5, .8, 1.0][kl] if c.intent <= 3 else [.5, .3, 1.2, 3.0][kl]
				if spin and kl == 0: kw *= 1.4
				fw.append(prox * kw)
			var fi := sample_weights(fw, rng)
			res["pos_i"] = fi
			res["angle"] = pos[fi][1]
			res["dist"] = pos[fi][2]
		"caught_behind":
			res["keeper"] = true
			res["angle"] = 180.0
			res["dist"] = 0.1
		"stumped":
			res["keeper"] = true
			res["dist"] = 0.0
			res["angle"] = 180.0
		"bowled", "lbw", "hit_wicket":
			res["dist"] = 0.0
	return res
