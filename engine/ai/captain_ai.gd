extends RefCounted
## Captain AI: expected-value decisions from public information. No network, no API, no
## learning at runtime, so it is free, offline and deterministic.
##
## How it decides: for each option it asks the game model for the probabilities of each
## ball outcome (dot, 1, 2, 3, 4, 6, wicket), then values the resulting state with a
## "runs still to come" table (data/ai/resource_v1.json): batting first it maximises the
## expected final total, chasing it maximises the chance of reaching the target.
## That makes wickets worth more early and less late, and boundaries worth more when the
## required rate climbs, so the right call genuinely changes with the situation.
##
## Fairness rules (enforced by tests):
##  - decides only from Engine.view() (public information); never reads RNG state or
##    hidden batter confidence;
##  - the batter picks an intent seeing the field but not the delivery; the bowler picks
##    the delivery without knowing the intent (it only models what the batter is likely to do);
##  - difficulty changes decision quality only (noise and lapses), never outcomes.
## Uses its own RNG stream so engine randomness is unaffected. The AI knows the game's
## published model, like a chess engine knows the rules; that is not match state.
## The same code runs the opposition, Stance mode (the player picks the stance) and Sim.

const Rng = preload("res://engine/core/rng.gd")
const Data = preload("res://engine/core/data.gd")
const Resolver = preload("res://engine/resolve/resolver.gd")

const INTENTS := [1, 2, 3, 4, 6]
const RUNS := [0, 1, 2, 3, 4, 6, 0]
const DIFFICULTY := {
	"easy": {"noise": 2.5, "lapse": 0.25, "temp": 0.8},
	"normal": {"noise": 0.8, "lapse": 0.08, "temp": 0.30},
	"hard": {"noise": 0.08, "lapse": 0.01, "temp": 0.12},
}
## Stance scales how costly a wicket is: attack accepts risk, defend protects wickets.
const BAT_WICKET_SCALE := {"attack": 0.55, "balanced": 1.0, "defend": 1.7}
const BOWL_WICKET_SCALE := {"attack": 1.5, "balanced": 1.0, "defend": 0.6}

var rng
var difficulty: String
var stance: String
var model: Dictionary
var res: Dictionary


func _init(seed_v: int, difficulty_: String = "normal", stance_: String = "balanced") -> void:
	rng = Rng.new(seed_v, 91)
	difficulty = difficulty_
	stance = stance_
	assert(DIFFICULTY.has(difficulty) and BAT_WICKET_SCALE.has(stance))
	model = Data.model()
	res = Data.resource()


func set_stance(s: String) -> void:
	assert(BAT_WICKET_SCALE.has(s))
	stance = s


func _noise_scale() -> float:
	return float(DIFFICULTY[difficulty].noise)


func _lapse() -> bool:
	return rng.chance(float(DIFFICULTY[difficulty].lapse))


func _jitter() -> float:
	return float(rng.rand_int(2001) - 1000) / 1000.0


# ---------- toss ----------

func toss_choice(v: Dictionary) -> String:
	var c: Dictionary = v.cond
	if float(c.dew) >= 0.5:
		return "field"
	if float(c.turn) >= 0.6:
		return "bat"
	return "field"


# ---------- value of a state ----------

## Interpolated runs-still-to-come ("R") or its spread ("S") for `balls` left and `w` wickets lost.
func _resource(balls: int, w: int, key: String) -> float:
	if w >= 10 or balls <= 0:
		return 0.0
	var o: float = float(balls) / 6.0
	var lo: int = int(floor(o))
	var hi: int = mini(20, lo + 1)
	var f: float = o - float(lo)
	var t: Array = res[key]
	return float(t[lo][w]) * (1.0 - f) + float(t[hi][w]) * f


## Value to the BATTING side of a state (higher is better for the batters).
## wscale scales the cost of the wicket just lost (stance).
func _value(v: Dictionary, runs: int, w_before: int, w_after: int, balls: int, wscale: float) -> float:
	var r_keep: float = _resource(balls, w_before, "R")
	var r_lost: float = _resource(balls, w_after, "R")
	var future: float = r_keep + (r_lost - r_keep) * wscale
	if v.innings == 0:
		return float(runs) + future
	var need: float = float(v.target) - float(runs)
	if need <= 0.0:
		return 1.0
	if balls <= 0 or w_after >= 10:
		return 0.0
	var sd: float = maxf(3.0, _resource(balls, w_after, "S"))
	var z: float = (future - need) / sd
	return 1.0 / (1.0 + exp(-1.7 * z))


# ---------- context for the model ----------

var _field_cache := {}


