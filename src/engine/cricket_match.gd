class_name CricketMatch
extends RefCounted
## Authoritative match state machine. All state lives in `s` (plain data, serialisable with var_to_bytes).
## UI, animation and audio only read this state and the events returned by play_ball().

var s: Dictionary = {}

# ---------------------------------------------------------------------------------- creation
static func create(o: Dictionary) -> CricketMatch:
	var m := CricketMatch.new()
	var teams: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.seed) ^ 0x5bd1e995
	var form: Array = []
	for side in 2:
		var t: Dictionary = o.teams[side]
		var xi: Array = []
		var f: Array = []
		for i in o.xi[side]:
			xi.append(t.squad[i].duplicate(true))
			f.append(clampf(rng.randfn(0.0, 3.2), -7.0, 7.0))
		teams.append({"id": t.id, "name": t.name, "abbr": t.abbr, "c1": t.c1, "c2": t.c2, "xi": xi,
			"captain": int(o.captain[side]), "keeper": int(o.keeper[side])})
		form.append(f)
	m.s = {"v": 1, "seed": int(o.seed), "rules": o.rules, "diff": int(o.get("diff", 1)), "user": int(o.get("user", 0)),
		"teams": teams, "venue": o.venue, "toss": {}, "inn": [], "cur": -1, "phase": "toss", "result": {},
		"ball_counter": 0, "form": form, "hist": {"intents": []}, "scenario": String(o.get("scenario", "")),
		"meta": o.get("meta", {}), "super_n": 0, "main_rules": o.rules}
	return m

static func valid_save(d) -> bool:
	return save_problem(d) == ""

static func save_problem(d) -> String:
	## "" when a saved match can be trusted; otherwise the first reason it cannot. A file can pass its checksum and still be wrong (written by another
	## version, edited, or a bug), and the app must refuse it instead of crashing on it or resuming an impossible position. The shape is checked first,
	## then the cricket: scores, wickets, balls, who is at the crease and who is bowling must agree with each other.
	if typeof(d) != TYPE_DICTIONARY:
		return "not a dictionary"
	for k in ["teams", "inn", "cur", "phase", "toss", "result", "seed", "venue"]:
		if not d.has(k):
			return "missing key " + k
	if typeof(d.teams) != TYPE_ARRAY or d.teams.size() != 2 or typeof(d.inn) != TYPE_ARRAY:
		return "teams or innings malformed"
	if typeof(d.phase) != TYPE_STRING or not ["toss", "play", "break", "done"].has(d.phase):
		return "unknown phase"
	if typeof(d.cur) != TYPE_INT or d.cur < -1 or d.cur >= d.inn.size():
		return "current innings out of range"
	for ti in 2:
		var t = d.teams[ti]
		if typeof(t) != TYPE_DICTIONARY or not t.has("xi") or typeof(t.xi) != TYPE_ARRAY or t.xi.size() != 11 or not t.has("abbr"):
			return "team %d malformed" % ti
		var ids := {}
		for p in t.xi:
			if typeof(p) != TYPE_DICTIONARY or not p.has("id"):
				return "team %d has a player without an id" % ti
			if ids.has(p.id):
				return "team %d fields the same player twice" % ti
			ids[p.id] = true
	if d.phase != "toss" and d.cur < 0:
		return "play without an innings"
	var scen: bool = String(d.get("scenario", "")) != ""
	for k in d.inn.size():
		var inn = d.inn[k]
		if typeof(inn) != TYPE_DICTIONARY or not inn.has("bc") or not inn.has("wc") or not inn.has("rules") or not inn.has("bat") or not inn.has("bowl"):
			return "innings %d malformed" % k
		if typeof(inn.bc) != TYPE_ARRAY or typeof(inn.wc) != TYPE_ARRAY or inn.bc.size() != 11 or inn.wc.size() != 11 or typeof(inn.rules) != TYPE_DICTIONARY:
			return "innings %d tables malformed" % k
		for key in ["bat", "bowl", "runs", "wkts", "balls", "striker", "non", "bowler"]:
			if not inn.has(key) or typeof(inn[key]) != TYPE_INT:
				return "innings %d: %s missing or not a whole number" % [k, key]
		if int(inn.bat) < 0 or int(inn.bat) > 1 or int(inn.bowl) < 0 or int(inn.bowl) > 1 or int(inn.bat) == int(inn.bowl):
			return "innings %d: batting and bowling sides are not the two teams" % k
		if int(inn.runs) < 0 or int(inn.wkts) < 0 or int(inn.balls) < 0:
			return "innings %d: a negative score, wicket or ball count" % k
		var rules: Dictionary = inn.rules
		if int(inn.wkts) > int(rules.get("max_wickets", 10)):
			return "innings %d: more wickets than the rules allow" % k
		if not Rules.is_test(rules) and int(rules.get("overs", 20)) > 0 and int(inn.balls) > Rules.innings_balls(rules):
			return "innings %d: more balls than the format allows" % k
		var outs := 0
		for c in inn.bc:
			if typeof(c) != TYPE_DICTIONARY or not c.has("state") or not ["yet", "in", "out"].has(String(c.state)):
				return "innings %d: a batter in an unknown state" % k
			if String(c.state) == "out":
				outs += 1
		if outs != int(inn.wkts):
			return "innings %d: %d batters out but %d wickets" % [k, outs, int(inn.wkts)]
		var live: bool = k == int(d.cur) and d.phase == "play" and not bool(inn.get("done", false))
		if live:
			if int(inn.striker) < 0 or int(inn.striker) > 10 or int(inn.non) < 0 or int(inn.non) > 10 or int(inn.striker) == int(inn.non):
				return "innings %d: the batters at the crease are not two different players" % k
			if String(inn.bc[int(inn.striker)].state) != "in" or String(inn.bc[int(inn.non)].state) != "in":
				return "innings %d: a batter at the crease is not marked in" % k
			if int(inn.bowler) < -1 or int(inn.bowler) > 10:
				return "innings %d: the bowler is not in the XI" % k
		var wsum := 0
		for c in inn.wc:
			if typeof(c) != TYPE_DICTIONARY or not c.has("balls") or int(c.balls) < 0:
				return "innings %d: a bowler's figures are malformed" % k
			wsum += int(c.balls)
		if not scen and not bool(inn.get("synthetic", false)) and wsum != int(inn.balls):
			return "innings %d: the bowlers delivered %d balls but the innings has %d" % [k, wsum, int(inn.balls)]
		var ex = inn.get("extras", {})
		if typeof(ex) == TYPE_DICTIONARY:
			var bat_runs := 0
			for c in inn.bc:
				bat_runs += int(c.get("runs", 0))
			var extra_total: int = int(ex.get("w", 0)) + int(ex.get("nb", 0)) + int(ex.get("b", 0)) + int(ex.get("lb", 0)) + int(ex.get("pre", 0))
			if bat_runs + extra_total != int(inn.runs):
				return "innings %d: batters' runs %d plus extras %d do not make the innings total %d" % [k, bat_runs, extra_total, int(inn.runs)]
			var bowl_runs := 0
			for c in inn.wc:
				bowl_runs += int(c.get("runs", 0))
			if bowl_runs != int(inn.runs) - int(ex.get("b", 0)) - int(ex.get("lb", 0)) - int(ex.get("pre", 0)):
				return "innings %d: the bowlers conceded %d but the innings total and its byes say %d" % [k, bowl_runs, int(inn.runs) - int(ex.get("b", 0)) - int(ex.get("lb", 0)) - int(ex.get("pre", 0))]
		if typeof(inn.get("fow", [])) == TYPE_ARRAY and inn.fow.size() != int(inn.wkts):
			return "innings %d: %d falls of wickets recorded for %d wickets" % [k, inn.fow.size(), int(inn.wkts)]
	if d.phase == "done" and (typeof(d.result) != TYPE_DICTIONARY or d.result.is_empty()):
		return "a finished match without a result"
	return ""

