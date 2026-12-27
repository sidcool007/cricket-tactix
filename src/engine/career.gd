class_name Career
extends RefCounted
## Career world: four leagues of eight teams (Club, State, Franchise, International) that age, develop, retire and promote season after season.
## Pure data and rules, no UI. The user's season is an ordinary Tactix Cup played on the league's teams (see Game); this module builds the
## world, evolves it between seasons and moves teams up and down. Everything is deterministic from (seed, season).

const VERSION := 1
const LEVELS := [
	{"name": "Club League", "short": "CLUB", "tier": 52, "format": 10},
	{"name": "State League", "short": "STATE", "tier": 60, "format": 20},
	{"name": "Franchise League", "short": "FRANCHISE", "tier": 67, "format": 20},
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

static func create(kind: String, level: int, team_i: int, seed_v: int, diff: int) -> Dictionary:
	var levels: Array = []
	for l in 4:
		levels.append(make_level(l, seed_v))
	var c := {"v": VERSION, "kind": kind, "seed": seed_v, "season": 1, "level": level, "user": team_i, "diff": diff, "levels": levels,
		"t": {}, "history": [], "prospects": [], "phase": "season", "trophies": 0, "player": {}}
	c.t = Tournament.create(team_i, diff, seed_v + 1)
	c.t["overs"] = int(LEVELS[level].format)
	return c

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

static func new_youth(team: Dictionary, role: String, slot: int, gen: int, level: int, rng: RandomNumberGenerator) -> Dictionary:
	## A teenager for an empty squad slot: a little below his team's level now, with a high potential.
	var td := {"id": team.id, "region": team.region, "tier": float(team.tier) - 7.0, "exact": true}
	var used := {}
	for p in team.squad:
		used[String(p.name)] = true
		used["s:" + String(p.name).split(" ")[-1]] = true
	var y := Content.gen_player(rng, td, role, slot, used, range(1, 99))
	y["age"] = rng.randi_range(17, 19)
	y["gen"] = gen
	y["id"] = "%s%02dg%d" % [team.id, slot, gen]
	y["pot"] = clampi(Pl.overall(y) + rng.randi_range(8, 20), 40, 97)
	return y

static func rollover(c: Dictionary) -> Dictionary:
	## Between seasons: everyone ages and develops, veterans retire and are replaced by youth. Returns {"retired": [names of the user's team]}.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 31 + int(c.season) * 7919
	var retired_user: Array = []
	for l in 4:
		for ti in c.levels[l].size():
			var team: Dictionary = c.levels[l][ti]
			var gen := int(team.get("gen", 0)) + 1
			team["gen"] = gen
			for k in team.squad.size():
				var p: Dictionary = team.squad[k]
				develop(p, rng)
				var age := int(p.age)
				var retire := age >= 39 or (age >= 36 and rng.randf() < 0.45 + 0.1 * float(age - 36))
				if retire:
					if l == c.level and ti == c.user:
						retired_user.append("%s (%d)" % [p.name, age])
					team.squad[k] = new_youth(team, String(p.role), k, gen, l, rng)
			team["tier"] = _mean_overall(team)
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

static func replaceable(team: Dictionary) -> int:
	## The squad member a new signing would replace: the weakest of the oldest players (never the only keeper).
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
	var slot := replaceable(team)
	if slot < 0:
		return {}
	var incoming: Dictionary = c.prospects[prospect_i]
	var leaving: Dictionary = team.squad[slot]
	incoming["role"] = leaving.role if leaving.role == "WK" else incoming.role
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
	## Called when the user's Cup is over. Records the season, moves the top two up and the bottom two down (only where a league exists above
	## or below), evolves the world and prepares the next season. Returns a summary for the screen.
	var t: Dictionary = c.t
	var table: Array = Tournament.table(t)
	var rank := 1
	for i in table.size():
		if int(table[i].team) == int(c.user):
			rank = i + 1
	var champion: bool = int(t.champion) == int(c.user)
	var level: int = c.level
	var promoted: bool = (rank <= 2 or champion) and level < 3
	var relegated: bool = rank >= 7 and level > 0 and not promoted
	var summary := {"season": c.season, "level": level, "rank": rank, "champion": champion, "promoted": promoted, "relegated": relegated,
		"team": String(user_team(c).name), "moves": []}
	if champion:
		c.trophies = int(c.trophies) + 1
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
	summary["new_level"] = c.level
	c.history.append({"season": c.season, "level": level, "rank": rank, "champion": champion, "team": summary.team, "promoted": promoted, "relegated": relegated})
	var ro := rollover(c)
	summary["retired"] = ro.retired
	c.season = int(c.season) + 1
	c.prospects = make_prospects(c)
	c.t = {}
	c.phase = "offseason"
	return summary

static func start_season(c: Dictionary) -> void:
	c.t = Tournament.create(int(c.user), int(c.diff), int(c.seed) + 1 + int(c.season) * 7)
	c.t["overs"] = int(LEVELS[int(c.level)].format)
	c.phase = "season"

static func fixture_tag(t: Dictionary, f: Array) -> String:
	if t.stage == "league":
		return "L"
	for p in t.playoffs:
		if p[0] == f[0] and p[1] == f[1]:
			return p[2]
	return "F"

static func sim_season(c: Dictionary) -> void:
	## Plays every fixture of the user's season with the quick AI (what the SIM THIS MATCH button does, for all of them). Used by tests and the dev hook.
	var t: Dictionary = c.t
	var teams: Array = c.levels[c.level]
	var guard := 0
	while t.stage != "done" and guard < 60:
		guard += 1
		var f := Tournament.user_fixture(t)
		if f.is_empty():
			Tournament.advance(t, teams)
			continue
		var tag := fixture_tag(t, f)
		var res := Tournament.sim_fixture(t, f[0], f[1], "%s%d" % [tag, t.round], teams)
		if tag != "L" and res.winner < 0:
			res.winner = f[0]
		Tournament.record(t, tag, f[0], f[1], res)
		Tournament.advance(t, teams)
		var g2 := 0
		while t.stage in ["semi", "final"] and not Tournament.user_alive(t) and g2 < 4:
			g2 += 1
			Tournament.advance(t, teams)

