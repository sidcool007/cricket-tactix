class_name Cal
extends RefCounted
## The season calendar. A season is 40 weeks. Every competition a person's teams play in has its fixtures placed in weeks, and a person can only be in one
## place in a week: when two of his teams play in the same week the one with the higher duty (country, then league, then state, then club) gets him and the
## other plays without him (a stand-in captain, a stand-in in the XI; a coach's assistant takes the other side). Pure data and rules, no UI.
## Everything is deterministic from the career seed and the season. See docs/CALENDAR.md.

const WEEKS := 40
const DUTY := {"country": 4, "league": 3, "state": 2, "club": 1}
# id -> competition. "slots" are the weeks of the person's fixtures in it, in order: the league rounds, then the semi-final (if any), then the final.
const COMPS := {
	"club_t10": {"name": "Club T10 Blast", "level": 0, "fmt": "T10", "main": true, "rounds": 7, "po": "semis", "slots": [2, 3, 4, 5, 6, 7, 8, 9, 10]},
	"state_t20": {"name": "State T20 Trophy", "level": 1, "fmt": "T20", "main": true, "rounds": 7, "po": "semis", "slots": [3, 4, 5, 6, 7, 8, 9, 10, 11]},
	"state_odi": {"name": "State One-Day Cup", "level": 1, "fmt": "ODI", "main": false, "rounds": 4, "po": "final", "slots": [14, 15, 16, 17, 19]},
	"state_test": {"name": "State Championship", "level": 1, "fmt": "TEST", "main": false, "rounds": 3, "po": "final", "slots": [22, 25, 28, 31]},
	"fran_t20": {"name": "Franchise T20 League", "level": 2, "fmt": "T20", "main": true, "rounds": 7, "po": "semis", "slots": [4, 5, 6, 7, 8, 9, 10, 11, 12]},
	"fran_100": {"name": "Franchise Hundred", "level": 2, "fmt": "H100", "main": false, "rounds": 4, "po": "final", "slots": [16, 17, 18, 19, 21]},
	"intl_t20": {"name": "Nations T20 League", "level": 3, "fmt": "T20", "main": true, "rounds": 7, "po": "semis", "slots": [5, 6, 7, 8, 9, 10, 11, 12, 13]},
	"intl_odi": {"name": "Nations One-Day Series", "level": 3, "fmt": "ODI", "main": false, "rounds": 4, "po": "final", "slots": [14, 15, 16, 17, 19]},
	"intl_test": {"name": "Nations Test Series", "level": 3, "fmt": "TEST", "main": false, "rounds": 3, "po": "final", "slots": [21, 24, 27, 30]},
	"world_t20": {"name": "World T20 Championship", "level": 3, "fmt": "T20", "main": false, "rounds": 4, "po": "final", "slots": [33, 34, 35, 36, 37], "every": 2, "phase": 0},
	"world_odi": {"name": "World One-Day Championship", "level": 3, "fmt": "ODI", "main": false, "rounds": 4, "po": "final", "slots": [33, 34, 35, 36, 37], "every": 4, "phase": 1},
	"world_test": {"name": "World Test Championship", "level": 3, "fmt": "TEST", "main": false, "rounds": 3, "po": "final", "slots": [33, 35, 37, 39], "every": 4, "phase": 3},
}
const ORDER := ["club_t10", "state_t20", "state_odi", "state_test", "fran_t20", "fran_100", "intl_t20", "intl_odi", "intl_test", "world_t20", "world_odi", "world_test"]

static func slot_of_level(level: int) -> String:
	return ["club", "state", "league", "country"][clampi(level, 0, 3)]

static func duty_of(level: int) -> int:
	return int(DUTY[slot_of_level(level)])

static func comps_for(level: int, season: int) -> Array:
	## The competitions a team at this level plays in this season (the main league first).
	var out: Array = []
	for id in ORDER:
		var cf: Dictionary = COMPS[id]
		if int(cf.level) != level:
			continue
		if cf.has("every") and (season % int(cf.every)) != int(cf.phase):
			continue
		out.append(id)
	return out

