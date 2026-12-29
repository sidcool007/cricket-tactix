class_name Career
extends RefCounted
## Career world: four leagues of eight teams (Club, State, Franchise, International) that age, develop, retire and promote season after season.
## Pure data and rules, no UI. The user's season is an ordinary Tactix Cup played on the league's teams (see Game); this module builds the
## world, evolves it between seasons and moves teams up and down. Everything is deterministic from (seed, season).

const VERSION := 1
const LEVELS := [
	{"name": "Club League", "short": "CLUB", "tier": 51, "format": 10},
	{"name": "State League", "short": "STATE", "tier": 58, "format": 20},
	{"name": "Franchise League", "short": "FRANCHISE", "tier": 64, "format": 20},
	{"name": "International", "short": "INTERNATIONAL", "tier": 73, "format": 20},
]
const TIER_OFFSETS := [3.0, 2.0, 1.0, 0.5, -0.5, -1.0, -2.0, -3.0]
# Invented place names. Real club, state or franchise names can be typed in with the roster editor.
const CLUBS := [["Harbour Rovers", "wa"], ["Millbrook CC", "eu"], ["Red Fort Eleven", "sa"], ["Riverside Wanderers", "oc"], ["Coral Bay Strikers", "ca"], ["Highland Foxes", "pc"], ["Baobab Park CC", "af"], ["Lotus Lane XI", "bd"]]
const STATES := [["Northern Plains", "sa"], ["Southern Cross", "oc"], ["Eastern Marches", "eu"], ["Western Dunes", "wa"], ["Lakeland", "af"], ["Delta Region", "bd"], ["Island Province", "ca"], ["Alpine Valley", "pc"]]
const FRANCHISES := [["Metro Meteors", "sa"], ["Capital Chargers", "eu"], ["Sunrise Sultans", "wa"], ["Golden Gators", "ca"], ["Steel City Hammers", "oc"], ["Savanna Spears", "af"], ["Bayview Buccaneers", "pc"], ["Monsoon Mavericks", "bd"]]
const COLORS := [["D32F2F", "FFFFFF"], ["1565C0", "FFEB3B"], ["2E7D32", "FFFFFF"], ["F9A825", "212121"], ["6A1B9A", "FFD54F"], ["00838F", "FFFFFF"], ["EF6C00", "212121"], ["37474F", "FF8A65"]]
const ROLES := ["BAT", "BAT", "BAT", "BAT", "BAT", "WK", "AR", "AR", "AR", "BOWL", "BOWL", "BOWL", "BOWL", "BOWL", "BOWL"]

static func level_def(level: int, i: int) -> Dictionary:
	var src: Array = [CLUBS, STATES, FRANCHISES][level]
	var cs: Array = COLORS[(i + level * 3) % COLORS.size()]
	return {"id": "L%d%s" % [level, char(65 + i)], "name": src[i][0], "region": src[i][1], "tier": float(LEVELS[level].tier) + TIER_OFFSETS[i] * 1.2, "exact": true,
		"c1": cs[0], "c2": cs[1], "bio": "%s side with a long memory." % LEVELS[level].name, "abbr": String(src[i][0]).left(3).to_upper()}

static func make_level(level: int, seed_v: int) -> Array:
	var out: Array = []
	if level == 3:
		for i in 8:
			var t := Content.make_team(i)
			t["gen"] = 0
			out.append(t)
		return out
	for i in 8:
		var t := Content.make_team_def(level_def(level, i), seed_v + level * 100003 + i * 7919)
		out.append(t)
	return out

static func create_player(team: Dictionary, spec: Dictionary, seed_v: int) -> Dictionary:
	## The person's own cricketer: a teenager a little below his club's level with a high potential, in the style he chose.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7 + 3
	var role := String(spec.get("role", "BAT"))
	var td := {"id": team.id, "region": team.region, "tier": float(team.tier) - 6.0, "exact": true}
	if role in ["BOWL", "AR"]:
		td["force_kind"] = String(spec.get("kind", "medium"))
	else:
		td["force_kind"] = ""
	td["force_hand"] = String(spec.get("hand", "R"))
	var p := Content.gen_player(rng, td, role, 0, {}, range(1, 99))
	p["name"] = Roster.clean(String(spec.get("name", "")), Roster.MAX_NAME) if Roster.clean(String(spec.get("name", "")), Roster.MAX_NAME) != "" else "Your Cricketer"
	p["id"] = ME
	p["age"] = 18
	p["pot"] = clampi(Pl.overall(p) + rng.randi_range(18, 26), 60, 94)
	return p

static func place_player(c: Dictionary, level: int, team_i: int, p: Dictionary) -> void:
	## Puts the person's player in a team, replacing the weakest player of the same role (the only keeper is never replaced by a non-keeper).
	var team: Dictionary = c.levels[level][team_i]
	var slot := -1
	var worst := 999
	for i in team.squad.size():
		var q: Dictionary = team.squad[i]
		if String(q.id) == ME:
			continue
		var same: bool = String(q.role) == String(p.role)
		var o := Pl.overall(q) + (0 if same else 40)
		if o < worst:
			worst = o
			slot = i
	team.squad[slot] = p
	c.level = level
	c.user = team_i