static func from_save(d: Dictionary) -> CricketMatch:
	var m := CricketMatch.new()
	m.s = d
	return m

func _new_innings(bat: int, bowl: int, rules: Dictionary, target: int) -> Dictionary:
	var bc: Array = []
	var wc: Array = []
	for i in 11:
		bc.append({"runs": 0, "balls": 0, "fours": 0, "sixes": 0, "state": "yet", "how": "", "conf": 0.0})
		wc.append({"balls": 0, "runs": 0, "wkts": 0, "maidens": 0, "wides": 0, "nb": 0, "dots": 0, "fours": 0, "sixes": 0})
	bc[0].state = "in"
	bc[1].state = "in"
	return {"bat": bat, "bowl": bowl, "runs": 0, "wkts": 0, "balls": 0, "extras": {"w": 0, "nb": 0, "b": 0, "lb": 0, "pre": 0},
		"striker": 0, "non": 1, "next": 2, "bowler": -1, "last_bowler": -1, "bc": bc, "wc": wc, "fow": [], "part": {"a": 0, "b": 1, "runs": 0, "balls": 0},
		"parts": [], "overs": [[]], "log": [], "target": target, "rules": rules, "free_hit": false, "dot_streak": 0,
		"field": "balanced", "field_stale": true, "over_runs": 0, "over_bouncers": 0, "over_started": false, "hist": [], "done": false, "end_reason": "",
		"fstats": {}, "synthetic": false, "so": rules.overs == 1, "idx": s.inn.size()}

# ---------------------------------------------------------------------------------- accessors
func cur() -> Dictionary:
	return s.inn[s.cur]

func team(side: int) -> Dictionary:
	return s.teams[side]

func rules() -> Dictionary:
	return cur().rules

# ---------------------------------------------------------------------------------- focus mode (play as one player)
func focus_mode() -> bool:
	## In a player career the person controls one player only (meta.focus = his id); the rest of the team is run by the AI captain.
	return s.user >= 0 and String(s.meta.get("focus", "")) != "" and focus_idx() >= 0

func captain_mode() -> bool:
	## A player who has earned the captaincy still plays one player, but also chooses the bowler of every over and the field (meta.captain).
	return focus_mode() and bool(s.meta.get("captain", false))

func focus_idx() -> int:
	var id := String(s.meta.get("focus", ""))
	if id == "" or s.user < 0:
		return -1
	var xi: Array = s.teams[s.user].xi
	for i in xi.size():
		if String(xi[i].id) == id:
			return i
	return -1

func _focus_bowler_pick() -> int:
	## A captain who trusts the person's bowler: he is given every second over until his quota is used (when the rules allow it),
	## so a player career is not a string of matches in which he never gets the ball.
	if not (focus_mode() and user_is_bowling()):
		return -1
	var inn := cur()
	var fi := focus_idx()
	var p: Dictionary = s.teams[inn.bowl].xi[fi]
	if not Pl.can_bowl(p) or Pl.bowl_ovr(p) < 35:
		return -1
	var B: int = Rules.bpo(inn.rules)
	if inn.balls / B % 2 != 1 or int(inn.wc[fi].balls) >= Rules.quota_balls(inn.rules):
		return -1
	for b in available_bowlers():
		if int(b.i) == fi and b.ok:
			return fi
	return -1

func user_acts_now() -> bool:
	## True when the person must decide the next ball: always in a normal match; in focus mode only when his player is on strike
	## or is the bowler of the over.
	if not focus_mode():
		return true
	var inn := cur()
	if user_is_batting():
		return int(inn.striker) == focus_idx()
	if user_is_bowling():
		return inn.bowler >= 0 and int(inn.bowler) == focus_idx()
	return false

func user_is_batting() -> bool:
	return s.user >= 0 and cur().bat == s.user

func user_is_bowling() -> bool:
	return s.user >= 0 and cur().bowl == s.user

func batter(i: int, inn: Dictionary = {}) -> Dictionary:
	var n: Dictionary = cur() if inn.is_empty() else inn
	return s.teams[n.bat].xi[i]

func bowler_p(i: int, inn: Dictionary = {}) -> Dictionary:
	var n: Dictionary = cur() if inn.is_empty() else inn
	return s.teams[n.bowl].xi[i]


func in_powerplay(inn: Dictionary = {}) -> bool:
	var n: Dictionary = cur() if inn.is_empty() else inn
	return n.balls / Rules.bpo(n.rules) < n.rules.powerplay_overs

func balls_total() -> int:
	var t := 0
	for n in s.inn:
		t += n.balls
	return t

func balls_left(inn: Dictionary = {}) -> int:
	## Balls the innings can still use: its overs in a limited-overs match, the time left in the whole match in a Test.
	var n: Dictionary = cur() if inn.is_empty() else inn
	if Rules.is_test(n.rules):
		return maxi(Rules.test_total_balls(n.rules) - balls_total(), 0)
	return n.rules.overs * Rules.bpo(n.rules) - n.balls

func test_day() -> int:
	## 1-based day of a Test (the whole match counts balls, 90 overs a day).
	var r: Dictionary = s.rules
	return mini(balls_total() / maxi(int(r.get("day_overs", 72)) * Rules.bpo(r), 1) + 1, int(r.get("days", 5)))

func over_text(balls: int) -> String:
	var B: int = Rules.bpo(cur().rules) if s.cur >= 0 else 6
	return "%d.%d" % [balls / B, balls % B]

func is_over() -> bool:
	return s.phase == "done"

# ---------------------------------------------------------------------------------- toss & innings flow
func toss(user_calls_heads: bool) -> Dictionary:
	if s.phase != "toss" or not s.toss.is_empty():
		return s.toss   # idempotent: a double tap cannot re-roll or change the call
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed) ^ 0x2545F491
	var heads := rng.randf() < 0.5
	var user_wins: bool = (heads == user_calls_heads)
	var winner: int = s.user if user_wins else 1 - s.user
	if s.user < 0:
		winner = 0 if heads else 1
	s.toss = {"winner": winner, "coin": "Heads" if heads else "Tails", "call": "Heads" if user_calls_heads else "Tails", "elected": ""}
	if winner != s.user:
		var v: Dictionary = s.venue
		var bowl_first: bool = (v.dew or v.swing > 0.8 or v.pitch == "green")
		if v.pitch == "dusty" or v.pitch == "slow":
			bowl_first = false
		elect("bowl" if bowl_first else "bat")
	return s.toss

func elect(choice: String) -> void:
	if s.phase != "toss" or s.toss.is_empty() or String(s.toss.get("elected", "")) != "" or not ["bat", "bowl"].has(choice):
		return   # idempotent: electing twice must not append a second innings
	s.toss.elected = choice
	var winner: int = s.toss.winner
	var bat_first: int = winner if choice == "bat" else 1 - winner
	s.inn.append(_new_innings(bat_first, 1 - bat_first, s.rules, 0))
	s.cur = 0
	s.phase = "play"

