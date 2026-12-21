extends RefCounted
## Authoritative T20 match state machine. No UI, audio or animation knowledge.
## Flow: do_toss -> start_innings -> (set_bowler -> play_ball x6)* -> ... -> complete.
## Every state change comes from play_ball(); everything else is derived from events.

const Rng = preload("res://engine/core/rng.gd")
const Resolver = preload("res://engine/resolve/resolver.gd")
const Data = preload("res://engine/core/data.gd")
const SCHEMA_VERSION := 2
const INTENTS := [1, 2, 3, 4, 6]
const LINES := ["off", "stump", "leg"]
const MODES := ["control", "standard", "attack", "variation"]

var rules: Dictionary
var model: Dictionary
var teams: Array = []          # 2 x {id, name, xi: [ids], players: {id: player}}
var seed_value: int = 0
var rng
var decisions: Array = []      # complete input log -> deterministic replay
var events: Array = []         # all resolved deliveries, both innings
var status := "toss"           # toss | innings_ready | innings_break | need_bowler | in_play | complete
var toss := {}
var innings := -1
var bat_team := 0
var runs := 0
var wkts := 0
var legal_balls := 0
var striker := ""
var non_striker := ""
var bowler := ""
var last_over_bowler := ""
var next_batter := 2
var bowler_balls := {}
var free_hit := false
var target := 0
var innings_scores: Array = []
var result := {}
var cond: Dictionary = {}       # pitch/weather for this match
var batter_state := {}         # id -> {balls, runs, conf} (this innings)
var _players := {}


func _init(rules_d: Dictionary, model_d: Dictionary, team_a: Dictionary, team_b: Dictionary, seed_v: int, cond_d: Dictionary = {}) -> void:
	rules = rules_d
	model = model_d
	teams = [team_a.duplicate(true), team_b.duplicate(true)]
	seed_value = seed_v
	rng = Rng.new(seed_v)
	cond = cond_d.duplicate() if not cond_d.is_empty() else Data.conditions("balanced")
	_index_players()
	for t in teams:
		assert(t.xi.size() == 11, "XI must have 11 players")


func _index_players() -> void:
	_players.clear()
	for t in teams:
		for p in t.players:
			_players[p.id] = p


func player(id: String) -> Dictionary:
	return _players[id]


func bowl_team() -> int:
	return 1 - bat_team


# ---------- setup ----------

func do_toss(winner: int, choice: String) -> void:
	assert(status == "toss" and (choice == "bat" or choice == "field"))
	toss = {"winner": winner, "choice": choice}
	decisions.append({"t": "toss", "winner": winner, "choice": choice})
	status = "innings_ready"


func start_innings() -> void:
	assert(status == "innings_ready" or status == "innings_break")
	innings += 1
	var first_bat: int = toss.winner if toss.choice == "bat" else 1 - int(toss.winner)
	bat_team = first_bat if innings == 0 else 1 - first_bat
	runs = 0
	wkts = 0
	legal_balls = 0
	var xi: Array = teams[bat_team].xi
	striker = xi[0]
	non_striker = xi[1]
	next_batter = 2
	bowler = ""
	last_over_bowler = ""
	bowler_balls = {}
	free_hit = false
	batter_state = {}
	_init_batter(striker)
	_init_batter(non_striker)
	status = "need_bowler"


func _init_batter(id: String) -> void:
	batter_state[id] = {"balls": 0, "runs": 0, "conf": int(model.player_model.conf_start)}


## 0..1: how much the situation weighs on the batting side (chase rate, death overs, wickets down).
func pressure() -> float:
	var p := 0.0
	if innings == 1:
		p = clampf((required_rate() - 7.0) / 8.0, 0.0, 1.0)
	if phase() == "death":
		p = maxf(p, 0.25)
	p += 0.03 * float(maxi(0, wkts - 5))
	return clampf(p, 0.0, 1.0)


## Share of this bowler's recent balls (this innings) that repeated `delivery`.
func _predictability(delivery: String) -> float:
	var window := int(model.player_model.predictability_window)
	var same := 0
	var seen := 0
	var i := events.size() - 1
	while i >= 0 and seen < window:
		var ev: Dictionary = events[i]
		if ev.innings != innings:
			break
		if ev.bowler == bowler:
			seen += 1
			if ev.delivery == delivery:
				same += 1
		i -= 1
	return float(same) / float(window)