static func xi_for(team: Dictionary) -> Array:
	## The default XI with the person's player guaranteed a place (replacing the weakest of the others) and a batting position that suits his role:
	## batters, keepers and all-rounders at number three, bowlers at number eight. Otherwise a lower-order player might never bat.
	var xi: Array = _xi_with_me(team)
	var at := -1
	for j in xi.size():
		if String(team.squad[xi[j]].id) == ME:
			at = j
	if at < 0:
		return xi
	var role := String(team.squad[xi[at]].role)
	var target: int = {"BAT": 2, "WK": 2, "AR": 2, "BOWL": 7}.get(role, at)
	var me_i: int = xi[at]
	xi.remove_at(at)
	xi.insert(clampi(target, 0, xi.size()), me_i)
	return xi

static func _xi_with_me(team: Dictionary) -> Array:
	var xi: Array = Content.default_xi(team)
	for i in team.squad.size():
		if String(team.squad[i].id) == ME and not xi.has(i):
			var worst := -1
			var wo := 999
			for j in xi.size():
				var q: Dictionary = team.squad[xi[j]]
				if q.role == "WK" and String(team.squad[i].role) != "WK":
					continue
				var o := Pl.overall(q)
				if o < wo:
					wo = o
					worst = j
			xi[worst] = i
			return Content.auto_order(team, xi)
	return xi

static func empty_stats() -> Dictionary:
	return {"matches": 0, "runs": 0, "balls": 0, "outs": 0, "fours": 0, "sixes": 0, "wkts": 0, "wruns": 0, "wballs": 0, "best_runs": 0, "best_fig": "", "pts": 0.0}

static func add_stats(dst: Dictionary, src: Dictionary) -> void:
	for k in ["matches", "runs", "balls", "outs", "fours", "sixes", "wkts", "wruns", "wballs"]:
		dst[k] = int(dst.get(k, 0)) + int(src.get(k, 0))
	dst["pts"] = float(dst.get("pts", 0.0)) + float(src.get("pts", 0.0))
	dst["best_runs"] = maxi(int(dst.get("best_runs", 0)), int(src.get("best_runs", 0)))
	var bf := String(dst.get("best_fig", ""))
	var sf := String(src.get("best_fig", ""))
	if sf != "" and (bf == "" or better_figures(sf, bf)):
		dst["best_fig"] = sf

static func better_figures(a: String, b: String) -> bool:
	var aw := int(a.split("/")[0])
	var ar := int(a.split("/")[1])
	var bw := int(b.split("/")[0])
	var br := int(b.split("/")[1])
	return aw > bw or (aw == bw and ar < br)

# Per format: what a match is worth against a T20 one (a long match gives more runs and wickets), the strike rate and the economy of an ordinary day,
# and the balls of a simulated spell. A call-up bar is the same for every format because the points are brought to the same scale.
const FMT_PTS := {"T5": [1.0, 120.0, 7.5, 12], "T10": [1.0, 120.0, 7.5, 12], "T20": [1.0, 120.0, 7.5, 12], "H100": [1.0, 125.0, 8.4, 10], "ODI": [0.62, 88.0, 5.6, 30], "TEST": [0.40, 55.0, 3.1, 42]}

static func match_points(st: Dictionary, fmt: String = "T20") -> float:
	## One number for how a match went for the person's player: runs (quicker is worth more), wickets, and a penalty for expensive overs. Brought to
	## the T20 scale for the format played (FMT_PTS).
	var f: Array = FMT_PTS.get(fmt, FMT_PTS["T20"])
	var sr_factor := 1.0
	if int(st.balls) >= 6:
		sr_factor = clampf(float(st.runs) * 100.0 / float(st.balls) / float(f[1]), 0.7, 1.4)
	var overs: float = float(st.wballs) / 6.0
	var costly: float = maxf(0.0, float(st.wruns) - float(f[2]) * overs) * 0.4
	return (float(st.runs) * sr_factor + 22.0 * float(st.wkts) - costly) * float(f[0])

static func stats_from_match(m: CricketMatch) -> Dictionary:
	## The person's player's match, read from the finished match's cards.
	var out := empty_stats()
	for ti in 2:
		var xi: Array = m.s.teams[ti].xi
		for i in xi.size():
			if String(xi[i].id) != ME:
				continue
			out["matches"] = 1
			for inn in m.s.inn:
				if inn.synthetic or inn.so:
					continue
				if inn.bat == ti:
					var bc: Dictionary = inn.bc[i]
					out["runs"] += int(bc.runs)
					out["balls"] += int(bc.balls)
					out["fours"] += int(bc.fours)
					out["sixes"] += int(bc.sixes)
					if String(bc.state) == "out":
						out["outs"] += 1
					out["best_runs"] = maxi(int(out.best_runs), int(bc.runs))
				if inn.bowl == ti:
					var wc: Dictionary = inn.wc[i]
					out["wballs"] += int(wc.balls)
					out["wruns"] += int(wc.runs)
					out["wkts"] += int(wc.wkts)
					if int(wc.balls) > 0:
						out["best_fig"] = "%d/%d" % [int(wc.wkts), int(wc.runs)]
	out["pts"] = match_points(out, Rules.format_of(m.s.main_rules))
	return out