func start_next_innings() -> void:
	if s.phase != "break":
		return
	## Called from the innings break (or after a tied match goes to a super over).
	var prev: Dictionary = cur()
	var r: Dictionary = prev.rules
	if Rules.is_test(r) and s.has("test_next"):
		var nx: Dictionary = s.test_next
		s.erase("test_next")
		s.inn.append(_new_innings(int(nx.bat), 1 - int(nx.bat), r, int(nx.target)))
		s.cur += 1
		s.phase = "play"
		return
	var target: int = prev.runs + 1
	s.inn.append(_new_innings(prev.bowl, prev.bat, r, target))
	s.cur += 1
	s.phase = "play"

func _start_super_over() -> void:
	s.super_n += 1
	var base: Dictionary = s.main_rules
	var r: Dictionary = Rules.super_over(base)
	var first: int = cur().bat  # the team that batted second bats first in the super over
	s.inn.append(_new_innings(first, 1 - first, r, 0))
	s.cur = s.inn.size() - 1
	s.phase = "play"

# ---------------------------------------------------------------------------------- bowlers & field
func available_bowlers() -> Array:
	var inn := cur()
	var out: Array = []
	var B: int = Rules.bpo(inn.rules)
	var maxb: int = Rules.quota_balls(inn.rules)
	for relax in 4:
		out.clear()
		for i in 11:
			var p: Dictionary = s.teams[inn.bowl].xi[i]
			if not Pl.can_bowl(p):
				continue
			var c: Dictionary = inn.wc[i]
			var left: int = maxb + (B if relax == 2 else 0) - c.balls
			var reason := ""
			if relax == 3:
				left = maxi(left, B)          # last resort (a squad with too few bowlers): the quota is waived rather than the match stalling
			if left <= 0:
				reason = "Quota complete (%d of %d ov)" % [maxb / B, maxb / B]
			elif i == inn.last_bowler and relax == 0 and not bool(inn.rules.get("consecutive", false)):
				reason = "Bowled the last over"
			elif i == inn.last_bowler and relax == 0 and int(inn.get("consec", 1)) >= int(inn.rules.get("max_consecutive", 99)):
				reason = "Bowled %d sets in a row" % int(inn.get("consec", 1))
			out.append({"i": i, "p": p, "left": left, "ok": reason == "", "reason": reason, "card": c})
		var any := false
		for b in out:
			if b.ok:
				any = true
		if any:
			break
	return out

func set_bowler(i: int) -> bool:
	if s.cur < 0 or s.phase != "play":
		return false
	var inn := cur()
	if inn.done:
		return false
	if inn.bowler >= 0 and inn.get("over_started", false):
		return false  # a bowler cannot be swapped mid-over, and re-selecting must not reset the bouncer count
	for b in available_bowlers():
		if b.i == i and b.ok:
			if inn.bowler != i:
				inn.field_stale = true
			inn.bowler = i
			inn.over_bouncers = 0
			return true
	return false

func set_field(preset: String) -> void:
	if s.cur < 0:
		return
	if preset == "custom":
		if cur().get("field_custom", []).size() != 9:
			return                                              # no custom layout has been set yet
	elif not Field.IDS.has(preset):
		return
	var inn := cur()
	inn.field = preset
	inn.field_stale = false

func set_custom_field(pos: Array) -> String:
	## The captain's own field. Returns "" when it was accepted, otherwise why not (nothing changes). The layout is remembered for the innings so it can be
	## chosen again with set_field("custom") in later overs; it is checked against the restrictions of the moment it is applied.
	if s.cur < 0 or s.phase != "play" or cur().done:
		return "No match is being played."
	var clean: Array = []
	for p in pos:
		if typeof(p) == TYPE_ARRAY and p.size() >= 3:
			clean.append([Field.name_for(float(p[1]), float(p[2])), float(p[1]), float(p[2])])
		else:
			return "A fielder has no position."
	var err := Field.check_custom(clean, in_powerplay(cur()), Rules.at(cur().rules, cur().balls / Rules.bpo(cur().rules)))
	if err != "":
		return err
	var inn := cur()
	inn["field_custom"] = clean
	inn.field = "custom"
	inn.field_stale = false
	return ""

func field_positions(inn: Dictionary = {}, preset: String = "") -> Array:
	var n: Dictionary = cur() if inn.is_empty() else inn
	var id: String = preset if preset != "" else String(n.field)
	if id == "custom":
		var cust: Array = n.get("field_custom", [])
		if cust.size() == 9:
			return Field.legalise(cust.duplicate(true), in_powerplay(n), Rules.at(n.rules, n.balls / Rules.bpo(n.rules)))
		id = "balanced"
	return Field.positions(id, in_powerplay(n), Rules.at(n.rules, n.balls / Rules.bpo(n.rules)))

func fielders(inn: Dictionary = {}, preset: String = "") -> Array:
	## [{name, pos_name, angle, r, xi}] for the 9 outfield positions (+ keeper and bowler handled by UI)
	var n: Dictionary = cur() if inn.is_empty() else inn
	var pos := field_positions(n, preset)
	var xi: Array = s.teams[n.bowl].xi
	var kp: int = s.teams[n.bowl].keeper
	var asg := Field.assign(pos, xi, kp, maxi(n.bowler, 0))
	var out: Array = []
	for k in pos.size():
		out.append({"pos_name": pos[k][0], "angle": pos[k][1], "r": pos[k][2], "xi": asg[k], "name": xi[asg[k]].name})
	return out

func deliveries(bowler_i: int) -> Array:
	var inn := cur()
	var p: Dictionary = s.teams[inn.bowl].xi[bowler_i]
	var out: Array = []
	for d in Pl.repertoire(p):
		var ok := true
		var why := ""
		if d == "bouncer" and inn.over_bouncers >= inn.rules.bouncers_per_over:
			ok = false
			why = "Bouncer limit: %d this over" % int(inn.rules.bouncers_per_over)
		out.append({"type": d, "label": Pl.DELIVERY_LABEL[d], "ok": ok, "reason": why})
	return out

func valid_delivery(dv: Dictionary) -> bool:
	if cur().bowler < 0:
		return false
	for d in deliveries(cur().bowler):
		if d.type == dv.get("type", "") and d.ok:
			return true
	return false

# ---------------------------------------------------------------------------------- context
func info() -> Dictionary:
	var inn := cur()
	var B: int = Rules.bpo(inn.rules)
	var left: int = balls_left(inn)
	var crr: float = inn.runs * float(B) / maxi(inn.balls, 1)
	var d := {"runs": inn.runs, "wkts": inn.wkts, "balls": inn.balls, "overs": over_text(inn.balls), "left": left, "crr": crr,
		"target": inn.target, "need": 0, "rrr": 0.0, "chasing": inn.target > 0, "powerplay": in_powerplay(inn),
		"pp_over": inn.balls / B + 1, "bpo": B, "pp_total": inn.rules.powerplay_overs, "max_overs": inn.rules.overs, "inn_no": s.cur + 1, "so": inn.so}
	if Rules.is_test(inn.rules):
		d["test"] = true
		d["day"] = test_day()
		d["lead"] = test_lead()
	if inn.target > 0:
		d.need = maxi(inn.target - inn.runs, 0)
		d.rrr = d.need * float(B) / maxi(left, 1)
	return d

func _frac(inn: Dictionary, over: int) -> float:
	## How far through the innings the ball is (drives the new-ball and death-over effects). A Test has no end to measure against: the ball is new
	## every 80 overs and the death-over surge never applies.
	if Rules.is_test(inn.rules):
		return float(over % 80) / 80.0 * 0.7
	return float(over) / float(inn.rules.overs)