# ---------- queries (what the player/AI is allowed to choose) ----------

func over_index() -> int:
	return legal_balls / int(rules.balls_per_over)


func phase() -> String:
	var o := over_index()
	if o < int(rules.powerplay_overs):
		return "powerplay"
	if o >= int(rules.death_start_over):
		return "death"
	return "middle"


func balls_left() -> int:
	return int(rules.overs) * int(rules.balls_per_over) - legal_balls


func legal_bowlers() -> Array:
	var out: Array = []
	var cap: int = int(rules.max_overs_per_bowler) * int(rules.balls_per_over)
	for id in teams[bowl_team()].xi:
		var p: Dictionary = _players[id]
		if p.bowling.style == "none":
			continue
		if int(bowler_balls.get(id, 0)) >= cap:
			continue
		if id == last_over_bowler and not rules.consecutive_overs_allowed:
			continue
		out.append(id)
	return out


func legal_deliveries(bowler_id: String) -> Array:
	return _players[bowler_id].bowling.repertoire.duplicate()


func legal_field_presets(bowler_id: String = "") -> Array:
	var b := bowler if bowler_id == "" else bowler_id
	var out: Array = []
	for name in rules.field_presets:
		var cfg: Dictionary = rules.field_presets[name]
		if not (phase() in cfg.allowed_phases):
			continue
		if cfg.has("bowler_style") and b != "" and _players[b].bowling.style != cfg.bowler_style:
			continue
		out.append(name)
	return out


func required_rate() -> float:
	if innings != 1 or balls_left() <= 0:
		return 0.0
	return float(target - runs) * float(rules.balls_per_over) / float(balls_left())


## Public information only: what a human watching the match could know. AI decisions are
## made from this and nothing else (no RNG state, no seed, no hidden batter confidence).
## `players` shares references with the engine and must be treated as read-only.
func view() -> Dictionary:
	var stats := {}
	var recent: Array = []
	for ev in events:
		if ev.innings != innings:
			continue
		var b: String = ev.bowler
		if not stats.has(b):
			stats[b] = {"balls": 0, "runs": 0, "wkts": 0}
		if ev.legal:
			stats[b].balls += 1
		stats[b].runs += int(ev.total_runs)
		if ev.wicket != null:
			stats[b].wkts += 1
		if b == bowler:
			recent.append({"delivery": ev.delivery, "line": ev.line, "runs": int(ev.total_runs), "wicket": ev.wicket != null})
	if recent.size() > 6:
		recent = recent.slice(recent.size() - 6)
	var bs: Dictionary = batter_state.get(striker, {"balls": 0, "runs": 0})
	return {
		"innings": innings, "bat_team": bat_team, "bowl_team": bowl_team(), "status": status,
		"runs": runs, "wkts": wkts, "legal_balls": legal_balls, "over": over_index(),
		"phase": phase(), "balls_left": balls_left(), "target": target, "required_rate": required_rate(),
		"free_hit": free_hit, "pressure": pressure(), "bowler": bowler, "striker": striker, "non_striker": non_striker,
		"striker_balls": int(bs.balls), "striker_runs": int(bs.runs),
		"bowler_balls": bowler_balls.duplicate(), "bowler_stats": stats, "bowler_recent": recent,
		"cond": cond, "players": _players, "xi_bowl": teams[bowl_team()].xi,
		"legal_fields": legal_field_presets() if bowler != "" else [],
	}


# ---------- inputs ----------

func set_bowler(id: String) -> Dictionary:
	if status != "need_bowler":
		return {"error": "not at start of an over"}
	if not (id in legal_bowlers()):
		return {"error": "bowler not allowed: " + id}
	bowler = id
	status = "in_play"
	decisions.append({"t": "bowler", "id": id})
	return {}