# ------------------------------------------------------------------------------------------------ memberships
static func members(c: Dictionary) -> Array:
	## The teams the person works for or plays for this season: [{level, team_i, team}] lowest level first.
	var out: Array = []
	if String(c.kind) == "player":
		ensure_members(c)
		var mem: Array = c.get("player", {}).get("mem", [])
		for m in mem:
			out.append({"level": int(m.level), "team_i": int(m.team_i), "team": String(c.levels[int(m.level)][int(m.team_i)].id)})
	else:
		for post in c.get("posts", []):
			var ref := Standing.team_ref(c, String(post.team))
			if not ref.is_empty():
				out.append({"level": int(ref[0]), "team_i": int(ref[1]), "team": String(post.team)})
	out.sort_custom(func(a, b): return int(a.level) < int(b.level))
	return out

# ------------------------------------------------------------------------------------------------ building the season
static func build(c: Dictionary, adopt: bool = false) -> void:
	## Creates the season's Cups for every team the person is with, each with its place in the calendar. Called when a season starts.
	var items: Array = []
	var mems := members(c)
	for m in mems:
		var k := 0
		for id in comps_for(int(m.level), int(c.season)):
			var cf: Dictionary = COMPS[id]
			var sd: int = int(c.seed) + 1 + int(c.season) * 7 + (int(m.level) * 1013 if int(m.level) != int(mems[0].level) else 0) + k * 7919
			var t := Tournament.create(int(m.team_i), int(c.diff), sd, {"rounds": int(cf.rounds), "playoff": String(cf.po), "format": String(cf.fmt), "comp": id})
			if adopt and bool(cf.main) and int(m.level) == int(c.level) and int(m.team_i) == int(c.user) and typeof(c.get("t", null)) == TYPE_DICTIONARY and not c.t.is_empty():
				t = c.t                                    # a season already under way when the calendar was introduced keeps its Cup
				t["format"] = String(cf.fmt)
				t["comp"] = id
			t["overs"] = int(Rules.make(String(cf.fmt)).overs)
			items.append({"comp": id, "name": String(cf.name), "level": int(m.level), "team": String(m.team), "team_i": int(m.team_i), "fmt": String(cf.fmt), "main": bool(cf.main),
				"t": t, "absent": 0, "played": 0, "seen": 0, "log": []})
			k += 1
	c["cal"] = {"season": int(c.season), "items": items, "active": -1, "closed": false}

static func ensure_season(c: Dictionary) -> void:
	## Idempotent: a career saved before the calendar existed (or one just created) gets its season's calendar.
	if String(c.get("phase", "")) != "season":
		return
	if exists(c):
		rebind(c)
		return
	if String(c.kind) == "player":
		if typeof(c.get("player", null)) != TYPE_DICTIONARY or c.player.is_empty():
			return
		ensure_members(c)
	var ws: Array = []
	for m in members(c):
		ws.append(String(m.team))
	if ws.is_empty():
		return
	c["windows"] = ws
	build(c, true)
	var a := 0
	for i in c.cal.items.size():
		if bool(c.cal.items[i].main) and int(c.cal.items[i].level) == int(c.level) and int(c.cal.items[i].team_i) == int(c.user):
			a = i
	activate(c, a)

static func close_season(c: Dictionary) -> void:
	## Every Cup of the season is over. The side competitions are judged here (trophies, a little for the fans and the board); the leagues are judged
	## one by one by Career.finish_season, which starts with the first window.
	c.cal["closed"] = true
	var rev: Array = []
	for it in c.cal.items:
		if bool(it.main):
			continue
		var t: Dictionary = it.t
		var champion: bool = int(t.champion) == int(t.user)
		var rank := 1
		var tb := Tournament.table(t)
		for k in tb.size():
			if int(tb[k].team) == int(t.user):
				rank = k + 1
		if champion:
			c.trophies = int(c.trophies) + 1
		var delta: float = 6.0 if champion else (2.0 if rank <= 2 else (-1.0 if rank >= 7 else 0.0))
		if String(c.kind) != "player":
			var pi := Standing.post_of_team(c, String(it.team))
			if pi >= 0:
				c.posts[pi]["fans"] = Standing._clamp(float(c.posts[pi].fans) + delta)
				c.posts[pi]["conf"] = Standing._clamp(float(c.posts[pi].conf) + delta * 0.5)
		else:
			var ci := Standing.cap_index(c, String(it.team))
			if ci >= 0:
				c.caps[ci]["fans"] = Standing._clamp(float(c.caps[ci].fans) + delta)
		rev.append({"name": String(it.name), "fmt": String(it.fmt), "team": String(c.levels[int(it.level)][int(it.team_i)].name), "rank": rank, "champion": champion, "absent": int(it.absent), "level": int(it.level)})
	c["side_review"] = rev
	if c.windows.is_empty():
		var ws: Array = []
		for m in members(c):
			ws.append(String(m.team))
		c["windows"] = ws
	c.win = 0
	activate(c, main_index(c, String(c.windows[0])))