## Fielding-side facts that never change during a match (no substitutes in v1), cached per team.
func _fielding_side(v: Dictionary) -> Dictionary:
	var team: int = v.bowl_team
	if _field_cache.has(team):
		return _field_cache[team]
	var fielders: Array = []
	var keeper := ""
	var ground := 0.0
	var throwing := 0.0
	for id in v.xi_bowl:
		var p: Dictionary = v.players[id]
		fielders.append(p)
		ground += float(p.fielding.ground)
		throwing += float(p.fielding.throwing)
		if p.keeper:
			keeper = id
	var out := {"fielders": fielders, "keeper": keeper,
		"avg": {"ground": ground / fielders.size(), "throwing": throwing / fielders.size()}}
	_field_cache[team] = out
	return out


func _ctx(v: Dictionary, delivery: String, intent: int, field: String, line: String, mode: String) -> Dictionary:
	var side := _fielding_side(v)
	var same := 0
	for r in v.bowler_recent:
		if r.delivery == delivery:
			same += 1
	return {"bowler": v.players[v.bowler], "striker": v.players[v.striker], "delivery": delivery,
		"intent": intent, "field": field, "line": line, "mode": mode, "free_hit": v.free_hit,
		"fielders": side.fielders, "keeper_id": side.keeper, "cond": v.cond, "phase": v.phase,
		"bstate": {"balls": v.striker_balls, "conf": 50},   # true confidence is hidden: assume neutral
		"spell_balls": int(v.bowler_balls.get(v.bowler, 0)), "pressure": v.pressure,
		"predict": float(same) / float(model.player_model.predictability_window),
		"field_avg": side.avg}


## Expected batting-side value of one (delivery, intent, field, line, mode) combination.
func _eval(v: Dictionary, delivery: String, intent: int, field: String, line: String, mode: String, wscale: float) -> float:
	var p: Array = Resolver.expected_probs(model, _ctx(v, delivery, intent, field, line, mode))
	var bl: int = int(v.balls_left) - 1
	var wk: int = int(v.wkts)
	var total := 0.0
	for k in 7:
		if float(p[k]) <= 0.0:
			continue
		var wa: int = wk + (1 if k == 6 else 0)
		total += float(p[k]) * _value(v, int(v.runs) + RUNS[k], wk, wa, bl, wscale)
	return total


# ---------- batting: intent (sees the field, not the delivery) ----------

func choose_intent(v: Dictionary, field: String) -> int:
	var eus := _intent_values(v, field, float(BAT_WICKET_SCALE[stance]))
	var lo := 1e18
	var hi := -1e18
	for x in eus:
		lo = minf(lo, x)
		hi = maxf(hi, x)
	# Softmax choice: clear differences are respected, near-ties are mixed (less predictable).
	var tau: float = maxf((hi - lo) * float(DIFFICULTY[difficulty].temp), 1e-9)
	var w: Array = []
	for x in eus:
		w.append(int(1000000.0 * exp((float(x) - hi) / tau)))
	var pick: int = rng.weighted_index(w)
	if _lapse():
		pick = rng.rand_int(5)
	return INTENTS[pick]


## Best intent by expected value, no randomness: used for the player's optional coach hint.
func recommend_intent(v: Dictionary, field: String) -> int:
	var eus := _intent_values(v, field, 1.0)
	var best := 0
	for i in 5:
		if eus[i] > eus[best]:
			best = i
	return INTENTS[best]


## Value of each intent to the batter, averaged over the deliveries the bowler could bowl.
func _intent_values(v: Dictionary, field: String, wscale: float) -> Array:
	var reps: Array = v.players[v.bowler].bowling.repertoire
	var out: Array = []
	for intent in INTENTS:
		var t := 0.0
		for d in reps:
			t += _eval(v, d, intent, field, "stump", "standard", wscale)
		out.append(t / float(reps.size()))
	return out


## Likelihood the opposing batter picks each intent (modelled, not observed).
func _intent_pi(v: Dictionary, field: String) -> Array:
	var eus := _intent_values(v, field, 1.0)
	var lo := 1e18
	var hi := -1e18
	for x in eus:
		lo = minf(lo, x)
		hi = maxf(hi, x)
	var tau: float = maxf((hi - lo) * 0.35, 1e-9)
	var w: Array = []
	var tot := 0.0
	for x in eus:
		var e := exp((float(x) - hi) / tau)
		w.append(e)
		tot += e
	for i in w.size():
		w[i] = float(w[i]) / tot
	return w


# ---------- bowling: bowler for the over ----------