## Resolves one delivery. Returns the event, or {"error": ...} with no state change.
func play_ball(delivery: String, intent: int, field: String, line: String = "stump", mode: String = "standard") -> Dictionary:
	if status != "in_play":
		return {"error": "not in play"}
	if not (delivery in legal_deliveries(bowler)):
		return {"error": "bowler cannot bowl " + delivery}
	if not (intent in INTENTS):
		return {"error": "invalid intent"}
	if not (field in legal_field_presets(bowler)):
		return {"error": "field preset not allowed now: " + field}
	if not (line in LINES):
		return {"error": "invalid line: " + line}
	if not (mode in MODES):
		return {"error": "invalid mode: " + mode}
	decisions.append({"t": "ball", "d": delivery, "i": intent, "f": field, "l": line, "m": mode})

	var fielding: Array = []
	var keeper_id := ""
	var ground := 0.0
	var throwing := 0.0
	for id in teams[bowl_team()].xi:
		var fp: Dictionary = _players[id]
		fielding.append(fp)
		ground += float(fp.fielding.ground)
		throwing += float(fp.fielding.throwing)
		if fp.keeper:
			keeper_id = id
	var ctx := {"bowler": _players[bowler], "striker": _players[striker], "delivery": delivery,
		"intent": intent, "field": field, "line": line, "mode": mode, "free_hit": free_hit,
		"fielders": fielding, "keeper_id": keeper_id, "cond": cond,
		"bstate": batter_state[striker], "spell_balls": int(bowler_balls.get(bowler, 0)),
		"pressure": pressure(), "phase": phase(), "predict": _predictability(delivery), "field_avg": {"ground": ground / fielding.size(), "throwing": throwing / fielding.size()}}
	var res: Dictionary = Resolver.resolve(model, rules, ctx, rng)
	return _apply(res, delivery, intent, field, line, mode)


# ---------- state transition ----------

func _apply(res: Dictionary, delivery: String, intent: int, field: String, line: String, mode: String) -> Dictionary:
	var bpo := int(rules.balls_per_over)
	var is_legal: bool = res.extra != "wide" and res.extra != "no_ball"
	var total: int = res.bat_runs + res.extra_runs
	var ev := {
		"v": 1, "n": events.size(), "innings": innings, "bat_team": bat_team,
		"over": over_index(), "ball_in_over": legal_balls % bpo, "phase": phase(), "legal": is_legal,
		"bowler": bowler, "striker": striker, "non_striker": non_striker,
		"delivery": delivery, "intent": intent, "field": field, "line": line, "mode": mode,
		"execution": res.execution, "extra": res.extra, "bat_runs": res.bat_runs,
		"extra_runs": res.extra_runs, "total_runs": total, "boundary": res.boundary,
		"free_hit": free_hit, "wicket": res.wicket, "dropped_catch": res.dropped_catch,
	}
	var pm: Dictionary = model.player_model
	var bs: Dictionary = batter_state[striker]
	if res.extra != "wide":
		bs.balls += 1
	bs.runs += res.bat_runs
	if res.boundary != "":
		bs.conf += int(pm.conf_boundary)
	elif res.bat_runs > 0:
		bs.conf += int(pm.conf_run)
	elif res.wicket == null and res.extra != "wide":
		bs.conf += int(pm.conf_dot)
	if res.dropped_catch != "":
		bs.conf += int(pm.conf_drop)
	bs.conf = clampi(bs.conf, 0, 100)
	runs += total
	if is_legal:
		legal_balls += 1
		bowler_balls[bowler] = int(bowler_balls.get(bowler, 0)) + 1

	var innings_end := ""
	var swap_runs: int = res.bat_runs + (res.extra_runs if res.extra in ["bye", "leg_bye"] else 0)
	if res.wicket != null:
		wkts += 1
		if wkts >= int(rules.max_wickets):
			innings_end = "all_out"
		else:
			var incoming: String = teams[bat_team].xi[next_batter]
			next_batter += 1
			_init_batter(incoming)
			if swap_runs % 2 == 1:      # run-out after an odd number of completed runs
				striker = non_striker
				non_striker = incoming
			else:
				striker = incoming
	elif swap_runs % 2 == 1:
		var tmp := striker
		striker = non_striker
		non_striker = tmp

	if res.extra == "no_ball":
		free_hit = bool(rules.free_hit_after_no_ball)
	elif is_legal:
		free_hit = false

	if innings_end == "" and innings == 1 and runs >= target:
		innings_end = "target_reached"
	if innings_end == "" and legal_balls >= int(rules.overs) * bpo:
		innings_end = "overs_complete"

	if innings_end == "" and is_legal and legal_balls % bpo == 0:
		var tmp2 := striker
		striker = non_striker
		non_striker = tmp2
		last_over_bowler = bowler
		bowler = ""
		status = "need_bowler"

	ev["score_after"] = {"runs": runs, "wkts": wkts, "balls": legal_balls}
	ev["innings_end"] = innings_end
	events.append(ev)
	if innings_end != "":
		_end_innings()
	return ev