static func exists(c: Dictionary) -> bool:
	return c.has("cal") and typeof(c.cal) == TYPE_DICTIONARY and c.cal.has("items") and not c.cal.items.is_empty()

static func rebind(c: Dictionary) -> void:
	## After a load the career's current Cup and the calendar's copy of it are separate objects: the calendar's copy is the truth.
	if not exists(c):
		return
	var a: int = int(c.cal.get("active", -1))
	if a >= 0 and a < c.cal.items.size():
		c.t = c.cal.items[a].t

static func sync(c: Dictionary) -> void:
	## Before a save: the Cup the screens worked on goes back into the calendar.
	if not exists(c):
		return
	var a: int = int(c.cal.get("active", -1))
	if a >= 0 and a < c.cal.items.size() and typeof(c.get("t", null)) == TYPE_DICTIONARY and not c.t.is_empty():
		c.cal.items[a]["t"] = c.t

static func activate(c: Dictionary, i: int) -> void:
	## Points the career at item i: its league, its team and its Cup. (The person is now "in" that competition.)
	var it: Dictionary = c.cal.items[i]
	c.cal["active"] = i
	c.level = int(it.level)
	c.user = int(it.team_i)
	c.t = it.t
	for w in c.get("windows", []).size():
		if String(c.windows[w]) == String(it.team):
			c.win = w
	c.erase("tick_sig")
	c.erase("last_xi")

static func main_index(c: Dictionary, team_id: String) -> int:
	## The main league Cup of a team (the one promotion, relegation and the board's objective are about).
	for i in c.cal.items.size():
		var it: Dictionary = c.cal.items[i]
		if String(it.team) == team_id and bool(it.main):
			return i
	return 0

static func active_item(c: Dictionary) -> Dictionary:
	if not exists(c):
		return {}
	var a: int = int(c.cal.get("active", -1))
	if a < 0 or a >= c.cal.items.size():
		return {}
	return c.cal.items[a]

# ------------------------------------------------------------------------------------------------ the calendar itself
static func slot_index(t: Dictionary) -> int:
	## Which of the person's fixtures in this Cup is next (0-based), counting league rounds, then the semi-final, then the final.
	match String(t.stage):
		"league": return int(t.round)
		"semi": return Tournament.rounds_total(t)
		"final": return Tournament.rounds_total(t) + (1 if Tournament.has_semis(t) else 0)
	return -1

static func total_slots(t: Dictionary) -> int:
	return Tournament.rounds_total(t) + (2 if Tournament.has_semis(t) else 1)

static func week_of(it: Dictionary) -> int:
	## The week of the person's next fixture in the item, or -1 if he has none (finished, or knocked out).
	var t: Dictionary = it.t
	if String(t.stage) == "done" or Tournament.user_fixture(t).is_empty():
		return -1
	var k := slot_index(t)
	var cf: Dictionary = COMPS[String(it.comp)]
	if k < 0 or k >= cf.slots.size():
		return int(cf.slots.back())
	return int(cf.slots[k])

static func settle(c: Dictionary) -> void:
	## A Cup the person has no fixture in (knocked out, or only the others are left to play) is carried to its end by the simulation.
	for it in c.cal.items:
		var t: Dictionary = it.t
		var guard := 0
		while String(t.stage) != "done" and Tournament.user_fixture(t).is_empty() and guard < 12:
			guard += 1
			Tournament.advance(t, c.levels[int(it.level)])

static func season_done(c: Dictionary) -> bool:
	if not exists(c):
		return String(c.get("t", {}).get("stage", "")) == "done"
	settle(c)
	for it in c.cal.items:
		if String(it.t.stage) != "done":
			return false
	return true