func _wear() -> float:
	var r: Dictionary = s.main_rules
	if Rules.is_test(r):
		return clampf(float(balls_total()) / float(Rules.test_total_balls(r)), 0.0, 1.0)
	return clampf(balls_total() / (2.0 * r.overs * float(Rules.bpo(r))), 0.0, 1.0)

func _pressure(inn: Dictionary, card: Dictionary) -> float:
	var p: float = minf(float(inn.dot_streak), 6.0) / 6.0 * 0.45
	if inn.target > 0:
		var B: int = Rules.bpo(inn.rules)
		var left: int = balls_left(inn)
		if left > 0:
			var par: float = Rules.par_rate(inn.rules)
			var rrr: float = (inn.target - inn.runs) * float(B) / left
			var crr: float = inn.runs * float(B) / maxi(inn.balls, 1)
			p += clampf((rrr - maxf(crr, par * 0.8)) / (par * 1.33), 0.0, 0.35) + (0.1 if rrr > par * 1.6 else 0.0)
	if inn.wkts >= 6:
		p += 0.08
	if card.balls < 4:
		p += 0.08
	return clampf(p, 0.0, 0.9)

func ball_ctx(intent: int, dv: Dictionary, preset: String = "", bowler_i: int = -1) -> Dictionary:
	var inn := cur()
	var bt: Dictionary = s.teams[inn.bat]
	var wt: Dictionary = s.teams[inn.bowl]
	var card: Dictionary = inn.bc[inn.striker]
	var bi: int = inn.bowler if bowler_i < 0 else bowler_i      # a candidate bowler can be asked about without being selected
	var bw: Dictionary = wt.xi[bi]
	var wcard: Dictionary = inn.wc[bi]
	var over: int = inn.balls / Rules.bpo(inn.rules)
	var pos := field_positions(inn, preset)
	var fsum := 0.0
	for p in wt.xi:
		fsum += Pl.field_ovr(p)
	var fq := clampf(fsum / 11.0 / 66.0, 0.85, 1.2)
	# familiarity: repeating a delivery at the same batter lets the batter adapt
	var rep := 0
	var h: Array = inn.hist
	for k in range(h.size() - 1, maxi(h.size() - 5, -1), -1):
		if h[k].b == bi and h[k].bt == inn.striker and h[k].d == dv.type:
			rep += 1
		else:
			break
	# predictability: a batting side that keeps repeating the same attacking intent gets read by the bowlers.
	# Applies to human and AI batters alike. Nudging for ones (intent 1) is never penalised.
	var same := 0
	for k in range(h.size() - 1, maxi(h.size() - 6, -1), -1):
		if int(h[k].get("i", -1)) == intent:
			same += 1
		else:
			break
	var read_w: float = {1: 0.0, 2: 0.5, 3: 0.8, 4: 1.0, 6: 1.0}.get(intent, 0.0)
	var read_pen: float = 2.4 * minf(maxf(float(same) - 1.0, 0.0), 3.0) * read_w
	var rep_pen: float = 3.8 * maxi(rep - 1, 0) * (0.5 if dv.get("tactic", "") == "variation" else 1.0)
	var recent := 0
	for k in range(h.size() - 1, maxi(h.size() - 7, -1), -1):
		if h[k].b == bi and h[k].bd >= 4:
			recent += 1
	var fat: float = 0.0
	if wcard.balls > 6:
		fat = 6.0 * (wcard.balls / float(inn.rules.get("fat_ref", 24.0))) * (1.15 - float(bw.a.stamina) / 100.0)
	var ai_bowls: bool = s.user != inn.bowl
	var lv := Difficulty.get_level(s.diff)
	var c := {
		"batter": bt.xi[inn.striker], "non": bt.xi[inn.non], "bowler": bw, "intent": intent,
		"dtype": dv.type, "line": dv.get("line", "stumps"), "tactic": dv.get("tactic", "none"),
		"bat_form": s.form[inn.bat][inn.striker], "bat_conf": card.conf, "bat_balls": card.balls,
		"pressure": _pressure(inn, card), "bowl_fat": maxf(fat, 0.0), "bowl_morale": -minf(4.0, recent * 1.5),
		"rep_pen": rep_pen, "read_pen": read_pen, "rep_n": rep, "venue": s.venue, "over": over, "frac": _frac(inn, over), "wear": _wear(), "tempo": inn.rules.get("tempo", {}),
		"inn_no": inn.idx, "cov": Field.coverage(pos), "pos": pos, "fq": fq, "fq_over": 1.0 - fq, "free_hit": inn.free_hit,
		"exec_mult": lv.exec if ai_bowls else 1.0,
	}
	return c

# ---------------------------------------------------------------------------------- odds (read-only, no randomness)
const BAT_MIX := {1: 0.30, 2: 0.20, 3: 0.15, 4: 0.20, 6: 0.15}      # how a typical T20 batter spreads his intents (used only to summarise a delivery)
const ODDS_KEYS := ["dot", "1", "2", "3", "4", "6", "W"]

static func _blank_odds() -> Dictionary:
	return {"dot": 0.0, "1": 0.0, "2": 0.0, "3": 0.0, "4": 0.0, "6": 0.0, "W": 0.0}

static func _runs_per_ball(o: Dictionary) -> float:
	return float(o["1"]) + 2.0 * float(o["2"]) + 3.0 * float(o["3"]) + 4.0 * float(o["4"]) + 6.0 * float(o["6"])

func intent_odds() -> Dictionary:
	## What each batting intent is worth right now against the bowler now bowling: {intent: {dot,1,2,3,4,6,W, rpb, boundary}} as fractions of legal bat-on-ball outcomes.
	## It uses only what the batting player can see (batter, bowler, field, conditions). The delivery the bowler will choose is not known to the batter,
	## so every delivery in that bowler's repertoire that is legal now counts equally. Same formula the resolver uses; it changes nothing and draws no random number.
	var out := {}
	if s.cur < 0 or s.phase != "play":
		return out
	var inn := cur()
	if inn.bowler < 0 or inn.done:
		return out
	var legal: Array = []
	for d in deliveries(inn.bowler):
		if d.ok:
			legal.append(d.type)
	if legal.is_empty():
		return out
	for it in INTENTS:
		var acc := _blank_odds()
		for t in legal:
			var p := Resolver.expected(ball_ctx(it, {"type": t, "line": "stumps", "tactic": "none"}))
			for k in ODDS_KEYS:
				acc[k] += float(p[k]) / legal.size()
		acc["rpb"] = _runs_per_ball(acc)
		acc["boundary"] = float(acc["4"]) + float(acc["6"])
		out[it] = acc
	return out

func bowler_matchup(bi: int) -> Dictionary:
	## How a candidate bowler looks against the batter on strike right now: {W (wicket chance per ball), rpb (runs conceded per ball), bowl (his rating)}.
	## Averaged over everything he can bowl and over a typical intent mix. Read-only; the bowler need not be selected.
	var out := {}
	if s.cur < 0 or s.phase != "play":
		return out
	var inn := cur()
	var p: Dictionary = s.teams[inn.bowl].xi[bi]
	var types: Array = Pl.repertoire(p)
	if types.is_empty():
		return out
	var acc := _blank_odds()
	for t in types:
		for it in INTENTS:
			var e := Resolver.expected(ball_ctx(it, {"type": t, "line": "stumps", "tactic": "none"}, "", bi), true)
			for k in ODDS_KEYS:
				acc[k] += float(e[k]) * float(BAT_MIX[it]) / types.size()
	out["W"] = acc["W"]
	out["rpb"] = _runs_per_ball(acc)
	out["bowl"] = Pl.bowl_ovr(p)
	return out

