class_name Coach
extends RefCounted
## The assistant coach. The captain (the person) decides who bowls, the plan and the field when they want to; the assistant coach plays the
## ball-by-ball decisions inside that plan, sets the field when asked to, and advises. It never changes the rules: every choice it makes goes through
## the same play_ball checks as a person's, and it reads only what the captain can read (the odds panels, the score, the field, the conditions).
##
## Batting stances: auto (from the situation), defend, balanced, attack.
## Bowling plan: plan (auto, control, none, attack), line (auto, off, stumps, leg), type (auto or a delivery id the bowler can bowl).

const STANCES := ["auto", "defend", "balanced", "attack"]
const PLANS := ["auto", "control", "none", "attack"]
const LINES := ["auto", "off", "stumps", "leg"]

# ----------------------------------------------------------------------------------------------- reading the situation
static func _pace(m: CricketMatch) -> Dictionary:
	## Runs needed per ball (0 when not chasing), balls left, wickets down, phase flags.
	var inn := m.cur()
	var B: int = Rules.bpo(inn.rules)
	var left: int = int(inn.rules.overs) * B - int(inn.balls)
	var need := 0.0
	if int(inn.target) > 0:
		need = maxf(float(int(inn.target) - int(inn.runs)), 0.0) / maxf(float(left), 1.0)
	return {"left": left, "need": need, "wk": int(inn.wkts), "pp": m.in_powerplay(inn), "death": left <= Rules.death_overs(inn.rules) * B and Rules.death_overs(inn.rules) > 0, "bpo": B, "chasing": int(inn.target) > 0,
		"free_hit": bool(inn.free_hit)}

# ----------------------------------------------------------------------------------------------- batting
static func wicket_cost(m: CricketMatch, stance: String) -> float:
	## How many runs a wicket is worth to the side batting, for this stance. The only place the batting plans differ.
	var p := _pace(m)
	var cost := 7.0 + 5.0 * float(10 - int(p.wk)) / 10.0              # early wickets cost more
	if p.pp:
		cost *= 0.85
	if p.chasing and p.need > 1.6:
		cost = 3.5                                                  # a steep chase cannot be won by caution
	elif p.chasing and p.need < 0.9:
		cost *= 1.3                                                 # an easy chase: do not throw it away
	elif p.death and not p.chasing:
		cost = minf(cost, 5.5)
	match stance:
		"defend":
			return cost * 1.9
		"balanced":
			return cost * 1.15
		"attack":
			return minf(cost * 0.5, 3.5)
	return cost

static func bat_intent(m: CricketMatch, stance: String = "auto") -> int:
	var odds := m.intent_odds()
	if odds.is_empty():
		return 1
	var p := _pace(m)
	var wk := wicket_cost(m, stance)
	var dotpen := 0.25
	if stance == "attack":
		dotpen = 0.9
	elif stance == "defend":
		dotpen = 0.0
	elif p.chasing and p.need > 1.2:
		dotpen = 0.8
	var best := 1
	var bv := -999.0
	for k in odds:
		var o: Dictionary = odds[k]
		var it := int(k)
		var v: float = float(o.rpb) - wk * float(o.W) - dotpen * float(o.dot)
		if stance == "defend" and it >= 4 and not (p.chasing and p.need > 2.2):
			v -= 0.6                                                # a defensive batter does not go for the big shot unless forced
		if p.free_hit:
			v = float(o.rpb) + 0.4 * float(o["4"] + o["6"])         # a free hit: the only danger is a run-out
		if v > bv:
			bv = v
			best = it
	return best

# ----------------------------------------------------------------------------------------------- bowling
static func auto_plan(m: CricketMatch) -> String:
	var p := _pace(m)
	if p.free_hit:
		return "control"
	if p.chasing:
		if p.need >= 2.0:
			return "control"                  # the batting side must take risks: keep it tight and let the wickets come
		if p.need <= 1.1 and not p.death:
			return "attack"                   # they are cruising: only wickets change the match
		return "none"
	if p.pp:
		return "attack"
	if p.death:
		return "control"
	return "none"

static func _wicket_value(plan: String, free_hit: bool) -> float:
	if free_hit:
		return 0.0
	return {"attack": 11.0, "none": 8.0, "control": 5.0}.get(plan, 8.0)