static func next_item(c: Dictionary) -> int:
	## The item the person plays next. Where several of his teams play in the same week the highest duty gets him and the others are played without him now.
	## Returns -1 when the season has no more fixtures for him.
	var guard := 0
	while guard < 64:
		guard += 1
		settle(c)
		var best_w := 9999
		var group: Array = []
		for i in c.cal.items.size():
			var w := week_of(c.cal.items[i])
			if w < 0:
				continue
			if w < best_w:
				best_w = w
				group = [i]
			elif w == best_w:
				group.append(i)
		if group.is_empty():
			return -1
		group.sort_custom(func(a, b):
			var da := duty_of(int(c.cal.items[a].level))
			var db := duty_of(int(c.cal.items[b].level))
			return da > db or (da == db and a < b))
		for k in range(1, group.size()):
			_auto_round(c, int(group[k]), best_w)
		return int(group[0])
	return -1

static func peek_item(c: Dictionary) -> int:
	## The item the person would play next, without playing any clashing fixture first (the hub shows this; PLAY uses next_item).
	var best := -1
	var bw := 9999
	for i in c.cal.items.size():
		var it: Dictionary = c.cal.items[i]
		var w := week_of(it)
		if w < 0:
			continue
		if w < bw or (w == bw and duty_of(int(it.level)) > duty_of(int(c.cal.items[best].level))):
			bw = w
			best = i
	if best < 0:
		best = int(c.cal.get("active", 0))
	return clampi(best, 0, c.cal.items.size() - 1)

static func season_started(c: Dictionary) -> bool:
	for it in c.cal.items:
		var t: Dictionary = it.t
		if int(t.get("round", 0)) > 0 or String(t.get("stage", "league")) != "league":
			return true
	return false

static func current_week(c: Dictionary) -> int:
	if not exists(c):
		return 0
	var w := 9999
	for it in c.cal.items:
		var x := week_of(it)
		if x >= 0:
			w = mini(w, x)
	return 0 if w == 9999 else w

static func _auto_round(c: Dictionary, i: int, week: int) -> void:
	## The person is with a team of higher duty this week. His other team's fixture is played now without him: for a player the XI has no place for him and
	## the stand-in captain leads; for a coach the assistant takes charge. Results count for the table; for a player's captaincy they are not held against him.
	var it: Dictionary = c.cal.items[i]
	var prev: int = int(c.cal.get("active", -1))
	activate(c, i)
	var teams: Array = c.levels[int(it.level)]
	var player: bool = String(c.kind) == "player"
	var t: Dictionary = it.t
	var f := Tournament.user_fixture(t)
	var opp_i: int = int(f[1]) if int(f[0]) == int(t.user) else int(f[0])
	var before: int = t.results.size()
	var res := Tournament.auto_step(t, teams, [Career.ME] if player else [])
	# the key of the fixture just recorded: the last one involving the user
	var last_k := ""
	for k in t.results:
		var r: Dictionary = t.results[k]
		if int(r.get("a", -1)) == int(t.user) or int(r.get("b", -1)) == int(t.user):
			last_k = String(k)
	var absent: Array = t.get("absent", [])
	if last_k != "" and not res.is_empty():
		absent.append(last_k)
	t["absent"] = absent
	it["absent"] = int(it.absent) + 1
	var stand: String = stand_in_captain(c, int(t.user))
	var won: bool = not res.is_empty() and int(res.get("winner", -1)) == int(t.user)
	var draw: bool = not res.is_empty() and int(res.get("winner", -1)) < 0
	var verdict := "won" if won else ("drew" if draw else "lost")
	var line := ""
	var duty := _duty_team_name(c, week, i)
	if player:
		line = "Week %d: with %s, so %s played %s (%s) without you under %s and %s." % [week, duty, String(teams[int(t.user)].name), String(teams[opp_i].name), String(it.name), stand, verdict]
	else:
		line = "Week %d: %s (%s) was run by your assistant coach while you were with %s, and %s." % [week, String(teams[int(t.user)].name), String(it.name), duty, verdict]
	it.log.append({"week": week, "round": int(t.get("round", 0)), "line": line, "result": verdict})
	Career._note(c, line)
	var notes: Array = c.get("cal_notes", [])
	notes.append(line)
	while notes.size() > 14:
		notes.pop_front()
	c["cal_notes"] = notes
	c["cal_seq"] = int(c.get("cal_seq", 0)) + 1
	Career.tick(c)                           # injuries heal and the board, fans and squad react to the round just played
	if prev >= 0 and prev != i:
		activate(c, prev)