func delivery_odds(line: String = "stumps", tactic: String = "none") -> Array:
	## For the bowler: every delivery he can bowl now with its chance of a wicket, a boundary, a dot and the runs it costs per ball, against the batter
	## on strike, averaged over the intents a typical batter would choose (BAT_MIX). Read-only.
	var out: Array = []
	if s.cur < 0 or s.phase != "play":
		return out
	var inn := cur()
	if inn.bowler < 0 or inn.done:
		return out
	for d in deliveries(inn.bowler):
		var acc := _blank_odds()
		for it in INTENTS:
			var p := Resolver.expected(ball_ctx(it, {"type": d.type, "line": line, "tactic": tactic}))
			for k in ODDS_KEYS:
				acc[k] += float(p[k]) * float(BAT_MIX[it])
		acc["rpb"] = _runs_per_ball(acc)
		acc["boundary"] = float(acc["4"]) + float(acc["6"])
		acc["type"] = d.type
		acc["ok"] = d.ok
		out.append(acc)
	return out

# ---------------------------------------------------------------------------------- playing a ball
func _rng_for_ball() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(s.seed) * 1000003 + int(s.cur) * 7919 + int(s.ball_counter) * 104729 + 12345) & 0x7fffffffffff
	return rng

const INTENTS := [1, 2, 3, 4, 6]
const LINES := ["off", "stumps", "leg"]
const TACTICS := ["none", "attack", "control", "variation"]

func play_ball(intent: int, dv: Dictionary) -> Dictionary:
	## Resolves one delivery. Illegal requests (wrong phase, no bowler, intent outside 1/2/3/4/6) are refused and
	## change nothing: a release build strips assert(), so these are real checks, not debug aids.
	if s.cur < 0 or s.phase != "play":
		push_warning("play_ball refused: phase=%s" % s.phase)
		return {}
	var inn := cur()
	if inn.done or inn.bowler < 0 or not INTENTS.has(intent):
		push_warning("play_ball refused: intent=%d bowler=%d" % [intent, inn.bowler])
		return {}
	dv = dv.duplicate()
	# Present-but-unknown values are refused (not repaired): a UI bug must show up as a refused action, not as a quietly different ball.
	# A missing line or plan simply takes its default.
	if (dv.has("line") and not LINES.has(dv.line)) or (dv.has("tactic") and not TACTICS.has(dv.tactic)):
		push_warning("play_ball refused: unknown line or plan")
		return {}
	if not dv.has("line"):
		dv["line"] = "stumps"
	if not dv.has("tactic"):
		dv["tactic"] = "none"
	if not valid_delivery(dv):
		push_warning("play_ball refused: delivery %s is not legal for this bowler now" % str(dv.get("type", "")))
		return {}
	s.ball_counter += 1
	var rng := _rng_for_ball()
	var c := ball_ctx(intent, dv)
	if s.user != inn.bat:
		var lv := Difficulty.get_level(s.diff)
		c.bat_form += rng.randfn(0.0, 3.0 * lv.exec)  # AI batter execution consistency
	var r := Resolver.resolve(c, rng)
	var ev := _apply(r, c, intent, dv)
	if s.user == inn.bat:
		var hi: Array = s.hist.intents
		hi.append(intent)
		if hi.size() > 14:
			hi.pop_front()
	return ev