func choose_bowler(v: Dictionary, legal: Array) -> String:
	var best: String = legal[0]
	var best_s := -1e9
	var ranked: Array = legal.duplicate()
	ranked.sort_custom(func(x, y): return _skill(v, x) > _skill(v, y))
	for id in legal:
		var sc := _bowler_score(v, id, ranked.find(id)) + _jitter() * _noise_scale() * 10.0
		if sc > best_s:
			best_s = sc
			best = id
	if _lapse():
		best = legal[rng.rand_int(legal.size())]
	return best


func _skill(v: Dictionary, id: String) -> float:
	var b: Dictionary = v.players[id].bowling
	return 0.5 * float(b.main) + 0.3 * float(b.accuracy) + 0.2 * float(b.control)


func _bowler_score(v: Dictionary, id: String, rank: int) -> float:
	var b: Dictionary = v.players[id].bowling
	var sc := _skill(v, id)
	var c: Dictionary = v.cond
	if b.style == "pace":
		sc += 14.0 * (float(c.swing) + float(c.seam)) * (1.0 if v.over < 4 else 0.4)
	else:
		sc += 16.0 * float(c.turn) + (6.0 if v.phase == "middle" else -6.0)
	if v.phase == "death":
		sc += 0.35 * float(b.accuracy) + 0.25 * float(b.variation) - 20.0
	var used: int = int(v.bowler_balls.get(id, 0))
	if v.phase == "middle" and rank < 2 and used >= 12:
		sc -= 9.0   # keep the best bowlers' overs for the death
	var st: Dictionary = v.bowler_stats.get(id, {"balls": 0, "runs": 0, "wkts": 0})
	if st.balls >= 6:
		var econ: float = float(st.runs) * 6.0 / float(st.balls)
		sc -= maxf(0.0, econ - 9.5) * 3.0
		sc += 3.0 * float(st.wkts)
	return sc


# ---------- bowling: delivery, line, mode, field (never sees the intent) ----------

func choose_ball(v: Dictionary) -> Dictionary:
	var bw: Dictionary = v.players[v.bowler]
	var reps: Array = bw.bowling.repertoire
	var wscale := float(BOWL_WICKET_SCALE[stance])
	var field0 := _default_field(v, bw)
	var pi: Array = _intent_pi(v, field0)

	# stage 1: delivery (stock plan: stump line, standard mode, default field)
	var d_best: String = _pick_min(reps, func(d): return _bowler_cost(v, pi, d, field0, "stump", "standard", wscale))
	# stage 2: mode and line for that delivery
	var combos: Array = []
	for m in ["control", "standard", "attack", "variation"]:
		for l in ["off", "stump", "leg"]:
			combos.append([l, m])
	var lm: Array = _pick_min(combos, func(c): return _bowler_cost(v, pi, d_best, field0, c[0], c[1], wscale))
	# stage 3: field for the whole plan
	var f_best: String = _pick_min(v.legal_fields, func(f): return _bowler_cost(v, pi, d_best, f, lm[0], lm[1], wscale))
	if _lapse():
		d_best = reps[rng.rand_int(reps.size())]
	return {"d": d_best, "l": lm[0], "m": lm[1], "f": f_best}


## Cost to the bowling side: the batting side's expected value, averaged over modelled intents.
func _bowler_cost(v: Dictionary, pi: Array, d: String, f: String, l: String, m: String, wscale: float) -> float:
	var t := 0.0
	for i in 5:
		if float(pi[i]) < 0.01:
			continue
		t += float(pi[i]) * _eval(v, d, INTENTS[i], f, l, m, wscale)
	return t


## Argmin of cost over options, with scale-free decision noise from the difficulty.
func _pick_min(options: Array, cost: Callable) -> Variant:
	var costs: Array = []
	var lo := 1e18
	var hi := -1e18
	for o in options:
		var c: float = cost.call(o)
		costs.append(c)
		lo = minf(lo, c)
		hi = maxf(hi, c)
	var spread: float = maxf(hi - lo, 1e-9)
	var best = options[0]
	var best_s := 1e18
	for i in options.size():
		var s: float = float(costs[i]) + _jitter() * _noise_scale() * spread * 0.5
		if s < best_s:
			best_s = s
			best = options[i]
	return best


func _default_field(v: Dictionary, bw: Dictionary) -> String:
	var legal: Array = v.legal_fields
	var want := "balanced"
	if v.phase == "powerplay":
		want = "powerplay"
	elif v.phase == "death":
		want = "death_overs"
	elif bw.bowling.style == "spin":
		want = "spin_attack"
	if want in legal:
		return want
	return "balanced" if "balanced" in legal else legal[0]