static func stats_from_lines(lines: Array, fmt: String = "T20") -> Dictionary:
	## The same from a simulated fixture's summary lines (batting lines carry the player id, bowling lines "w:" + id).
	var out := empty_stats()
	var played := false
	for l in lines:
		var id := String(l.get("id", ""))
		if id == ME:
			played = true
			out["runs"] += int(l.get("runs", 0))
			out["balls"] += int(l.get("balls", 0))
			out["best_runs"] = maxi(int(out.best_runs), int(l.get("runs", 0)))
		elif id == "w:" + ME:
			played = true
			out["wkts"] += int(l.get("wkts", 0))
			out["wruns"] += int(l.get("wruns", 0))
			out["wballs"] += int(FMT_PTS.get(fmt, FMT_PTS["T20"])[3]) if int(l.get("wkts", 0)) >= 0 else 0        # a simulated spell is summarised without balls: a typical spell of the format is the estimate
			out["best_fig"] = "%d/%d" % [int(l.get("wkts", 0)), int(l.get("wruns", 0))]
	if played:
		out["matches"] = 1
		out["pts"] = match_points(out, fmt)
	return out

static func record_stats(c: Dictionary, st: Dictionary) -> void:
	if String(c.kind) != "player" or int(st.get("matches", 0)) <= 0:
		return
	var pl: Dictionary = c.player
	if not pl.has("season"):
		pl["season"] = empty_stats()
	if not pl.has("career"):
		pl["career"] = empty_stats()
	add_stats(pl.season, st)
	add_stats(pl.career, st)
	var bl: Dictionary = pl.get("by_level", {})
	var key := str(int(c.level))                     # figures are kept per league: each team he plays for is judged on what he did there
	if not bl.has(key):
		bl[key] = empty_stats()
	add_stats(bl[key], st)
	pl["by_level"] = bl

static func create(kind: String, level: int, team_i: int, seed_v: int, diff: int) -> Dictionary:
	var levels: Array = []
	for l in 4:
		levels.append(make_level(l, seed_v))
	var c := {"v": VERSION, "kind": kind, "seed": seed_v, "season": 1, "level": level, "user": team_i, "diff": diff, "levels": levels,
		"t": {}, "history": [], "prospects": [], "phase": "season", "trophies": 0, "player": {}}
	c.t = Tournament.create(team_i, diff, seed_v + 1)
	c.t["overs"] = int(LEVELS[level].format)
	c["baseline"] = [level_mean(c, 0), level_mean(c, 1), level_mean(c, 2), level_mean(c, 3)]
	Standing.ensure(c)
	return c

const FOCI := {
	"POWER": ["power", "timing"], "TECHNIQUE": ["technique", "vs_pace", "vs_spin", "vs_short", "vs_yorker", "placement"],
	"BOWLING": ["pace", "spin", "accuracy", "control", "variation", "swing"], "FITNESS": ["stamina", "running", "agility", "throwing", "catching", "ground"],
	"MENTAL": ["temperament"]}
const CALL_UP := {"BAT": [24.0, 28.0, 32.0], "WK": [24.0, 28.0, 32.0], "AR": [20.0, 24.0, 28.0], "BOWL": [14.0, 17.0, 20.0]}     # average match points needed at Club, State, Franchise level to be called up
const DROP_BELOW := {"BAT": 8.0, "WK": 8.0, "AR": 6.0, "BOWL": 5.0}
const ME := "ME"

# ----------------------------------------------------------------------------------------------- injuries (managed by the assistant coach)
const INJURIES := [
	{"name": "hamstring strain", "min": 1, "max": 3, "w": 30.0, "pace": 1.6},
	{"name": "ankle sprain", "min": 1, "max": 3, "w": 25.0},
	{"name": "groin strain", "min": 2, "max": 4, "w": 18.0},
	{"name": "finger fracture", "min": 3, "max": 6, "w": 12.0},
	{"name": "shoulder strain", "min": 2, "max": 5, "w": 12.0, "bowl": 1.8},
	{"name": "back stress fracture", "min": 5, "max": 9, "w": 5.0, "pace": 3.5}]

static func injury_chance(p: Dictionary) -> float:
	## Per match played. Fast bowlers carry the most load, then all-rounders; fitter players are hurt less often.
	var base := 0.011
	if Pl.can_bowl(p) and p.role == "BOWL":
		base = 0.016 if Pl.is_spin(p) else 0.026
	elif p.role == "AR":
		base = 0.016
	return base * clampf(1.35 - float(p.a.get("stamina", 60)) / 100.0, 0.7, 1.2)