func _apply(r: Dictionary, c: Dictionary, intent: int, dv: Dictionary) -> Dictionary:
	var inn := cur()
	var bt: Dictionary = s.teams[inn.bat]
	var wt: Dictionary = s.teams[inn.bowl]
	var si: int = inn.striker
	var ni: int = inn.non
	var bi: int = inn.bowler
	var card: Dictionary = inn.bc[si]
	var wcard: Dictionary = inn.wc[bi]
	var was_fh: bool = inn.free_hit
	var legal: bool = r.legal
	var B: int = Rules.bpo(inn.rules)
	var over_idx: int = inn.balls / B
	var ev := {"inn": s.cur, "over": over_idx, "label": "%d.%d" % [over_idx, inn.balls % B + 1],
		"bowler": wt.xi[bi].name, "bowler_i": bi, "batter": bt.xi[si].name, "batter_i": si, "non_i": ni, "intent": intent,
		"dtype": dv.type, "line": dv.line, "tactic": dv.tactic, "quality": r.quality, "extra": r.extra, "runs": 0, "bat_runs": 0,
		"boundary": 0, "wicket": {}, "sector": r.sector, "angle": r.angle, "dist": r.dist, "free_hit": was_fh, "milestone": "",
		"over_end": false, "end_change": false, "maiden": false, "innings_end": "", "legal": legal, "bye": r.bye, "legbye": r.legbye, "overthrow": r.overthrow, "kind": "dot", "sym": "0"}
	var bowler_runs := 0
	var running := 0  # runs that change ends
	var total := 0
	if r.extra == "wide":
		var w: int = 1 + r.extra_runs
		inn.extras.w += w
		wcard.runs += w
		wcard.wides += 1
		total = w
		bowler_runs = w
		running = r.extra_runs
		inn.over_runs += w
		ev.kind = "wide"
		ev.sym = "Wd" if w == 1 else "Wd%d" % (w - 1)
	else:
		if r.extra == "noball":
			inn.extras.nb += 1
			wcard.nb += 1
			wcard.runs += 1
			total += 1
			bowler_runs += 1
			inn.over_runs += 1
			ev.kind = "noball"
		var br: int = r.bat_runs
		var ot: int = r.overthrow
		var batted := br + ot
		if r.boundary > 0:
			ot = 0
			batted = br
		card.runs += batted
		card.balls += 1
		ev.bat_runs = batted
		total += batted + r.bye + r.legbye
		bowler_runs += batted
		inn.over_runs += batted
		wcard.runs += batted
		if r.bye > 0:
			inn.extras.b += 1
			total += 0
		if r.legbye > 0:
			inn.extras.lb += 1
		if r.boundary > 0:
			ev.boundary = r.boundary
			if r.boundary == 4: card.fours += 1; wcard.fours += 1
			else: card.sixes += 1; wcard.sixes += 1
		else:
			running = br + r.bye + r.legbye + (ot if ot != 4 else 0)
		if legal:
			inn.balls += 1
			wcard.balls += 1
		if r.extra == "noball":
			inn.free_hit = true
		elif legal:
			inn.free_hit = false
		# dot / streak bookkeeping
		var scored: int = batted + r.bye + r.legbye + (1 if r.extra == "noball" else 0)
		if scored == 0 and r.wicket.is_empty():
			wcard.dots += 1
			inn.dot_streak += 1
			card.conf = maxf(card.conf - float(Resolver.CAL.conf_d), -4.0)
			ev.kind = "dot"
		elif batted > 0 or r.extra == "noball":
			if r.boundary > 0:
				inn.dot_streak = 0
				card.conf = minf(card.conf + float(Resolver.CAL.conf_b), float(Resolver.CAL.conf_cap))
			elif batted > 0:
				inn.dot_streak = 0
				card.conf = minf(card.conf + float(Resolver.CAL.conf_r), float(Resolver.CAL.conf_cap))
			if ev.kind != "noball":
				ev.kind = "four" if r.boundary == 4 else ("six" if r.boundary == 6 else "run")
		elif r.bye + r.legbye > 0:
			ev.kind = "bye"
		inn.runs += total
		ev.runs = total
		var sym := ""
		if r.extra == "noball":
			sym = "Nb" if batted == 0 else "Nb%d" % batted
		elif r.bye > 0:
			sym = "B"
		elif r.legbye > 0:
			sym = "Lb"
		else:
			sym = str(batted)
		ev.sym = sym
		# milestone
		if card.runs >= 50 and card.runs - batted < 50:
			ev.milestone = "50"
		if card.runs >= 100 and card.runs - batted < 100:
			ev.milestone = "100"
	if r.extra == "wide":
		inn.runs += total
		ev.runs = total
	inn.part.runs += total
	if legal:
		inn.part.balls += 1
	# wicket
	if not r.wicket.is_empty():
		_wicket(inn, r, ev, c, bi, si, ni)
		ev.sym = "W"
		ev.kind = "wicket"
		if legal and r.bat_runs == 0 and r.bye + r.legbye == 0:
			wcard.dots += 1
		running = 0 if r.wicket.kind != "run_out" else r.wicket.get("runs", 0)
		card = inn.bc[ev.wicket.out_i]
		inn.dot_streak = 0
		inn.field_stale = true
	# strike change on odd running
	if running % 2 == 1:
		var t: int = inn.striker
		inn.striker = inn.non
		inn.non = t
	inn.over_started = true
	# bookkeeping: delivery history, bouncers
	if inn.bat == s.user and legal:
		# Per-intent record of the user's batting (balls, runs off the bat, dismissals) for the post-match analysis.
		var ist: Dictionary = s.hist.get("ist", {})
		var row: Array = ist.get(str(intent), [0, 0, 0])
		row[0] += 1
		row[1] += int(ev.get("bat_runs", 0))
		row[2] += 0 if ev.wicket.is_empty() else 1
		ist[str(intent)] = row
		s.hist["ist"] = ist
	inn.hist.append({"b": bi, "bt": si, "d": dv.type, "bd": r.boundary, "i": intent})
	if inn.hist.size() > 40:
		inn.hist.pop_front()
	if dv.type == "bouncer" and legal or (dv.type == "bouncer" and r.extra == "noball"):
		inn.over_bouncers += 1
	# over complete?
	if legal and inn.balls % Rules.bpo(inn.rules) == 0:
		ev.over_end = true
		if inn.over_runs == 0:
			wcard.maidens += 1
			ev.maiden = true
		inn.over_runs = 0
		if inn.balls % Rules.end_balls(inn.rules) == 0:            # the ends change (and so the strike): every over, but in the Hundred only every ten balls
			ev["end_change"] = true
			if inn.striker != inn.non:
				var t2: int = inn.striker
				inn.striker = inn.non
				inn.non = t2
		inn["consec"] = int(inn.get("consec", 0)) + 1 if bi == int(inn.last_bowler) else 1       # sets in a row by this bowler
		inn.last_bowler = bi
		inn.bowler = -1
		inn.over_started = false
		inn.field_stale = true
		inn.overs.append([])
	# log
	# Compact per-ball record used by the post-match analysis (additive: logs from older saves simply lack these keys).
	var entry := {"label": ev.label, "sym": ev.sym, "kind": ev.kind, "runs": ev.runs, "w": not ev.wicket.is_empty(), "bowler": ev.bowler,
		"batter": ev.batter, "text": "", "ov": over_idx, "dt": String(dv.type), "ln": String(dv.line), "tc": String(dv.tactic),
		"it": intent, "wk": String(ev.wicket.get("kind", "")) if not ev.wicket.is_empty() else "", "lg": legal, "bt": ev.boundary}
	if legal or r.extra != "":
		var ol: Array = inn.overs[inn.overs.size() - (2 if ev.over_end else 1)]
		ol.append({"sym": ev.sym, "kind": ev.kind, "runs": ev.runs, "legal": legal})
	ev["score"] = [inn.runs, inn.wkts, inn.balls]
	_check_end(inn, ev)
	if ev.over_end and not inn.done and Rules.is_test(inn.rules) and s.user != inn.bat and ai_should_declare(inn):
		declare()                                      # an AI captain declares at the end of an over
		ev["innings_end"] = "declared"
	ev["text"] = Commentary.line(self, ev)
	entry.text = ev.text
	inn.log.append(entry)
	if Rules.is_test(inn.rules) and inn.log.size() > 1500:
		inn.log.pop_front()                            # a Test innings can run to 1000+ balls: the analysis keeps the latest 1500
	return ev

func _wicket(inn: Dictionary, r: Dictionary, ev: Dictionary, c: Dictionary, bi: int, si: int, ni: int) -> void:
	var w: Dictionary = r.wicket
	var wt: Dictionary = s.teams[inn.bowl]
	var bt: Dictionary = s.teams[inn.bat]
	var out_i: int = si
	if w.kind == "run_out" and w.get("who", "striker") == "non":
		out_i = ni
	var bname: String = wt.xi[bi].name
	var how := ""
	var fielder_i := -1
	var fielder_name := ""
	var pos_name := ""
	match w.kind:
		"bowled": how = "b " + bname
		"lbw": how = "lbw b " + bname
		"hit_wicket": how = "hit wicket b " + bname
		"caught_behind":
			fielder_i = wt.keeper
			how = "c †%s b %s" % [wt.xi[fielder_i].name, bname]
		"stumped":
			fielder_i = wt.keeper
			how = "st †%s b %s" % [wt.xi[fielder_i].name, bname]
		"caught":
			var asg := Field.assign(c.pos, wt.xi, wt.keeper, bi)
			var pi: int = w.get("pos_i", 0)
			fielder_i = asg[pi]
			pos_name = c.pos[pi][0]
			if fielder_i == bi:
				how = "c & b " + bname
			else:
				how = "c %s b %s" % [wt.xi[fielder_i].name, bname]
		"run_out":
			var asg2 := Field.assign(c.pos, wt.xi, wt.keeper, bi)
			var ring: Array = []
			for k in c.pos.size():
				if c.pos[k][2] < 0.5:
					ring.append(k)
			var pick: int = ring[(int(s.ball_counter) * 7) % ring.size()] if not ring.is_empty() else 0
			fielder_i = asg2[pick]
			pos_name = c.pos[pick][0]
			how = "run out (%s)" % wt.xi[fielder_i].name
	if fielder_i >= 0:
		fielder_name = wt.xi[fielder_i].name
		var fs: Dictionary = inn.fstats
		if not fs.has(fielder_i):
			fs[fielder_i] = {"ct": 0, "ro": 0, "st": 0}
		var key: String = "ro" if w.kind == "run_out" else ("st" if w.kind == "stumped" else "ct")
		fs[fielder_i][key] += 1
	var ocard: Dictionary = inn.bc[out_i]
	ocard.state = "out"
	ocard.how = how
	inn.wkts += 1
	var credit: bool = w.kind != "run_out"
	if credit:
		inn.wc[bi].wkts += 1
	inn.fow.append({"runs": inn.runs, "wkts": inn.wkts, "i": out_i, "over": over_text(inn.balls + (1 if r.legal else 0))})
	inn.parts.append(inn.part.duplicate())
	var survivor: int = ni if out_i == si else si
	ev.wicket = {"kind": w.kind, "out_i": out_i, "out_name": bt.xi[out_i].name, "how": how, "fielder": fielder_name, "fielder_i": fielder_i,
		"pos_name": pos_name, "bowler_credit": credit}
	if inn.wkts < inn.rules.max_wickets and inn.next < 11:
		var nb: int = inn.next
		inn.next += 1
		inn.bc[nb].state = "in"
		if out_i == si:
			inn.striker = nb
		else:
			inn.non = nb
		inn.part = {"a": survivor, "b": nb, "runs": 0, "balls": 0}
	else:
		inn.part = {"a": survivor, "b": -1, "runs": 0, "balls": 0}