static func _duty_team_name(c: Dictionary, week: int, skip_i: int) -> String:
	for j in c.cal.items.size():
		if j == skip_i:
			continue
		var it: Dictionary = c.cal.items[j]
		if week_of(it) == week:
			return String(c.levels[int(it.level)][int(it.team_i)].name)
	return "another team"

static func stand_in_captain(c: Dictionary, team_i: int) -> String:
	## The player who leads the side while the person is away: the most temperamental of the best XI (the vice-captain of the story).
	var team: Dictionary = c.levels[int(c.level)][team_i]
	var best := ""
	var bs := -1
	for p in team.squad:
		if String(p.id) == Career.ME or Content.is_out(p):
			continue
		var s: int = int(p.a.get("temperament", 50)) + int(Pl.overall(p) / 4)
		if s > bs:
			bs = s
			best = String(p.name)
	return best

static func was_absent(t: Dictionary, key: String) -> bool:
	return t.get("absent", []).has(key)

# ------------------------------------------------------------------------------------------------ presentation helpers
static func upcoming(c: Dictionary, limit: int = 8) -> Array:
	## The person's next fixtures in week order for the calendar screen: [{week, name, fmt, level, team, opp, clash, with}]. Display only; the real choice
	## is made by next_item when he plays.
	var rows: Array = []
	if not exists(c):
		return rows
	for i in c.cal.items.size():
		var it: Dictionary = c.cal.items[i]
		var t: Dictionary = it.t
		if String(t.stage) == "done":
			continue
		var cf: Dictionary = COMPS[String(it.comp)]
		var k := slot_index(t)
		var teams: Array = c.levels[int(it.level)]
		var guard := 0
		while k >= 0 and k < cf.slots.size() and guard < 12:
			guard += 1
			var stg := "L" if k < Tournament.rounds_total(t) else ("S" if (Tournament.has_semis(t) and k == Tournament.rounds_total(t)) else "F")
			var opp := ""
			if k == slot_index(t):
				var f := Tournament.user_fixture(t)
				if not f.is_empty():
					opp = String(teams[int(f[1]) if int(f[0]) == int(t.user) else int(f[0])].name)
			rows.append({"week": int(cf.slots[k]), "name": String(it.name), "fmt": String(it.fmt), "level": int(it.level), "team": String(teams[int(it.team_i)].name),
				"stage": stg, "opp": opp, "i": i, "k": k})
			k += 1
	rows.sort_custom(func(a, b): return int(a.week) < int(b.week) or (int(a.week) == int(b.week) and duty_of(int(a.level)) > duty_of(int(b.level))))
	# a clash: two rows in the same week; the higher duty gets the person
	for r in rows:
		r["clash"] = ""
		r["on_duty"] = true
		var best_duty: int = duty_of(int(r.level))
		for q in rows:
			if q != r and int(q.week) == int(r.week) and duty_of(int(q.level)) > best_duty:
				best_duty = duty_of(int(q.level))              # the highest duty that week is the one that has him
				r["on_duty"] = false
				r["clash"] = "With %s" % String(q.team)
	return rows.slice(0, limit)

# ------------------------------------------------------------------------------------------------ a player's memberships
## A player belongs to up to three teams at once: a state team, a club or league team and a country (the three captaincy slots). Level 0 (club) is where he
## starts; a call-up ADDS the next level, a drop takes the highest away. The club slot holds a club (level 0) or, after the franchise call-up, a league team (level 2).

static func ensure_members(c: Dictionary) -> void:
	if String(c.kind) != "player" or typeof(c.get("player", null)) != TYPE_DICTIONARY:
		return
	var pl: Dictionary = c.player
	if typeof(pl.get("mem", null)) != TYPE_ARRAY:
		pl["mem"] = [{"level": int(c.level), "team_i": int(c.user)}]
	if typeof(pl.get("by_level", null)) != TYPE_DICTIONARY:
		pl["by_level"] = {}
	if typeof(pl.get("since_by", null)) != TYPE_DICTIONARY:
		pl["since_by"] = {}