static func bowl_delivery(m: CricketMatch, strat: Dictionary = {}) -> Dictionary:
	var inn := m.cur()
	var plan := String(strat.get("plan", "auto"))
	if plan == "auto" or not PLANS.has(plan):
		plan = auto_plan(m)
	var line := String(strat.get("line", "auto"))
	var lines: Array = ["off", "stumps", "leg"] if (line == "auto" or not LINES.has(line)) else [line]
	var want := String(strat.get("type", "auto"))
	var wv := _wicket_value(plan, bool(inn.free_hit))
	var best_t := ""
	var best_l := "stumps"
	var bv := -999.0
	var any_pref := false
	if want != "auto":
		for d in m.deliveries(inn.bowler):
			if d.ok and String(d.type) == want:
				any_pref = true
	for ln in lines:
		for o in m.delivery_odds(String(ln), plan):
			if not bool(o.ok):
				continue
			if any_pref and String(o.type) != want:
				continue
			var v: float = wv * float(o.W) - float(o.rpb)
			if v > bv:
				bv = v
				best_t = String(o.type)
				best_l = String(ln)
	if best_t == "":                                                   # nothing legal was scored (should not happen): first legal delivery
		for d in m.deliveries(inn.bowler):
			if d.ok:
				best_t = String(d.type)
				break
	return {"type": best_t, "line": best_l, "tactic": plan}

static func pick_bowler(m: CricketMatch) -> int:
	## The coach's recommendation for the next over: the best matchup against the batter on strike, spending the quota sensibly
	## (the strongest bowlers keep overs for the death).
	var inn := m.cur()
	var p := _pace(m)
	var over: int = int(inn.balls) / Rules.bpo(inn.rules)
	var total: int = int(inn.rules.overs)
	var best := -1
	var bs := -999.0
	for b in m.available_bowlers():
		if not bool(b.ok):
			continue
		var mu: Dictionary = m.bowler_matchup(int(b.i))
		if mu.is_empty():
			continue
		var s: float = 9.0 * float(mu.W) - float(mu.rpb)
		var left_ov: int = int(b.left) / Rules.bpo(inn.rules)
		if not p.death and left_ov <= 2 and Pl.bowl_ovr(b.p) >= 72 and over < total - 6:
			s -= 0.12                                                  # keep the best bowlers' last overs for the end
		if p.death:
			s += 0.004 * float(Pl.bowl_ovr(b.p))
		if s > bs:
			bs = s
			best = int(b.i)
	return best

static func field_for(m: CricketMatch, bowler_i: int = -1) -> String:
	## The coach's field for the bowler now bowling (or about to bowl), from the situation. Always a legal preset; powerplay limits are applied by the engine.
	var inn := m.cur()
	var bw := m.bowler_p(maxi(int(inn.bowler) if bowler_i < 0 else bowler_i, 0))
	var over: int = int(inn.balls) / Rules.bpo(inn.rules)
	var p := _pace(m)
	var base := Field.suggest_for(bw, over, inn.rules)
	if p.chasing:
		if p.need >= 2.2 and p.left <= 30:
			return "death"
		if p.need >= 2.4:
			return "boundary"
		if p.need <= 1.0 and not p.pp and not p.death:
			return "spin_attack" if Pl.is_spin(bw) else "attacking"
		return base
	if int(inn.wkts) >= 7 and not p.death:
		return "spin_attack" if Pl.is_spin(bw) else "attacking"
	return base

# ----------------------------------------------------------------------------------------------- advice (the coach only advises the captain)
static func advice(m: CricketMatch, mine_batting: bool) -> Dictionary:
	## {"text": one line for the captain, "field": preset id to offer (bowling only), "bowler": -1}
	var inn := m.cur()
	var p := _pace(m)
	if mine_batting:
		var info := m.info()
		if p.free_hit:
			return {"text": "Free hit: go for it, only a run-out can get you.", "field": ""}
		if p.chasing:
			if p.need >= 2.0:
				return {"text": "Needing %d off %d: the coach is backing the big shots." % [int(info.need), int(info.left)], "field": ""}
			if p.need <= 0.9:
				return {"text": "Well ahead of the rate: the coach is rotating the strike and protecting wickets.", "field": ""}
		if p.pp:
			return {"text": "Powerplay: the fielders are up. The coach is looking for boundaries.", "field": ""}
		if p.death:
			return {"text": "Final overs: every ball counts. The coach is pushing the rate.", "field": ""}
		return {"text": "Building the innings. The coach is picking shots from the odds.", "field": ""}
	var rec := field_for(m)
	var cur_f := String(inn.field)
	var out := {"text": "", "field": ""}
	if cur_f != "custom" and rec != cur_f and int(inn.bowler) >= 0 and not bool(inn.field_stale):
		out.text = "Coach advises the %s field now." % String(Field.PRESETS[rec].name).to_upper()
		out.field = rec
	elif p.free_hit:
		out.text = "Free hit: the coach is keeping it tight, a run-out is the only wicket."
	elif p.chasing and p.need >= 2.0:
		out.text = "They need %.1f a ball: the coach is bowling to contain." % (p.need * 1.0)
	elif p.pp:
		out.text = "Powerplay: the coach is attacking with the new ball."
	else:
		out.text = "The coach is choosing deliveries inside your plan."
	return out