func _check_end(inn: Dictionary, ev: Dictionary) -> void:
	var reason := ""
	if inn.wkts >= inn.rules.max_wickets:
		reason = "all_out"
	elif inn.target > 0 and inn.runs >= inn.target:
		reason = "target"
	elif Rules.is_test(inn.rules):
		if balls_left(inn) <= 0:
			reason = "time"
	elif inn.balls >= inn.rules.overs * Rules.bpo(inn.rules):
		reason = "overs"
	if reason == "":
		return
	inn.done = true
	inn.end_reason = reason
	ev.innings_end = reason
	inn.bowler = -1
	_finish_innings(inn, ev)

func _finish_innings(inn: Dictionary, ev: Dictionary) -> void:
	if Rules.is_test(inn.rules):
		_test_after_innings(inn, ev)
		return
	if inn.target == 0:
		s.phase = "break"
		return
	var res := {}
	var chaser: int = inn.bat
	var defender: int = inn.bowl
	if inn.runs >= inn.target:
		var left: int = inn.rules.overs * Rules.bpo(inn.rules) - inn.balls
		res = {"type": "win", "winner": chaser, "by": "wickets", "margin": inn.rules.max_wickets - inn.wkts, "balls_left": left}
	elif inn.runs == inn.target - 1:
		res = {"type": "tie"}
	else:
		res = {"type": "win", "winner": defender, "by": "runs", "margin": inn.target - 1 - inn.runs}
	if res.type == "tie":
		if s.main_rules.super_over and s.super_n < 3:
			s.phase = "break"
			s.result = {}
			s.pending_super = true
			return
		res["text"] = "MATCH TIED"
	else:
		res["text"] = _result_text(res)
	res["super"] = s.super_n > 0
	if res.get("super", false) and res.type == "win":
		res["text"] += " (SUPER OVER)"
	res["mom"] = _pom(res)
	s.result = res
	s.phase = "done"

# ---------------------------------------------------------------------------------- Test cricket
func test_runs_of(side: int, upto: int = 99) -> int:
	## Runs a side has scored in the innings (index below upto) it has batted so far.
	var t := 0
	for n in s.inn:
		if int(n.bat) == side and int(n.idx) < upto and not n.so and not n.synthetic:
			t += int(n.runs)
	return t

func test_lead() -> int:
	## Lead of the side now batting over the other (negative: trailing), counting every innings of the match so far.
	var inn := cur()
	return test_runs_of(int(inn.bat)) - test_runs_of(int(inn.bowl))

func declare() -> bool:
	## The batting captain closes his innings. Not in the last innings, not before a ball has been bowled. The next innings follows exactly as after a dismissal.
	if s.cur < 0 or s.phase != "play":
		return false
	var inn := cur()
	if not Rules.is_test(inn.rules) or inn.done or int(inn.idx) >= 3 or int(inn.balls) <= 0:
		return false
	inn.done = true
	inn.end_reason = "declared"
	inn.bowler = -1
	inn.over_started = false
	_finish_innings(inn, {})
	return true

func can_declare() -> bool:
	if s.cur < 0 or s.phase != "play":
		return false
	var inn := cur()
	return Rules.is_test(inn.rules) and not inn.done and int(inn.idx) < 3 and int(inn.balls) > 0

func ai_should_declare(inn: Dictionary) -> bool:
	## A side that has scored enough to bowl the other out in the time left closes its innings. Public facts only (score, lead, time).
	var idx := int(inn.idx)
	if idx >= 3 or Rules.is_test(inn.rules) == false:
		return false
	var left_ov: int = balls_left(inn) / Rules.bpo(inn.rules)
	var lead := test_lead()
	if idx == 0:
		return int(inn.runs) >= 620 or (int(inn.runs) >= 500 and left_ov < 210)
	if idx == 1:
		return int(inn.runs) >= 600 and lead >= 120
	return lead >= 450 or (lead >= 330 and left_ov <= 150) or (lead >= 250 and left_ov <= 105)

func ai_enforces_follow_on(lead: int) -> bool:
	return lead >= int(s.rules.get("follow_on", 200)) + 50 and balls_left() >= 150 * Rules.bpo(s.rules)

func follow_on(enforce: bool) -> bool:
	## The leading captain's choice after the second innings. Only valid while the match waits for it.
	if s.phase != "break" or not s.has("pending_followon"):
		return false
	var pf: Dictionary = s.pending_followon
	s.erase("pending_followon")
	var leader: int = int(pf.leader)
	s["test_next"] = {"bat": (1 - leader) if enforce else leader, "target": 0}
	s["followed_on"] = enforce
	return true

func _test_result(res: Dictionary) -> void:
	res["text"] = _result_text(res)
	res["super"] = false
	res["mom"] = _pom(res)
	s.result = res
	s.phase = "done"

func _test_after_innings(inn: Dictionary, _ev: Dictionary) -> void:
	var reason: String = String(inn.end_reason)
	var idx: int = int(inn.idx)
	var r: Dictionary = inn.rules
	if reason == "target":
		_test_result({"type": "win", "winner": int(inn.bat), "by": "wickets", "margin": int(r.max_wickets) - int(inn.wkts)})
		return
	if reason == "time":
		_test_result({"type": "draw"})
		return
	if idx >= 3:
		if int(inn.runs) == int(inn.target) - 1:
			_test_result({"type": "tie"})
		else:
			_test_result({"type": "win", "winner": int(inn.bowl), "by": "runs", "margin": int(inn.target) - 1 - int(inn.runs)})
		return
	if balls_left(inn) <= 0:
		_test_result({"type": "draw"})
		return
	if idx == 0:
		s["test_next"] = {"bat": int(inn.bowl), "target": 0}
	elif idx == 1:
		var leader: int = int(inn.bowl)
		var lead: int = test_runs_of(leader) - test_runs_of(int(inn.bat))
		if lead >= int(r.get("follow_on", 200)):
			if s.user == leader:
				s["pending_followon"] = {"leader": leader, "lead": lead}        # the person decides (follow_on)
			else:
				s["test_next"] = {"bat": (1 - leader) if ai_enforces_follow_on(lead) else leader, "target": 0}
				s["followed_on"] = int(s.test_next.bat) != leader
		else:
			s["test_next"] = {"bat": leader, "target": 0}
	else:
		var x: int = int(inn.bat)
		var y: int = int(inn.bowl)
		var lead2: int = test_runs_of(x) - test_runs_of(y)
		if lead2 < 0:
			_test_result({"type": "win", "winner": y, "by": "innings", "margin": -lead2})
			return
		s["test_next"] = {"bat": y, "target": lead2 + 1}
	s.phase = "break"

func continue_after_break() -> void:
	if s.phase != "break":
		return
	if s.has("pending_followon"):
		return                                  # the leading captain has not chosen yet
	if s.get("pending_super", false):
		s.erase("pending_super")
		_start_super_over()
	else:
		start_next_innings()