static func _pick_injury(p: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var ws: Array = []
	for inj in INJURIES:
		var w: float = inj.w
		if inj.has("pace") and Pl.can_bowl(p) and not Pl.is_spin(p):
			w *= float(inj.pace)
		if inj.has("bowl") and Pl.can_bowl(p):
			w *= float(inj.bowl)
		ws.append(w)
	var k := Resolver.sample_weights(ws, rng)
	var inj: Dictionary = INJURIES[k]
	return {"name": inj.name, "m": rng.randi_range(int(inj.min), int(inj.max))}

static func tick(c: Dictionary) -> Array:
	## One round of matches has been played in the user's league. Everyone injured gets a match closer to fitness, then the players who played may be
	## hurt. The assistant coach handles the rest on his own: the default XI never includes an injured player, and the captain is told what happened.
	var t: Dictionary = c.t
	var sig := "%d:%s:%d" % [int(t.get("round", 0)), String(t.get("stage", "")), t.results.size()]
	if String(c.get("tick_sig", "")) == sig:
		return []
	c["tick_sig"] = sig
	var n0: int = int(c.get("note_seq", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 131 + int(c.season) * 977 + t.results.size() * 17 + int(t.get("round", 0))
	var teams: Array = c.levels[int(c.level)]
	var item: Dictionary = Cal.active_item(c)
	var inj_w: float = 1.0 if (item.is_empty() or bool(item.get("main", true))) else 0.4      # a season now has several competitions: a side one carries less of the injury risk
	for ti in teams.size():
		var team: Dictionary = teams[ti]
		var mine: bool = ti == int(c.user)
		var xi_before: Array = Content.default_xi(team)
		if mine and c.has("last_xi") and typeof(c.last_xi) == TYPE_ARRAY and c.last_xi.size() == 11:
			xi_before = c.last_xi
		for p in team.squad:
			if Content.is_out(p):
				p.inj.m = int(p.inj.m) - 1
				if int(p.inj.m) <= 0:
					p.erase("inj")
					if mine:
						_note(c, "%s is fit again." % String(p.name))
		for i in xi_before:
			if int(i) < 0 or int(i) >= team.squad.size():
				continue
			var p: Dictionary = team.squad[i]
			if String(p.id) == ME or Content.is_out(p):
				continue
			if rng.randf() < injury_chance(p) * inj_w:
				p["inj"] = _pick_injury(p, rng)
				if mine:
					var repl := ""
					var xi_now: Array = Content.default_xi(team)
					for j in xi_now:
						if not xi_before.has(j):
							repl = String(team.squad[j].name)
					_note(c, "%s: %s, out for %d matches.%s" % [String(p.name), String(p.inj.name), int(p.inj.m), (" The assistant coach brings in %s." % repl) if repl != "" else ""])
	for n in Standing.after_round(c):          # the board, the fans and the squad react to the round just played
		_note(c, String(n))
	var fresh: Array = []
	var all_notes: Array = c.get("notes", [])
	var made: int = int(c.get("note_seq", 0)) - n0
	for k in range(maxi(all_notes.size() - made, 0), all_notes.size()):
		fresh.append(all_notes[k])
	return fresh

static func _note(c: Dictionary, text: String) -> void:
	var n: Array = c.get("notes", [])
	n.append(text)
	while n.size() > 12:
		n.pop_front()
	c["notes"] = n
	c["note_seq"] = int(c.get("note_seq", 0)) + 1

static func injured_list(team: Dictionary) -> Array:
	var out: Array = []
	for p in team.squad:
		if Content.is_out(p):
			out.append(p)
	out.sort_custom(func(a, b): return int(a.inj.m) > int(b.inj.m))
	return out

static func valid(c) -> bool:
	## The shape every career screen and the simulation rely on; a saved career that fails this is set aside, not opened.
	if typeof(c) != TYPE_DICTIONARY:
		return false
	for k in ["kind", "level", "levels", "user", "t", "season", "seed", "history"]:
		if not c.has(k):
			return false
	if not ["captain", "player"].has(c.kind) or typeof(c.levels) != TYPE_ARRAY or c.levels.size() != 4 or typeof(c.t) != TYPE_DICTIONARY:
		return false
	if typeof(c.level) != TYPE_INT or c.level < 0 or c.level > 3 or typeof(c.user) != TYPE_INT or c.user < 0 or c.user > 7:
		return false
	for lv in c.levels:
		if typeof(lv) != TYPE_ARRAY or lv.size() != 8:
			return false
		for t in lv:
			if typeof(t) != TYPE_DICTIONARY or not t.has("squad") or typeof(t.squad) != TYPE_ARRAY or t.squad.size() < 11:
				return false
	if c.kind == "player" and (not c.has("player") or typeof(c.player) != TYPE_DICTIONARY):
		return false
	return Standing.valid(c)

static func user_team(c: Dictionary) -> Dictionary:
	return c.levels[c.level][c.user]

# ------------------------------------------------------------------------------------------------ development
static func develop(p: Dictionary, rng: RandomNumberGenerator) -> void:
	## One year older: young players grow towards their potential, prime players hold, veterans decline (pace and fitness first).
	p["age"] = int(p.age) + 1
	var age := int(p.age)
	var ovr := float(Pl.overall(p))
	var g := 0.0
	if age <= 25:
		g = clampf((float(p.pot) - ovr) * rng.randf_range(0.2, 0.45), 0.0, 6.5)
	elif age <= 30:
		g = rng.randfn(0.3, 0.9)
	elif age <= 34:
		g = -rng.randf_range(0.2, 1.6)
	else:
		g = -rng.randf_range(1.0, 3.2)
	var a: Dictionary = p.a
	for k in a:
		if k in ["keeping", "aggression"] and not (k == "keeping" and p.role == "WK"):
			continue
		var d := g + rng.randfn(0.0, 0.8)
		if age >= 31 and k in ["pace", "stamina", "running", "agility", "throwing"]:
			d -= 0.45 * float(age - 30)
		if int(a[k]) <= 20 and d < 0.0:
			continue            # a skill the player does not have does not decay
		a[k] = clampi(roundi(float(a[k]) + d), 18, 97)
	p["pot"] = maxi(int(p.pot), Pl.overall(p))

static func _me_role(c: Dictionary) -> String:
	for p in user_team(c).squad:
		if String(p.id) == ME:
			return String(p.role)
	return "BAT"

static func surname(name: String) -> String:
	## Everything after the first name ("Van Rooyen", not "Rooyen").
	var i := name.find(" ")
	return name.substr(i + 1) if i >= 0 else name

static func level_mean(c: Dictionary, l: int) -> float:
	var t := 0.0
	var n := 0
	for team in c.levels[l]:
		for p in team.squad:
			if String(p.id) != ME:
				t += float(Pl.overall(p))
				n += 1
	return t / maxf(float(n), 1.0)

static func rebalance(c: Dictionary) -> void:
	## Ratings must not drift: every league keeps the average standard it started with (young players grow and veterans decline, but the league
	## as a whole does not inflate). The person's own cricketer is never adjusted, so he can outgrow the league he plays in.
	if not c.has("baseline"):          # a career saved before this existed: its standard is the one it has now
		c["baseline"] = [level_mean(c, 0), level_mean(c, 1), level_mean(c, 2), level_mean(c, 3)]
		return
	for l in 4:
		var d: float = float(c.baseline[l]) - level_mean(c, l)
		if absf(d) < 0.5:
			continue
		var shift := roundi(d)
		for team in c.levels[l]:
			for p in team.squad:
				if String(p.id) == ME:
					continue
				for k in p.a:
					if int(p.a[k]) > 20:
						p.a[k] = clampi(int(p.a[k]) + shift, 18, 97)
				p["pot"] = maxi(int(p.pot), Pl.overall(p))

static func ensure_bowling(team: Dictionary) -> void:
	## A squad must be able to bowl its overs: at least seven players with a usable bowling rating. Bowlers and all-rounders who have fallen
	## below it get their bowling lifted to the floor (an old player keeps a trade, not a hole in the attack).
	var floor_ovr := 44
	var cands: Array = []
	for p in team.squad:
		if (p.role == "BOWL" or p.role == "AR") and Pl.can_bowl(p):
			cands.append(p)
	for p in cands:
		var deficit := floor_ovr - Pl.bowl_ovr(p)
		if deficit > 0:
			for k in ["pace", "spin", "accuracy", "control", "variation", "swing"]:
				if int(p.a[k]) > 20:
					p.a[k] = clampi(int(p.a[k]) + deficit + 1, 18, 97)
			p["pot"] = maxi(int(p.get("pot", 0)), Pl.overall(p))

static func apply_focus(p: Dictionary, focus: String) -> void:
	if not FOCI.has(focus):
		return
	for k in FOCI[focus]:
		if int(p.a[k]) > 20:
			p.a[k] = clampi(int(p.a[k]) + 2, 18, 97)

static func move_player(c: Dictionary, new_level: int) -> void:
	## A call-up or a drop: the person's player leaves his team (a teenager takes the place) and joins a team in the new league.
	var old: Dictionary = user_team(c)
	var p: Dictionary = {}
	var slot := -1
	for i in old.squad.size():
		if String(old.squad[i].id) == ME:
			p = old.squad[i]
			slot = i
	if p.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 5 + int(c.season) * 211
	old.squad[slot] = new_youth(old, String(p.role), slot, 200 + int(c.season), int(c.level), rng)
	var dest: int = rng.randi() % 8
	place_player(c, new_level, dest, p)

static func new_youth(team: Dictionary, role: String, slot: int, gen: int, level: int, rng: RandomNumberGenerator) -> Dictionary:
	## A teenager for an empty squad slot: a little below his team's level now, with a high potential.
	var td := {"id": team.id, "region": team.region, "tier": float(team.tier) - 7.0, "exact": true}
	var used := {}
	for p in team.squad:
		used[String(p.name)] = true
		used["s:" + surname(String(p.name))] = true
	var y := Content.gen_player(rng, td, role, slot, used, range(1, 99))
	y["age"] = rng.randi_range(17, 19)
	y["gen"] = gen
	y["id"] = "%s%02dg%d" % [team.id, slot, gen]
	if role == "BOWL" or role == "AR":
		var one := {"squad": [y]}
		ensure_bowling(one)
	y["pot"] = clampi(Pl.overall(y) + rng.randi_range(8, 20), 40, 97)
	return y

static func rollover(c: Dictionary) -> Dictionary:
	## Between seasons: everyone ages and develops, veterans retire and are replaced by youth. Returns {"retired": [names of the user's team]}.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 31 + int(c.season) * 7919
	var retired_user: Array = []
	var mine_ids := {String(user_team(c).id): true}          # every team the person works for (a coach may have a club and a country)
	for post in c.get("posts", []):
		mine_ids[String(post.team)] = true
	for l in 4:
		for ti in c.levels[l].size():
			var team: Dictionary = c.levels[l][ti]
			var gen := int(team.get("gen", 0)) + 1
			team["gen"] = gen
			for k in team.squad.size():
				var p: Dictionary = team.squad[k]
				var mine: bool = String(p.id) == ME and String(c.kind) == "player"
				if mine:
					apply_focus(p, String(c.player.get("focus", "")))      # a season of the training you chose
				develop(p, rng)
				if Content.is_out(p):                    # the off-season is time to heal: six matches' worth
					p.inj.m = int(p.inj.m) - 6
					if int(p.inj.m) <= 0:
						p.erase("inj")
				var age := int(p.age)
				var retire := not mine and (age >= 39 or (age >= 36 and rng.randf() < 0.45 + 0.1 * float(age - 36)))
				if retire:
					if mine_ids.has(String(team.id)):
						retired_user.append("%s (%d)" % [p.name, age])
					team.squad[k] = new_youth(team, String(p.role), k, gen, l, rng)
	for l1 in 4:
		for team1 in c.levels[l1]:
			ensure_bowling(team1)                   # first the floor, then the standard is restored around it
	rebalance(c)
	for l2 in 4:
		for team2 in c.levels[l2]:
			ensure_bowling(team2)
			team2["tier"] = _mean_overall(team2)
	return {"retired": retired_user}

static func _mean_overall(team: Dictionary) -> float:
	var xi: Array = Content.default_xi(team)
	var t := 0.0
	for i in xi:
		t += float(Pl.overall(team.squad[i]))
	return t / xi.size()

static func strength(team: Dictionary) -> float:
	return _mean_overall(team)

# ------------------------------------------------------------------------------------------------ prospects
static func make_prospects(c: Dictionary) -> Array:
	## Three academy prospects offered to the user after each season: young, unfinished, with different potential.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 17 + int(c.season) * 104729
	var team: Dictionary = user_team(c)
	var out: Array = []
	for i in 3:
		var role: String = ["BAT", "BOWL", "AR"][(i + int(c.season)) % 3]
		var y := new_youth(team, role, 90 + i, 100 + int(c.season) * 3 + i, int(c.level), rng)
		y["id"] = "%s-P%d-%d" % [team.id, int(c.season), i]
		out.append(y)
	return out

static func replaceable(team: Dictionary, role: String = "") -> int:
	## The squad member a new signing would replace: the weakest of the oldest players of the same role (never the only keeper), so the
	## balance of the squad (batters, bowlers, all-rounders) cannot be eroded by signings. With no player of that role, any role.
	var best := -1
	if role != "" and role != "WK":
		best = replaceable_in(team, role)
		if best >= 0:
			return best
	return replaceable_in(team, "")

static func replaceable_in(team: Dictionary, role: String) -> int:
	var best := -1
	var score := -INF
	var keepers := 0
	for p in team.squad:
		if p.role == "WK":
			keepers += 1
	for i in team.squad.size():
		var p: Dictionary = team.squad[i]
		if p.role == "WK" and keepers <= 1:
			continue
		if role != "" and String(p.role) != role:
			continue
		if String(p.id) == ME:
			continue
		var s: float = float(int(p.age)) * 1.2 - float(Pl.overall(p)) + (6.0 if int(p.pot) <= Pl.overall(p) else 0.0)
		if s > score:
			score = s
			best = i
	return best

static func sign(c: Dictionary, prospect_i: int) -> Dictionary:
	## Signs one prospect for the user's team; returns {"in": name, "out": name} or {} if impossible. The squad stays at 15.
	if prospect_i < 0 or prospect_i >= c.prospects.size():
		return {}
	var team: Dictionary = user_team(c)
	var incoming: Dictionary = c.prospects[prospect_i]
	var slot := replaceable(team, String(incoming.role))
	if slot < 0:
		return {}
	var leaving: Dictionary = team.squad[slot]
	team.squad[slot] = incoming
	c.prospects = []
	return {"in": String(incoming.name), "out": String(leaving.name)}

# ------------------------------------------------------------------------------------------------ promotion
static func ranking_for_other_level(c: Dictionary, level: int) -> Array:
	## Final order of the AI-only leagues: strength-weighted results of a full round robin (instant, deterministic).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 13 + int(c.season) * 31 + level * 977
	var teams: Array = c.levels[level]
	var wins: Array = []
	var st: Array = []
	for t in teams:
		wins.append(0.0)
		st.append(strength(t))
	for i in 8:
		for j in range(i + 1, 8):
			var pi := 1.0 / (1.0 + exp(-(st[i] - st[j]) / 4.0))
			if rng.randf() < pi:
				wins[i] += 1.0
			else:
				wins[j] += 1.0
	var order: Array = range(8)
	order.sort_custom(func(a, b): return wins[a] > wins[b] or (wins[a] == wins[b] and st[a] > st[b]))
	return order

static func finish_season(c: Dictionary) -> Dictionary:
	## Called when the Cup of the active post is over. Records it, lets the board judge it, moves teams between the domestic leagues (the top two
	## up, the bottom two down; the country league is closed) and then either starts the coach's next Cup (a coach with a club and a country plays
	## both in one season) or, when the season is done, evolves the world and makes the off-season's job offers. Returns a summary for the screen.
	if Cal.exists(c) and not bool(c.cal.get("closed", false)):
		Cal.close_season(c)                              # the side competitions are judged once, then each league's Cup in turn
	var t: Dictionary = c.t
	var table: Array = Tournament.table(t)
	var rank := 1
	for i in table.size():
		if int(table[i].team) == int(c.user):
			rank = i + 1
	var champion: bool = int(t.champion) == int(c.user)
	var level: int = c.level
	var is_player: bool = String(c.kind) == "player"         # in a player career the person moves between leagues, not his team
	var promoted: bool = (rank <= 2 or champion) and level < 2 and not is_player          # the country league is closed: nobody enters or leaves it
	var relegated: bool = rank >= 7 and level > 0 and level < 3 and not promoted and not is_player
	var summary := {"season": c.season, "level": level, "rank": rank, "champion": champion, "promoted": promoted, "relegated": relegated,
		"team": String(user_team(c).name), "moves": [], "slot": Standing.slot_of(level)}
	if champion:
		c.trophies = int(c.trophies) + 1
	if not is_player:
		summary["board"] = Standing.close_window(c, rank, champion, promoted, relegated)
	# league moves (the user's league ranking from the real table; the leagues around it from the quick ranking)
	var order_here: Array = []
	for r in table:
		order_here.append(int(r.team))
	var user0: int = int(c.user)
	var swaps: Array = []
	if promoted:
		swaps.append([level, level + 1])
	elif relegated:
		swaps.append([level - 1, level])
	for sw in swaps:
		var lo: int = sw[0]
		var hi: int = sw[1]
		var lo_order: Array = order_here if lo == level else ranking_for_other_level(c, lo)
		var hi_order: Array = order_here if hi == level else ranking_for_other_level(c, hi)
		for k in 2:
			var up_i: int = lo_order[k]                          # one of lo's best two goes up
			var down_i: int = hi_order[7 - k]                    # one of hi's worst two goes down
			var up_team: Dictionary = c.levels[lo][up_i]
			var down_team: Dictionary = c.levels[hi][down_i]
			c.levels[lo][up_i] = down_team
			c.levels[hi][down_i] = up_team
			summary.moves.append("%s up, %s down" % [up_team.name, down_team.name])
			if lo == level and up_i == user0 and promoted:
				c.user = down_i
				c.level = hi
			elif hi == level and down_i == user0 and relegated:
				c.user = up_i
				c.level = lo
	if is_player:
		var pl: Dictionary = c.player
		var bl: Dictionary = pl.get("by_level", {})
		var ss: Dictionary = bl.get(str(level), pl.get("season", empty_stats()) if (bl.is_empty() and c.windows.size() <= 1) else empty_stats())      # a season begun before figures were kept per league is one league's
		var avg: float = float(ss.pts) / maxf(float(ss.matches), 1.0)
		var role := String(_me_role(c))
		var has_next: bool = Cal.member_index(c, level + 1) >= 0
		var up: bool = int(ss.matches) >= 3 and level < 3 and not has_next and avg >= float(CALL_UP[role][level])
		var down: bool = int(ss.matches) >= 3 and level > 0 and avg < float(DROP_BELOW[role]) and not up
		summary["player"] = {"avg": avg, "stats": ss.duplicate(), "called_up": up, "dropped": down}
		summary["player"]["rep_delta"] = roundi(Standing.player_rep_after_season(c, avg, int(ss.matches), champion, up, down, level))
		var cap_res := Standing.close_cap_season(c, rank, champion, avg, int(ss.matches))
		if not cap_res.is_empty():
			summary["captain"] = cap_res
		var moves: Array = pl.get("moves", [])
		if up:
			moves.append([level, "up"])
		elif down:
			moves.append([level, "down"])
		pl["moves"] = moves
		if int(c.get("win", 0)) + 1 >= c.windows.size():                 # the last of his teams' Cups: now the moves happen
			for mv in moves:
				if String(mv[1]) == "up":
					Cal.add_member(c, int(mv[0]) + 1)
				else:
					Cal.remove_member(c, int(mv[0]))
			pl["moves"] = []
			Cal.point_at_primary(c)
			var handed := Standing.release_caps_not_here(c)
			if not handed.is_empty():
				summary["handed_over"] = handed
			pl["season"] = empty_stats()
			pl["by_level"] = {}
	summary["new_level"] = c.level
	c.history.append({"season": c.season, "level": level, "rank": rank, "champion": champion, "team": summary.team, "promoted": promoted or bool(summary.get("player", {}).get("called_up", false)),
		"relegated": relegated or bool(summary.get("player", {}).get("dropped", false)), "slot": String(summary.slot)})
	var left: Array = []
	if not is_player:
		var rng_u := RandomNumberGenerator.new()
		rng_u.seed = int(c.seed) * 47 + int(c.season) * 1291 + int(c.get("win", 0)) * 17
		left = Standing.release_unhappy(c, rng_u)
		summary["left"] = left
		var rev: Array = c.get("review", []) if int(c.get("win", 0)) > 0 else []
		rev.append({"slot": summary.slot, "team": summary.team, "level": level, "rank": rank, "champion": champion, "promoted": promoted, "relegated": relegated,
			"board": summary.board.duplicate(true), "left": left})
		c["review"] = rev
	if int(c.get("win", 0)) + 1 < c.windows.size():
		summary["window_done"] = true                       # one league's Cup is judged; the next team's is next, in the same season
		Standing.activate(c, int(c.win) + 1)
		return summary
	var ro := rollover(c)
	if is_player:
		c.player["focus"] = ""                 # the training chosen for this off-season has been applied by the rollover
		Cal.sync_me(c)
		var me: Dictionary = Cal._any_me(c)
		summary["player_age"] = int(me.get("age", 0))
		if int(me.get("age", 0)) >= 40:
			c.phase = "retired"
	summary["retired"] = ro.retired
	c.season = int(c.season) + 1
	if not is_player:
		_focus_primary(c)
		Standing.make_offers(c)
		c.windows = []
		c.win = 0
	elif c.phase != "retired":
		c.windows = []
		c.win = 0
		Standing.make_cap_offer(c)
	c.prospects = make_prospects(c) if not is_player else []
	c.t = {}
	c["cal"] = {}
	c.erase("cal_notes")
	if c.phase != "retired":
		c.phase = "offseason"
	return summary

static func _focus_primary(c: Dictionary) -> void:
	## Between seasons the squad, the academy and the tactics screens show the coach's main team: his domestic club, or his country if that is all he has.
	Standing.refresh_levels(c)
	var i := Standing.post_index(c, Standing.DOMESTIC)
	if i < 0:
		i = Standing.post_index(c, Standing.NATIONAL)
	if i < 0:
		return
	var ref := Standing.team_ref(c, String(c.posts[i].team))
	if not ref.is_empty():
		c.level = int(ref[0])
		c.user = int(ref[1])

static func start_season(c: Dictionary) -> bool:
	## Begins the season's Cup (the first of the coach's posts). False when a coach has no job: he must accept an offer first.
	if String(c.kind) != "player":
		return Standing.begin_season(c)
	Cal.ensure_members(c)
	c.phase = "season"
	c.erase("tick_sig")
	c.erase("last_xi")
	var ws: Array = []
	for m in Cal.members(c):
		ws.append(String(m.team))
	c["windows"] = ws
	c["win"] = 0
	Cal.build(c)
	var pm := Cal.primary(c)
	Cal.activate(c, Cal.main_index(c, String(c.levels[int(pm.level)][int(pm.team_i)].id)))
	Standing.cap_begin_season(c)
	return true

static func fixture_tag(t: Dictionary, f: Array) -> String:
	if t.stage == "league":
		return "L"
	for p in t.playoffs:
		if p[0] == f[0] and p[1] == f[1]:
			return p[2]
	return "F"

static func sim_whole_season(c: Dictionary) -> Array:
	## Plays every fixture of the season (every Cup of every team the person is with, in calendar order) with the quick AI and judges each league.
	## Returns the summaries, one per league.
	var out: Array = []
	var guard := 0
	sim_season(c)
	while String(c.phase) == "season" and guard < 6:
		guard += 1
		out.append(finish_season(c))
		if not bool(out.back().get("window_done", false)):
			break
	return out

static func _sim_one(c: Dictionary) -> void:
	var t: Dictionary = c.t
	var teams: Array = c.levels[c.level]
	var f := Tournament.user_fixture(t)
	if f.is_empty():
		Tournament.advance(t, teams)
		return
	var tag := fixture_tag(t, f)
	var res := Tournament.sim_fixture(t, f[0], f[1], "%s%d" % [tag, t.round], teams)
	if tag != "L" and res.winner < 0:
		res.winner = f[0]
	Tournament.record(t, tag, f[0], f[1], res)
	record_stats(c, stats_from_lines(res.get("lines", []), String(t.get("format", "T20"))))
	Tournament.advance(t, teams)
	var g2 := 0
	while t.stage in ["semi", "final"] and not Tournament.user_alive(t) and g2 < 4:
		g2 += 1
		Tournament.advance(t, teams)
	tick(c)

static func sim_season(c: Dictionary) -> void:
	## Plays every fixture of the person's season with the quick AI (what the SIM THIS MATCH button does, for all of them): in calendar order, with a
	## clash going to the team of higher duty. Used by tests and the dev hook.
	var guard := 0
	if Cal.exists(c):
		while guard < 600:
			guard += 1
			var i := Cal.next_item(c)
			if i < 0:
				break
			Cal.activate(c, i)
			_sim_one(c)
		return
	while c.t.stage != "done" and guard < 60:
		guard += 1
		_sim_one(c)