func _end_innings() -> void:
	innings_scores.append({"bat_team": bat_team, "runs": runs, "wkts": wkts, "balls": legal_balls})
	bowler = ""
	if innings == 0:
		target = runs + 1
		status = "innings_break"
		return
	status = "complete"
	if runs >= target:
		result = {"winner": bat_team, "kind": "wickets", "margin": int(rules.max_wickets) - wkts}
	elif runs == target - 1:
		result = {"winner": -1, "kind": "tie", "margin": 0}  # M1: super over not implemented
	else:
		result = {"winner": 1 - bat_team, "kind": "runs", "margin": target - 1 - runs}


func is_complete() -> bool:
	return status == "complete"


# ---------- snapshot / replay ----------

func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION, "rules": rules, "model": model, "teams": teams,
		"seed": seed_value, "rng": rng.to_dict(), "decisions": decisions, "events": events,
		"cond": cond, "batter_state": batter_state, "status": status, "toss": toss, "innings": innings, "bat_team": bat_team, "runs": runs,
		"wkts": wkts, "legal_balls": legal_balls, "striker": striker, "non_striker": non_striker,
		"bowler": bowler, "last_over_bowler": last_over_bowler, "next_batter": next_batter,
		"bowler_balls": bowler_balls, "free_hit": free_hit, "target": target,
		"innings_scores": innings_scores, "result": result,
	}


## Returns null for a snapshot of an unsupported schema (no released saves exist
## before v2, so there is no v1 migration; add one here when schema 3 ships).
static func from_dict(d: Dictionary):
	if int(d.get("schema_version", 0)) != SCHEMA_VERSION:
		return null
	var e = load("res://engine/match/match_engine.gd").new(d.rules, d.model, d.teams[0], d.teams[1], d.seed, d.cond)
	e.batter_state = d.batter_state.duplicate(true)
	e.rng.from_dict(d.rng)
	e.decisions = d.decisions.duplicate(true)
	e.events = d.events.duplicate(true)
	e.status = d.status
	e.toss = d.toss.duplicate(true)
	e.innings = d.innings
	e.bat_team = d.bat_team
	e.runs = d.runs
	e.wkts = d.wkts
	e.legal_balls = d.legal_balls
	e.striker = d.striker
	e.non_striker = d.non_striker
	e.bowler = d.bowler
	e.last_over_bowler = d.last_over_bowler
	e.next_batter = d.next_batter
	e.bowler_balls = d.bowler_balls.duplicate(true)
	e.free_hit = d.free_hit
	e.target = d.target
	e.innings_scores = d.innings_scores.duplicate(true)
	e.result = d.result.duplicate(true)
	return e


## Rebuilds a match from seed + decision log alone (debugging, replays, recovery).
static func replay(rules_d: Dictionary, model_d: Dictionary, ta: Dictionary, tb: Dictionary, seed_v: int, log: Array, cond_d: Dictionary = {}):
	var e = load("res://engine/match/match_engine.gd").new(rules_d, model_d, ta, tb, seed_v, cond_d)
	for d in log:
		match d.t:
			"toss":
				e.do_toss(d.winner, d.choice)
			"bowler":
				if e.status == "innings_ready" or e.status == "innings_break":
					e.start_innings()
				var r: Dictionary = e.set_bowler(d.id)
				assert(r.is_empty(), "replay: bad bowler")
			"ball":
				var ev: Dictionary = e.play_ball(d.d, d.i, d.f, d.get("l", "stump"), d.get("m", "standard"))
				assert(not ev.has("error"), "replay: bad ball")
	return e