func _result_text(res: Dictionary) -> String:
	if res.type == "draw":
		return "MATCH DRAWN"
	if res.type == "tie":
		return "MATCH TIED"
	var nm: String = String(s.teams[res.winner].name).to_upper()
	if res.by == "innings":
		return "%s WIN BY AN INNINGS AND %d RUN%s" % [nm, res.margin, "" if res.margin == 1 else "S"]
	if res.by == "runs":
		return "%s WIN BY %d RUN%s" % [nm, res.margin, "" if res.margin == 1 else "S"]
	return "%s WIN BY %d WICKET%s" % [nm, res.margin, "" if res.margin == 1 else "S"]

func _pom(res: Dictionary) -> Dictionary:
	var pts := {}  # "side|i" -> points
	var add := func(side: int, i: int, v: float) -> void:
		var k := "%d|%d" % [side, i]
		pts[k] = pts.get(k, 0.0) + v
	for n in s.inn:
		if n.so or n.synthetic:
			continue
		for i in 11:
			var bc: Dictionary = n.bc[i]
			if bc.balls > 0:
				var v: float = bc.runs + bc.fours * 0.5 + bc.sixes
				if bc.balls >= 10 and bc.runs * 100.0 / bc.balls >= 150.0:
					v += 5.0
				if bc.runs >= 50:
					v += 8.0
				add.call(n.bat, i, v)
			var wc: Dictionary = n.wc[i]
			if wc.balls > 0:
				add.call(n.bowl, i, wc.wkts * 22.0 + wc.dots * 0.4 + wc.maidens * 8.0 - wc.runs * 0.12)
		for k in n.fstats:
			var f: Dictionary = n.fstats[k]
			add.call(n.bowl, int(k), f.ct * 6.0 + f.ro * 9.0 + f.st * 8.0)
	var winner: int = res.get("winner", -1)
	var best := {}
	var best_pts := -1e9
	for k in pts:
		var sp: PackedStringArray = String(k).split("|")
		var side := int(sp[0])
		var total: float = pts[k] + (6.0 if side == winner else 0.0)
		if total > best_pts:
			best_pts = total
			var p: Dictionary = s.teams[side].xi[int(sp[1])]
			best = {"side": side, "i": int(sp[1]), "name": p.name, "team": s.teams[side].abbr, "pts": total}
	return best

# ---------------------------------------------------------------------------------- AI plumbing
func ai_prepare() -> void:
	## Lets the AI make any decisions it owns before the next ball: bowler choice and field.
	var inn := cur()
	if s.phase != "play" or inn.done:
		return
	if s.user != inn.bowl or (focus_mode() and not captain_mode()):          # in focus mode the AI captain also runs the user's side, unless the person is the captain
		if inn.bowler < 0:
			var fp := _focus_bowler_pick()
			set_bowler(fp if fp >= 0 else AI.choose_bowler(self))
		if inn.field_stale:
			set_field(AI.choose_field(self))

static var ai_substitutions := 0     ## read by tests: an AI delivery that had to be repaired is an AI bug and must stay at 0

func _legalise(dv: Dictionary) -> Dictionary:
	## AI-side convenience only. The player's actions go through play_ball unrepaired and are refused if illegal.
	if cur().bowler >= 0 and valid_delivery(dv) and LINES.has(dv.get("line", "stumps")) and TACTICS.has(dv.get("tactic", "none")):
		return dv
	ai_substitutions += 1
	var out := {"line": "stumps", "tactic": "none", "type": ""}
	if cur().bowler >= 0:
		for d in deliveries(cur().bowler):
			if d.ok:
				out["type"] = d.type
				break
	return out

func step_user_bat(intent: int) -> Dictionary:
	ai_prepare()
	var dv := _legalise(AI.choose_delivery(self))
	return play_ball(intent, dv)

func step_user_bowl(dv: Dictionary) -> Dictionary:
	ai_prepare()
	var intent := AI.choose_intent(self)
	return play_ball(intent, dv)

func step_ai(fast: bool = false) -> Dictionary:
	if fast:
		return step_quick()
	ai_prepare()
	var inn := cur()
	var intent := AI.choose_intent(self)
	var dv := _legalise(AI.choose_delivery(self))
	return play_ball(intent, dv)


func step_quick() -> Dictionary:
	## Heuristic AI-vs-AI step (no look-ahead) for background fixtures.
	var inn := cur()
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(s.seed) * 17 + int(s.ball_counter) * 313 + 7) & 0x7fffffffffff
	if inn.bowler < 0:
		set_bowler(AI.quick_bowler(self, rng))
	if inn.field_stale:
		set_field(AI.quick_field(self))
	return play_ball(AI.quick_intent(self, rng), _legalise(AI.quick_delivery(self, rng)))

# ---------------------------------------------------------------------------------- scenarios
func setup_scenario(sc: Dictionary) -> void:
	## Challenge scenarios start mid-match. Pre-scenario runs are carried forward as a labelled bucket
	## ("pre") so scorecard invariants still hold and nothing is fabricated at batter level.
	var user: int = s.user
	var rules: Dictionary = s.rules
	s.scenario = sc.id
	s.inn.clear()
	s.toss = {"winner": user, "coin": "-", "call": "-", "elected": "scenario"}
	if sc.mode == "super":
		var syn0 := _synthetic(1 - user, user, 150, 6, rules)
		var syn1 := _synthetic(user, 1 - user, 150, 7, rules)
		syn1.target = 151
		s.inn.append(syn0)
		s.inn.append(syn1)
		s.cur = 1
		s.main_rules = rules
		s.phase = "break"
		s.pending_super = true
		s.result = {}
		# Make the user bat first in the super over regardless of side: team batting second bats first.
		s.inn[1].bat = user
		s.inn[1].bowl = 1 - user
		s.inn[0].bat = 1 - user
		s.inn[0].bowl = user
		continue_after_break()
		return
	var need: int = sc.target_runs
	var balls_left: int = sc.balls_left
	var maxb: int = rules.overs * 6
	var elapsed: int = maxb - balls_left
	var done_runs: int = sc.get("runs_done", int(round(7.6 * elapsed / 6.0)))
	var target: int = done_runs + need
	var chaser: int = user if sc.mode == "chase" else 1 - user
	var setter: int = 1 - chaser
	var first := _synthetic(setter, chaser, target - 1, 7, rules)
	s.inn.append(first)
	var inn := _new_innings(chaser, setter, rules, target)
	s.inn.append(inn)
	s.cur = 1
	var wd: int = sc.wk_down
	for i in wd:
		inn.bc[i].state = "out"
		inn.bc[i].how = "out earlier"
	for i in range(wd, wd + 2):
		inn.bc[i].state = "in"
	inn.striker = wd
	inn.non = wd + 1
	inn.next = wd + 2
	inn.wkts = wd
	inn.runs = done_runs
	inn.extras.pre = done_runs
	inn.balls = elapsed
	inn.part = {"a": wd, "b": wd + 1, "runs": 0, "balls": 0}
	inn.fow = []
	for i in wd:
		inn.fow.append({"runs": int(done_runs * (i + 1) / float(wd + 2)), "wkts": i + 1, "i": i, "over": "-"})
	inn.overs = []
	for i in elapsed / 6 + 1:
		inn.overs.append([])
	inn.last_bowler = -1
	s.phase = "play"

func _synthetic(bat: int, bowl: int, runs: int, wkts: int, rules: Dictionary) -> Dictionary:
	var n := _new_innings(bat, bowl, rules, 0)
	n.runs = runs
	n.wkts = wkts
	n.balls = rules.overs * 6
	n.done = true
	n.synthetic = true
	n.end_reason = "overs"
	n.extras.pre = runs
	return n