static func member_index(c: Dictionary, level: int) -> int:
	ensure_members(c)
	var mem: Array = c.player.get("mem", [])
	for i in mem.size():
		if int(mem[i].level) == level:
			return i
	return -1

static func primary(c: Dictionary) -> Dictionary:
	## The member team of the highest level: where the hub, the squad and the ladder show him.
	ensure_members(c)
	var mem: Array = c.player.get("mem", [])
	var best: Dictionary = {}
	for m in mem:
		if best.is_empty() or int(m.level) > int(best.level):
			best = m
	return best

static func point_at_primary(c: Dictionary) -> void:
	if String(c.kind) != "player":
		return
	var p := primary(c)
	if not p.is_empty():
		c.level = int(p.level)
		c.user = int(p.team_i)

static func _me_in(team: Dictionary) -> int:
	for i in team.squad.size():
		if String(team.squad[i].id) == Career.ME:
			return i
	return -1

static func _any_me(c: Dictionary) -> Dictionary:
	## The most recent copy of the person's player (highest level first).
	ensure_members(c)
	var mem: Array = c.player.get("mem", [])
	var order: Array = mem.duplicate()
	order.sort_custom(func(a, b): return int(a.level) > int(b.level))
	for m in order:
		var i := _me_in(c.levels[int(m.level)][int(m.team_i)])
		if i >= 0:
			return c.levels[int(m.level)][int(m.team_i)].squad[i]
	return {}

static func add_member(c: Dictionary, level: int, person: Dictionary = {}) -> Dictionary:
	## Joins a team of this level (a deterministic pick from the seed and the season). The club slot is shared: a league team replaces the club.
	ensure_members(c)
	var have := member_index(c, level)
	if have >= 0:
		return c.player.mem[have]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 29 + int(c.season) * 313 + level * 1009
	var dest: int = rng.randi() % 8
	var me: Dictionary = person if not person.is_empty() else _any_me(c)
	if me.is_empty():
		return {}
	var team: Dictionary = c.levels[level][dest]
	var slot := -1
	var worst := 999
	for i in team.squad.size():
		var q: Dictionary = team.squad[i]
		var same: bool = String(q.role) == String(me.role)
		var o := Pl.overall(q) + (0 if same else 40)
		if o < worst:
			worst = o
			slot = i
	team.squad[slot] = me.duplicate(true)
	var entry := {"level": level, "team_i": dest}
	c.player.mem.append(entry)
	c.player.since_by[String(team.id)] = int(c.season) + 1
	if level == 2:
		var club := member_index(c, 0)
		if club >= 0:
			remove_member(c, 0, false)
	return entry

static func remove_member(c: Dictionary, level: int, keep_one: bool = true) -> bool:
	## Leaves a team (a youth takes his place). A person always has at least one team: if it was his last he falls back to a club.
	var i := member_index(c, level)
	if i < 0:
		return false
	var m: Dictionary = c.player.mem[i]
	var team: Dictionary = c.levels[level][int(m.team_i)]
	var person: Dictionary = _any_me(c).duplicate(true)
	var si := _me_in(team)
	if si >= 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(c.seed) * 5 + int(c.season) * 211 + level
		team.squad[si] = Career.new_youth(team, String(team.squad[si].role), si, 200 + int(c.season), level, rng)
	c.player.mem.remove_at(i)
	if keep_one and c.player.mem.is_empty():
		add_member(c, maxi(level - 1, 0) if level > 0 else 0, person)
	return true

static func sync_me(c: Dictionary) -> void:
	## The person is one human: after a season's development the copies in his other teams take on the same ratings, age and form as the highest one.
	if String(c.kind) != "player":
		return
	var src := _any_me(c)
	if src.is_empty():
		return
	for m in c.player.get("mem", []):
		var team: Dictionary = c.levels[int(m.level)][int(m.team_i)]
		var i := _me_in(team)
		if i >= 0 and team.squad[i] != src:
			for k in ["a", "age", "pot", "ovr", "form", "kind", "role", "name"]:
				if src.has(k):
					team.squad[i][k] = src[k].duplicate(true) if typeof(src[k]) in [TYPE_DICTIONARY, TYPE_ARRAY] else src[k]
