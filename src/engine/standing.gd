class_name Standing
extends RefCounted
## A career is a job, not just a league table. This module holds the rules of that job, as pure data (no UI):
##  - COACH careers: at most one domestic post (a Club, State or Franchise side) and one national post (a country) at the same time. Each post has a
##    board that sets a season objective, fans who expect results and entertainment, and a squad with its own expectations (selection, playing time).
##    Doing well raises reputation and brings offers; doing badly gets the coach sacked, and a sacked coach is always offered a way back in.
##  - PLAYER careers: a person earns captaincy, he is never handed it (see the captaincy section). Captains hold at most one team in each slot
##    (club or league, state, country), may lead a team in some formats and not others, and lose the captaincy if the team's expectations are not met.
## Nothing here changes how a ball is resolved: morale, fans and boards decide jobs, offers and who asks to leave, never hidden match bonuses.
## Everything is deterministic from (career seed, season, round).

const VERSION := 1
const DOMESTIC := "domestic"
const NATIONAL := "national"
const REP_REQ := [0.0, 34.0, 54.0, 70.0]          # reputation a coach needs before clubs at Club, State, Franchise level and countries come calling
const COUNTRY_MIN_SEASONS := 2                     # a country will not hire a coach with less than two seasons behind him
const AMBITIONS := ["patient", "balanced", "demanding"]
const START := {"conf": 58.0, "fans": 58.0, "spirit": 58.0}
const SACK_AT := 15.0                              # board confidence at or below this at the end of a season ends the job
const WARN_AT := 35.0                              # below this during the season the board puts the coach on notice
const REP_START := 16.0
const MAX_NOTES := 12

# ------------------------------------------------------------------------------------------------ slots
static func slot_of(level: int) -> String:
	return NATIONAL if level == 3 else DOMESTIC

static func captain_slot(level: int) -> String:
	## A captain may hold one team in each of: club or league (Club League, Franchise League), state, country.
	return {0: "club", 1: "state", 2: "club", 3: "country"}.get(level, "club")

static func team_ref(c: Dictionary, team_id: String) -> Array:
	## Where a team is now ([level, index]); teams move between leagues, so posts hold the team's id and look it up. [] if it does not exist.
	for l in 4:
		for i in c.levels[l].size():
			if String(c.levels[l][i].id) == team_id:
				return [l, i]
	return []

static func ambition_of(team_id: String) -> String:
	var h := 0
	for ch in team_id.to_utf8_buffer():
		h = (h * 31 + int(ch)) % 9973
	return AMBITIONS[h % 3]

static func rep_label(rep: float) -> String:
	if rep < 20.0:
		return "Unknown"
	if rep < 34.0:
		return "Local name"
	if rep < 54.0:
		return "Regional name"
	if rep < 70.0:
		return "National name"
	if rep < 85.0:
		return "International name"
	return "Legend"

static func level_name(level: int) -> String:
	return String(Career.LEVELS[level].name)

# ------------------------------------------------------------------------------------------------ setup and migration
static func ensure(c: Dictionary) -> void:
	## Idempotent: gives a new career, or a career saved before jobs existed, the fields the job rules need. Never replaces what is already there.
	if not c.has("role"):
		c["role"] = "player" if String(c.kind) == "player" else "coach"
	if not c.has("rep") or typeof(c.rep) not in [TYPE_FLOAT, TYPE_INT]:
		c["rep"] = REP_START if String(c.kind) != "player" else 10.0
	if typeof(c.get("posts", null)) != TYPE_ARRAY:
		c["posts"] = []
		if String(c.kind) != "player":
			c.posts.append(new_post(c, int(c.level), int(c.user)))
	for k in ["offers", "windows", "log"]:
		if typeof(c.get(k, null)) != TYPE_ARRAY:
			c[k] = []
	if typeof(c.get("win", null)) != TYPE_INT:
		c["win"] = 0
	if String(c.kind) == "player":
		if typeof(c.get("caps", null)) != TYPE_ARRAY:
			c["caps"] = []
		if typeof(c.get("cap_hist", null)) != TYPE_ARRAY:
			c["cap_hist"] = []
		if typeof(c.get("cap_offer", null)) != TYPE_DICTIONARY:
			c["cap_offer"] = {}
	if c.has("t") and typeof(c.t) == TYPE_DICTIONARY and not c.t.is_empty() and c.windows.is_empty() and String(c.kind) != "player" and not c.posts.is_empty():
		c["windows"] = [String(c.posts[0].team)]        # a season already under way when the career was migrated has one window: its own

static func new_post(c: Dictionary, level: int, idx: int) -> Dictionary:
	var team: Dictionary = c.levels[level][idx]
	var p := {"team": String(team.id), "level": level, "since": int(c.get("season", 1)), "seasons": 0, "played": 0, "wins": 0, "seen": 0,
		"conf": float(START.conf), "fans": float(START.fans), "spirit": float(START.spirit), "amb": ambition_of(String(team.id)), "obj": {}, "warned": false,
		"form": []}
	p["obj"] = objective_for(c, level, idx, String(p.amb))
	return p

static func post_index(c: Dictionary, slot: String) -> int:
	for i in c.posts.size():
		var lv := int(c.posts[i].level)
		if slot_of(lv) == slot:
			return i
	return -1

static func post_of_team(c: Dictionary, team_id: String) -> int:
	for i in c.posts.size():
		if String(c.posts[i].team) == team_id:
			return i
	return -1

static func refresh_levels(c: Dictionary) -> void:
	## A team may have moved league since the post was made: the level a post reports always comes from where its team is now.
	for p in c.posts:
		var ref := team_ref(c, String(p.team))
		if not ref.is_empty():
			p["level"] = int(ref[0])

# ------------------------------------------------------------------------------------------------ objectives
static func expected_rank(c: Dictionary, level: int, idx: int) -> int:
	## 1 = the strongest side of its league on paper (average rating of its best XI).
	var mine: float = Career.strength(c.levels[level][idx])
	var rank := 1
	for i in c.levels[level].size():
		if i != idx and Career.strength(c.levels[level][i]) > mine:
			rank += 1
	return rank

static func objective_for(c: Dictionary, level: int, idx: int, amb: String) -> Dictionary:
	## What the board expects this season: the side's place on paper, asked to do better by an ambitious board and given room by a patient one.
	var exp_rank := expected_rank(c, level, idx)
	var shift: int = {"patient": -1, "balanced": 0, "demanding": 1}.get(amb, 0)
	var rank := clampi(exp_rank - shift, 1, 8)
	if level == 3 and rank > 4:
		rank = 4                                    # a country always wants to be in the play-offs
	var text := "Avoid the bottom two"
	if rank <= 1:
		text = "Win the league"
	elif rank <= 2:
		text = "Finish in the top two"
	elif rank <= 4:
		text = "Reach the play-offs (top four)"
	elif rank <= 6:
		text = "Finish in the top six"
	return {"rank": rank, "text": text, "paper": exp_rank}

# ------------------------------------------------------------------------------------------------ the season: windows
static func begin_season(c: Dictionary) -> bool:
	## Plans the season's Cups, one per post (the domestic post first, then the country), and starts the first. False if the coach has no job.
	refresh_levels(c)
	var order: Array = []
	for slot in [DOMESTIC, NATIONAL]:
		var i := post_index(c, slot)
		if i >= 0:
			order.append(String(c.posts[i].team))
	if order.is_empty():
		return false
	c["windows"] = order
	c["win"] = 0
	c["review"] = []
	c.phase = "season"
	c.erase("last_xi")
	c.erase("tick_sig")
	for id in order:
		_begin_post(c, String(id))
	Cal.build(c)                                  # the season's Cups for every team of the coach, each with its weeks (docs/CALENDAR.md)
	Cal.activate(c, Cal.main_index(c, String(order[0])))
	return true

static func _begin_post(c: Dictionary, id: String) -> void:
	## A new season for a post: the board's objective for its team and league, and the meters' round counters reset.
	var ref := team_ref(c, id)
	var pi := post_of_team(c, id)
	var post: Dictionary = c.posts[pi]
	post["level"] = int(ref[0])
	post["obj"] = objective_for(c, int(ref[0]), int(ref[1]), String(post.amb))
	post["warned"] = false
	post["seen"] = 0
	post["form"] = []
	post["absent"] = 0
	post["mp"] = MP_START

static func activate(c: Dictionary, win_i: int) -> void:
	## Points the career at the main Cup of window win_i (the calendar holds every Cup of the season; see Cal).
	var id := String(c.windows[win_i])
	if not Cal.exists(c):
		Cal.build(c)
	Cal.activate(c, Cal.main_index(c, id))
	c.win = win_i

static func active_post(c: Dictionary) -> int:
	if c.has("windows") and typeof(c.windows) == TYPE_ARRAY and int(c.get("win", 0)) < c.windows.size():
		return post_of_team(c, String(c.windows[int(c.win)]))
	return post_of_team(c, String(Career.user_team(c).id))

# ------------------------------------------------------------------------------------------------ matches
static func win_chance(strength_a: float, strength_b: float) -> float:
	return 1.0 / (1.0 + exp(-(strength_a - strength_b) / 4.0))

static func _clamp(v: float) -> float:
	return clampf(v, 0.0, 100.0)

static func after_round(c: Dictionary) -> Array:
	## Called once per round from Career.tick. Reads the user's results that have not been counted yet and moves the meters of the coach's post
	## (board confidence, fan mood, squad spirit) or of the person's captaincy (the board's faith, the fans, the team's backing).
	## Returns notes worth telling the person (board warnings, players who want games).
	if String(c.kind) == "player":
		var ci := cap_index(c, String(Career.user_team(c).id))
		if ci < 0:
			return []
		return _results(c, c.caps[ci], false)
	var pi := active_post(c)
	if pi < 0:
		return []
	return _results(c, c.posts[pi], true)

static func _results(c: Dictionary, post: Dictionary, coach: bool) -> Array:
	var item: Dictionary = Cal.active_item(c)
	var holder: Dictionary = item if not item.is_empty() else post            # each Cup counts the results it has already shown the meters
	var weight: float = 1.0 if (item.is_empty() or bool(item.get("main", true))) else 0.55        # a side competition matters less to a board than the league
	var t: Dictionary = c.t
	var teams: Array = c.levels[int(c.level)]
	var notes: Array = []
	var keys: Array = []
	for k in t.results:
		var r: Dictionary = t.results[k]
		if not (r.has("a") and r.has("b")):
			continue
		if int(r.a) == int(c.user) or int(r.b) == int(c.user):
			keys.append(k)
	var seen := int(holder.get("seen", 0))
	for n in range(seen, keys.size()):
		var r: Dictionary = t.results[keys[n]]
		if Cal.was_absent(t, String(keys[n])):
			post["absent"] = int(post.get("absent", 0)) + 1
			if coach:
				post["conf"] = _clamp(float(post.conf) - 0.8)            # a board does not like a coach who is somewhere else
			continue                                                  # a captain's absence on national duty is not held against him (see Cal)
		var mine_a: bool = int(r.a) == int(c.user)
		var opp: int = int(r.b) if mine_a else int(r.a)
		var won: bool = int(r.winner) == int(c.user)
		var draw: bool = int(r.winner) < 0
		var p_win := win_chance(Career.strength(teams[int(c.user)]), Career.strength(teams[opp]))
		var surprise := (1.0 - p_win) if won else p_win           # a win nobody expected means more, so does a loss to a weak side
		var my_runs := int(r.ra_runs) if mine_a else int(r.rb_runs)
		var my_balls := int(r.ra_balls) if mine_a else int(r.rb_balls)
		var rpo := float(my_runs) * 6.0 / maxf(float(my_balls), 1.0)
		var sgn := 0.0 if draw else (1.0 if won else -1.0)
		post["played"] = int(post.played) + 1
		if won:
			post["wins"] = int(post.wins) + 1
		var form: Array = post.form
		form.append("W" if won else ("T" if draw else "L"))
		while form.size() > 5:
			form.pop_front()
		post["conf"] = _clamp(float(post.conf) + weight * sgn * (1.4 + 3.4 * surprise))
		var fun := 1.0 if rpo >= float(c.get("par_rpo", 8.6)) else (-0.6 if rpo < 6.4 else 0.0)       # fans want runs, not only wins
		post["fans"] = _clamp(float(post.fans) + weight * (sgn * (2.2 + 4.0 * surprise) + fun))
		post["fans"] = _clamp(float(post.fans) + (50.0 - float(post.fans)) * 0.04)
		post["conf"] = _clamp(float(post.conf) + (float(post.fans) - 50.0) * 0.012)                  # a board listens to the stands, a little
	holder["seen"] = keys.size()
	var earned: int = keys.size() - seen
	if earned > 0:
		post["mp"] = minf(mp_of(post) + 0.5 * float(earned) * weight, MP_MAX)          # every match played is also work done for the club
	if coach:
		for who in squad_update(c, post):
			notes.append(who)
	else:
		var last: String = String(post.form.back()) if not post.form.is_empty() else ""
		post["spirit"] = _clamp(float(post.spirit) + (2.0 if last == "W" else (-2.0 if last == "L" else 0.0)) + (55.0 - float(post.spirit)) * 0.05)
	if keys.size() > seen and float(post.conf) < WARN_AT and not bool(post.warned) and String(c.t.stage) == "league":
		post["warned"] = true
		notes.append(("The board are worried. Results must improve: confidence is %d." if coach else "The board is losing faith in your captaincy: confidence is %d.") % roundi(float(post.conf)))
	return notes

static func squad_update(c: Dictionary, post: Dictionary) -> Array:
	## Players left out of the XI for several matches who were good enough to play become unhappy; unhappy players pull the squad spirit down.
	## Returns notes for newly unhappy players. The XI that played is c.last_xi when the user picked it, otherwise the default XI.
	var team: Dictionary = Career.user_team(c)
	var sq: Array = team.squad
	var xi: Array = Content.default_xi(team)
	if c.has("last_xi") and typeof(c.last_xi) == TYPE_ARRAY and c.last_xi.size() == 11:
		xi = c.last_xi
	var total := 0.0
	for i in xi:
		if int(i) >= 0 and int(i) < sq.size():
			total += float(Pl.overall(sq[int(i)]))
	var mean := total / maxf(float(xi.size()), 1.0)
	var notes: Array = []
	var unhappy := 0
	for i in sq.size():
		var p: Dictionary = sq[i]
		if String(p.id) == Career.ME:
			continue
		if xi.has(i):
			p["idle"] = 0
		elif not Content.is_out(p):
			p["idle"] = int(p.get("idle", 0)) + 1
		if int(p.get("idle", 0)) >= 3 and float(Pl.overall(p)) >= mean - 3.0:
			unhappy += 1
			p["grudge"] = int(p.get("grudge", 0)) + 1
			if int(p.idle) == 3:
				notes.append("%s wants more games. He has sat out %d matches." % [String(p.name), int(p.idle)])
	var form: Array = post.form
	var last: String = String(form.back()) if not form.is_empty() else ""
	var swing := 2.2 if last == "W" else (-2.2 if last == "L" else 0.0)
	post["spirit"] = _clamp(float(post.spirit) + swing - 1.6 * float(mini(unhappy, 4)) + (55.0 - float(post.spirit)) * 0.05)
	return notes

static func wants_to_leave(c: Dictionary) -> Array:
	## Squad indices of players who have waited too long: at least four rounds of grudge. They are dealt with at the end of the season.
	var out: Array = []
	var sq: Array = Career.user_team(c).squad
	for i in sq.size():
		if String(sq[i].id) != Career.ME and int(sq[i].get("grudge", 0)) >= 4:
			out.append(i)
	return out

# ------------------------------------------------------------------------------------------------ morale actions
## What a coach or a captain can do to lift the fans, the squad and the board. Each costs morale points (the work and goodwill it takes): a post or a
## captaincy starts a season with MP_START and earns half a point for every match it plays, up to MP_MAX. They move the three meters only: no action
## changes the odds of a single ball (docs/JOBS.md).
const MP_START := 4.0
const MP_MAX := 8.0
const ACTIONS := {
	"fan_meet": {"name": "Meet the fans", "cost": 2, "desc": "A day with the supporters.", "fans": 7.0, "spirit": 1.0, "conf": 0.0, "who": "both"},
	"open_nets": {"name": "Open training", "cost": 1, "desc": "Let the fans watch a net session.", "fans": 3.0, "spirit": 0.0, "conf": 0.0, "who": "both"},
	"praise": {"name": "Praise the players", "cost": 1, "desc": "Say publicly what the team did well.", "fans": 0.0, "spirit": 5.0, "conf": 0.0, "who": "both"},
	"camp": {"name": "Bonding camp", "cost": 3, "desc": "Two days away together.", "fans": 0.0, "spirit": 10.0, "conf": 1.0, "who": "both"},
	"board_brief": {"name": "Brief the board", "cost": 2, "desc": "Show the board the plan and the numbers.", "fans": 0.0, "spirit": 0.0, "conf": 6.0, "who": "both"},
	"talk": {"name": "Talk to the unhappy", "cost": 1, "desc": "A word with players who want more games.", "fans": 0.0, "spirit": 2.0, "conf": 0.0, "who": "coach"},
	"rally": {"name": "Rally the dressing room", "cost": 1, "desc": "Lead a team talk.", "fans": 0.0, "spirit": 4.0, "conf": 0.0, "who": "captain"},
}
const ACTION_ORDER := ["fan_meet", "open_nets", "praise", "camp", "board_brief", "talk", "rally"]

static func mp_of(h: Dictionary) -> float:
	return clampf(float(h.get("mp", MP_START)), 0.0, MP_MAX)

static func actions_for(coach: bool) -> Array:
	var out: Array = []
	for id in ACTION_ORDER:
		var a: Dictionary = ACTIONS[id]
		if String(a.who) == "both" or (String(a.who) == "coach") == coach:
			out.append(id)
	return out

static func holder_of(c: Dictionary, team_id: String) -> Dictionary:
	## The post (a coach) or the captaincy (a player) the actions on this team's screen are about; {} if he has neither.
	if String(c.kind) == "player":
		var ci := cap_index(c, team_id)
		return c.caps[ci] if ci >= 0 else {}
	var pi := post_of_team(c, team_id)
	return c.posts[pi] if pi >= 0 else {}

static func can_act(c: Dictionary, team_id: String, id: String) -> String:
	## "" when the action is open to him now, otherwise why not (shown on the button).
	var h := holder_of(c, team_id)
	if h.is_empty() or not ACTIONS.has(id):
		return "No post here."
	var a: Dictionary = ACTIONS[id]
	if mp_of(h) < float(a.cost):
		return "Needs %d morale points (you have %d)." % [int(a.cost), int(mp_of(h))]
	if id == "talk" and wants_to_leave_or_idle(c, team_id) == 0:
		return "Nobody is unhappy."
	return ""

static func wants_to_leave_or_idle(c: Dictionary, team_id: String) -> int:
	var ref := team_ref(c, team_id)
	if ref.is_empty():
		return 0
	var n := 0
	for p in c.levels[int(ref[0])][int(ref[1])].squad:
		if String(p.id) != Career.ME and (int(p.get("idle", 0)) >= 3 or int(p.get("grudge", 0)) > 0):
			n += 1
	return n

static func do_action(c: Dictionary, team_id: String, id: String) -> Dictionary:
	## Spends the points and moves the meters (the more a meter is already high, the less it gains). Returns {ok, text, fans, spirit, conf}.
	var why := can_act(c, team_id, id)
	if why != "":
		return {"ok": false, "text": why}
	var h := holder_of(c, team_id)
	var a: Dictionary = ACTIONS[id]
	h["mp"] = mp_of(h) - float(a.cost)
	var coach: bool = String(c.kind) != "player"
	var out := {"ok": true, "fans": 0, "spirit": 0, "conf": 0, "text": ""}
	for k in ["fans", "spirit", "conf"]:
		var d: float = float(a[k])
		if d > 0.0:
			var room: float = clampf((100.0 - float(h.get(k, 50.0))) / 55.0, 0.15, 1.0)      # a full stand gains little more from one more handshake
			var brief_mod := 1.0
			if id == "board_brief":
				var f: Array = h.get("form", [])
				brief_mod = 0.35 if (f.size() >= 3 and f.slice(-3).count("L") == 3) else 1.0        # the board wants results, not slides
			d = d * room * brief_mod
			h[k] = _clamp(float(h.get(k, 50.0)) + d)
			out[k] = roundi(d)
	if id == "talk":
		var ref := team_ref(c, team_id)
		var fixed := 0
		for p in c.levels[int(ref[0])][int(ref[1])].squad:
			if String(p.id) != Career.ME and (int(p.get("idle", 0)) >= 3 or int(p.get("grudge", 0)) > 0) and fixed < 3:
				p["grudge"] = maxi(int(p.get("grudge", 0)) - 1, 0)
				p["idle"] = mini(int(p.get("idle", 0)), 2)
				fixed += 1
		out["text"] = "%d player%s feel heard." % [fixed, "" if fixed == 1 else "s"]
	var bits: Array = []
	for k2 in [["fans", "fans"], ["spirit", "squad" if coach else "team"], ["conf", "board"]]:
		if int(out[k2[0]]) > 0:
			bits.append("%s +%d" % [k2[1], int(out[k2[0]])])
	out["text"] = ("%s: %s. %s" % [String(a.name), ", ".join(bits) if not bits.is_empty() else "no change", String(out.text)]).strip_edges()
	return out

# ------------------------------------------------------------------------------------------------ season end
static func _verdict(rank: int, target: int) -> String:
	var d := target - rank          # positive: better than asked
	if d >= 1:
		return "exceeded"
	if d == 0:
		return "met"
	if d == -1:
		return "missed"
	return "failed"

static func close_window(c: Dictionary, rank: int, champion: bool, promoted: bool, relegated: bool) -> Dictionary:
	## The Cup of the active post is over. Judges the season against the board's objective, moves reputation, and sacks the coach if the board has
	## lost faith. The returned dictionary goes into the season summary the career screen shows.
	var pi := active_post(c)
	if pi < 0:
		return {}
	var post: Dictionary = c.posts[pi]
	var level := int(c.level)
	var obj: Dictionary = post.obj
	var verdict := _verdict(rank, int(obj.rank))
	if champion:
		verdict = "exceeded" if int(obj.rank) > 1 else "met"
	var conf0 := float(post.conf)
	var d_conf: float = {"exceeded": 20.0, "met": 11.0, "missed": -9.0, "failed": -22.0}[verdict]
	if champion:
		d_conf += 8.0
	if relegated:
		d_conf -= 12.0
	if promoted:
		d_conf += 6.0
	if float(post.fans) < 30.0:
		d_conf -= 6.0                          # empty stands
	elif float(post.fans) > 75.0:
		d_conf += 4.0
	post["conf"] = _clamp(conf0 + d_conf)
	var mult: float = [0.8, 1.0, 1.15, 1.3][level]
	var base: float = {"exceeded": 10.0, "met": 5.5, "missed": -1.0, "failed": -4.5}[verdict]
	var d_rep := base * mult + (4.0 if champion else 0.0)
	if d_rep > 0.0:
		d_rep *= clampf(1.2 - float(c.rep) / 100.0, 0.25, 1.0)          # a famous name gains less from one more good season
	post["seasons"] = int(post.seasons) + 1
	c["coach_seasons"] = int(c.get("coach_seasons", 0)) + 1
	var out := {"verdict": verdict, "objective": String(obj.text), "target": int(obj.rank), "rank": rank, "conf_before": roundi(conf0), "conf": roundi(float(post.conf)),
		"fans": roundi(float(post.fans)), "spirit": roundi(float(post.spirit)), "team": String(c.levels[level][int(c.user)].name), "slot": slot_of(level),
		"sacked": false, "left": []}
	if float(post.conf) <= SACK_AT:
		out["sacked"] = true
		d_rep -= 8.0
		c.log.append("Season %d: sacked by %s." % [int(c.season), out.team])
		c.posts.remove_at(pi)
	else:
		c.log.append("Season %d: %s, %s." % [int(c.season), out.team, verdict])
	c.rep = _clamp(float(c.rep) + d_rep)
	out["rep"] = roundi(float(c.rep))
	out["rep_delta"] = roundi(d_rep)
	while c.log.size() > 30:
		c.log.pop_front()
	return out

static func release_unhappy(c: Dictionary, rng: RandomNumberGenerator) -> Array:
	## End of season: with low spirit the player who has waited longest for a game asks to leave and a teenager takes his place. Returns names.
	var gone: Array = []
	var post_i := active_post(c)
	if post_i < 0:
		return gone
	var spirit := float(c.posts[post_i].spirit)
	var team: Dictionary = Career.user_team(c)
	var want: Array = wants_to_leave(c)
	if want.is_empty():
		return gone
	want.sort_custom(func(a, b): return Pl.overall(team.squad[a]) > Pl.overall(team.squad[b]))
	var worst_ok := spirit < 40.0
	for i in want:
		if worst_ok and gone.is_empty():
			var p: Dictionary = team.squad[i]
			gone.append(String(p.name))
			team.squad[i] = Career.new_youth(team, String(p.role), int(i), 300 + int(c.season), int(c.level), rng)
	for q in team.squad:
		q.erase("grudge")
		q.erase("idle")
	return gone

# ------------------------------------------------------------------------------------------------ offers
static func _deserved_level(rep: float) -> int:
	var l := 0
	for k in 3:
		if rep >= float(REP_REQ[k]):
			l = k
	return l

static func make_offers(c: Dictionary) -> void:
	## After the season: other clubs and countries notice a coach's reputation. Deterministic. A sacked or jobless coach always gets at least one
	## offer from a club that will have him, so a career can never be stuck without a job.
	c["offers"] = []
	if String(c.kind) == "player":
		return
	refresh_levels(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 29 + int(c.season) * 7607
	var rep := float(c.rep)
	var dom_i := post_index(c, DOMESTIC)
	var nat_i := post_index(c, NATIONAL)
	var deserved := _deserved_level(rep)
	var pool: Array = []
	var cur_level := -1
	var cur_tier := -1.0
	var cur_id := ""
	if dom_i >= 0:
		cur_id = String(c.posts[dom_i].team)
		var ref := team_ref(c, cur_id)
		cur_level = int(ref[0])
		cur_tier = Career.strength(c.levels[cur_level][int(ref[1])])
	for l in 3:
		if rep < float(REP_REQ[l]):
			continue
		for i in c.levels[l].size():
			var tm: Dictionary = c.levels[l][i]
			if String(tm.id) == cur_id or post_of_team(c, String(tm.id)) >= 0:
				continue
			if dom_i >= 0 and (l < cur_level or (l == cur_level and Career.strength(tm) <= cur_tier + 1.0)):
				continue                                 # an employed coach is only tempted by a bigger job
			var w := 1.0 + float(l) * 0.6 + (2.0 if l == deserved else 0.0)
			if dom_i < 0:
				w = 1.0 + (2.5 if l == deserved else 0.0) + (1.5 if l == maxi(deserved - 1, 0) else 0.0)
			pool.append({"level": l, "i": i, "w": w})
	var want := 0
	if dom_i < 0:
		want = 3
	else:
		var conf := float(c.posts[dom_i].conf)
		want = 2 if conf >= 75.0 else (1 if conf >= 55.0 else 0)
	var picked := 0
	while picked < want and not pool.is_empty():
		var ws: Array = []
		for e in pool:
			ws.append(float(e.w))
		var k := Resolver.sample_weights(ws, rng)
		var e: Dictionary = pool[k]
		pool.remove_at(k)
		c.offers.append(_offer(c, int(e.level), int(e.i), dom_i >= 0))
		picked += 1
	if dom_i < 0 and not _has_level(c, 0) and rep >= 0.0:
		var j := rng.randi() % 8                          # the way back in is always open
		var tm0: Dictionary = c.levels[0][j]
		if post_of_team(c, String(tm0.id)) < 0:
			c.offers.append(_offer(c, 0, j, false))
	if nat_i < 0 and rep >= float(REP_REQ[3]) and int(c.get("coach_seasons", 0)) >= COUNTRY_MIN_SEASONS:
		var ws3: Array = []
		for i in 8:
			ws3.append(0.5 + maxf(0.0, Career.strength(c.levels[3][i]) - 60.0) * 0.05)
		var k3 := Resolver.sample_weights(ws3, rng)
		c.offers.append(_offer(c, 3, k3, false))

static func _has_level(c: Dictionary, level: int) -> bool:
	for o in c.offers:
		if int(o.level) == level:
			return true
	return false

static func _offer(c: Dictionary, level: int, idx: int, poach: bool) -> Dictionary:
	var tm: Dictionary = c.levels[level][idx]
	var amb := ambition_of(String(tm.id))
	var obj := objective_for(c, level, idx, amb)
	var why := "Impressed by your record."
	if level == 3:
		why = "The country wants a proven coach."
	elif not poach:
		why = "Needs a new coach."
	return {"team": String(tm.id), "name": String(tm.name), "level": level, "slot": slot_of(level), "amb": amb, "obj": obj.text, "paper": int(obj.paper), "why": why,
		"strength": roundi(Career.strength(tm))}

static func accept(c: Dictionary, offer_i: int) -> Dictionary:
	## Takes a job. A coach holds one domestic and one national post: a second domestic job replaces the first. Returns {"team","left"} or {}.
	if offer_i < 0 or offer_i >= c.offers.size():
		return {}
	var o: Dictionary = c.offers[offer_i]
	var ref := team_ref(c, String(o.team))
	if ref.is_empty() or post_of_team(c, String(o.team)) >= 0:
		return {}
	var left := ""
	var slot := slot_of(int(ref[0]))
	var old := post_index(c, slot)
	if old >= 0:
		var oref := team_ref(c, String(c.posts[old].team))
		left = String(c.levels[int(oref[0])][int(oref[1])].name) if not oref.is_empty() else ""
		c.posts.remove_at(old)
	var post := new_post(c, int(ref[0]), int(ref[1]))
	c.posts.append(post)
	c.log.append("Season %d: appointed by %s." % [int(c.season), String(o.name)])
	c.rep = _clamp(float(c.rep) + 0.0)
	var keep: Array = []
	for x in c.offers:
		if slot_of(int(x.level)) != slot:
			keep.append(x)
	c.offers = keep
	if slot == DOMESTIC:
		c.level = int(ref[0])
		c.user = int(ref[1])
	return {"team": String(o.name), "left": left, "slot": slot}

static func resign(c: Dictionary, slot: String) -> bool:
	## Leaving a job is allowed between seasons; it costs a little reputation. A coach may resign from all his posts only if offers exist.
	if String(c.get("phase", "")) != "offseason":
		return false
	var i := post_index(c, slot)
	if i < 0:
		return false
	c.log.append("Season %d: resigned from %s." % [int(c.season), String(c.posts[i].team)])
	c.posts.remove_at(i)
	c.rep = _clamp(float(c.rep) - 2.0)
	if c.posts.is_empty() and c.offers.is_empty():
		make_offers(c)
	return true

static func focus(c: Dictionary, slot: String) -> bool:
	## Between seasons: which of his two teams the squad, academy and tactics screens show. False if he has no post in that slot.
	if String(c.get("phase", "")) != "offseason":
		return false
	var i := post_index(c, slot)
	if i < 0:
		return false
	var ref := team_ref(c, String(c.posts[i].team))
	if ref.is_empty():
		return false
	c.level = int(ref[0])
	c.user = int(ref[1])
	return true

static func jobless(c: Dictionary) -> bool:
	return String(c.kind) != "player" and c.posts.is_empty()

# ------------------------------------------------------------------------------------------------ captaincy (player careers)
const CAP_AGE := 24
const CAP_MATCHES := 25
const CAP_TENURE := 2                          # completed seasons with the team: a board gives the armband to someone it has watched
const CAP_REP := [24.0, 32.0, 42.0, 58.0]      # reputation a player needs to be offered the captaincy of a side at Club, State, Franchise, International level
const CAP_TEMPERAMENT := 55
const CAP_COOLDOWN := 2                        # seasons before a captain who lost the job is considered again
const CAP_CHANCE := 0.55                       # meeting the standard makes you a candidate, not the captain: the board still has to choose you

static func formats_at(level: int) -> Array:
	## The formats a side plays at each level. Only T10 and T20 exist in this build; a captaincy carries a format list so ODI and Test can be added.
	return ["T10"] if level == 0 else ["T20"]

static func cap_index(c: Dictionary, team_id: String) -> int:
	for i in c.get("caps", []).size():
		if String(c.caps[i].team) == team_id:
			return i
	return -1

static func is_captain(c: Dictionary) -> bool:
	return String(c.kind) == "player" and cap_index(c, String(Career.user_team(c).id)) >= 0

static func cap_slot_holder(c: Dictionary, slot: String) -> int:
	for i in c.caps.size():
		if String(c.caps[i].slot) == slot:
			return i
	return -1

static func _me(c: Dictionary) -> Dictionary:
	for q in Career.user_team(c).squad:
		if String(q.id) == Career.ME:
			return q
	return {}

static func cap_requirements(c: Dictionary) -> Array:
	## What the person still has to do before a board will consider him: [{"text", "have", "need", "ok"}]. All must be met to be a candidate.
	var me := _me(c)
	var career_st: Dictionary = c.player.get("career", Career.empty_stats())
	var level := int(c.level)
	var since: int = int(c.player.get("since_by", {}).get(String(Career.user_team(c).id), c.player.get("since", 1)))
	var tenure: int = maxi(int(c.season) - since, 0)
	var out: Array = []
	out.append({"text": "Age", "have": int(me.get("age", 0)), "need": CAP_AGE, "ok": int(me.get("age", 0)) >= CAP_AGE})
	out.append({"text": "Seasons with this team", "have": tenure, "need": CAP_TENURE, "ok": tenure >= CAP_TENURE})
	out.append({"text": "Matches played", "have": int(career_st.matches), "need": CAP_MATCHES, "ok": int(career_st.matches) >= CAP_MATCHES})
	var tmp: int = int(me.get("a", {}).get("temperament", 0))
	out.append({"text": "Temperament (leadership under pressure)", "have": tmp, "need": CAP_TEMPERAMENT, "ok": tmp >= CAP_TEMPERAMENT})
	out.append({"text": "Reputation for this level", "have": roundi(float(c.rep)), "need": roundi(float(CAP_REP[level])), "ok": float(c.rep) >= float(CAP_REP[level])})
	var cool := int(c.get("cap_cool", 0))
	if cool > 0:
		out.append({"text": "Seasons before the board will trust you again", "have": 0, "need": cool, "ok": false})
	return out

static func cap_eligible(c: Dictionary) -> bool:
	if String(c.kind) != "player" or String(c.get("phase", "")) == "retired":
		return false
	for r in cap_requirements(c):
		if not bool(r.ok):
			return false
	return cap_slot_holder(c, captain_slot(int(c.level))) < 0 and cap_index(c, String(Career.user_team(c).id)) < 0

static func make_cap_offer(c: Dictionary) -> void:
	## Off-season: a person who meets the standard is only a candidate. The board chooses (not every year), deterministically from the seed.
	c["cap_offer"] = {}
	if String(c.kind) != "player":
		return
	var found := false
	var order: Array = Cal.members(c)
	order.sort_custom(func(a, b): return int(a.level) > int(b.level))            # the board of his highest team is the first to ask
	for m in order:
		c.level = int(m.level)
		c.user = int(m.team_i)
		if cap_eligible(c):
			found = true
			break
	if not found:
		Cal.point_at_primary(c)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.seed) * 53 + int(c.season) * 6469
	if rng.randf() >= CAP_CHANCE:
		Cal.point_at_primary(c)
		return
	offer_now(c)
	Cal.point_at_primary(c)                          # the offer names its team; the hub keeps showing his highest one

static func offer_now(c: Dictionary) -> void:
	## Writes the captaincy offer for the person's team without asking whether he has earned it (make_cap_offer decides that; tests and the dev hook use this).
	var team: Dictionary = Career.user_team(c)
	c["cap_offer"] = {"team": String(team.id), "name": String(team.name), "level": int(c.level), "slot": captain_slot(int(c.level)), "fmts": formats_at(int(c.level)),
		"obj": objective_for(c, int(c.level), int(c.user), ambition_of(String(team.id))).text}

static func accept_cap(c: Dictionary) -> bool:
	var o: Dictionary = c.get("cap_offer", {})
	var mi := Cal.member_index(c, int(o.get("level", -1)))
	if o.is_empty() or mi < 0 or String(c.levels[int(o.level)][int(c.player.mem[mi].team_i)].id) != String(o.team) or cap_slot_holder(c, String(o.slot)) >= 0:
		return false
	c.caps.append({"team": String(o.team), "name": String(o.name), "level": int(o.level), "slot": String(o.slot), "fmts": o.fmts, "since": int(c.season), "seasons": 0,
		"conf": float(START.conf), "fans": float(START.fans), "spirit": float(START.spirit), "played": 0, "wins": 0, "seen": 0, "form": [], "warned": false, "obj": o.obj})
	c.cap_hist.append("Season %d: appointed captain of %s." % [int(c.season), String(o.name)])
	c.cap_offer = {}
	return true

static func decline_cap(c: Dictionary) -> void:
	c.cap_offer = {}

static func cap_begin_season(c: Dictionary) -> void:
	## A captaincy's objective is the board's for this team and league, reset every season.
	if typeof(c.get("player", null)) == TYPE_DICTIONARY and not c.player.has("team_id"):
		c.player["team_id"] = String(Career.user_team(c).id)
		c.player["since"] = int(c.season)
	Cal.ensure_members(c)
	for m in c.player.mem:
		var tid := String(c.levels[int(m.level)][int(m.team_i)].id)
		if not c.player.since_by.has(tid):
			c.player.since_by[tid] = int(c.season)
	for cp in c.caps:
		cp["seen"] = 0
		cp["form"] = []
		cp["warned"] = false
		cp["absent"] = 0
		cp["mp"] = MP_START
		for m2 in c.player.mem:
			if String(c.levels[int(m2.level)][int(m2.team_i)].id) == String(cp.team):
				cp["obj"] = objective_for(c, int(m2.level), int(m2.team_i), ambition_of(String(cp.team))).text

static func close_cap_season(c: Dictionary, rank: int, champion: bool, avg_pts: float, matches: int) -> Dictionary:
	## The board's verdict on a captain: the team's finish against the objective, plus whether he led by example. Returns {} if he is not a captain here.
	var ci := cap_index(c, String(Career.user_team(c).id))
	if ci < 0:
		return {}
	var cp: Dictionary = c.caps[ci]
	var level := int(c.level)
	var target := int(objective_for(c, level, int(c.user), ambition_of(String(cp.team))).rank)
	var verdict := _verdict(rank, target)
	if champion:
		verdict = "exceeded" if target > 1 else "met"
	var d: float = {"exceeded": 18.0, "met": 10.0, "missed": -10.0, "failed": -22.0}[verdict]
	var role := String(Career._me_role(c))
	var bar: float = float(Career.CALL_UP[role][mini(level, 2)])
	var example := "average"
	if matches >= 3 and avg_pts >= bar * 0.9:
		d += 5.0
		example = "led from the front"
	elif matches < 3 or avg_pts < float(Career.DROP_BELOW[role]) * 1.6:
		d -= 8.0
		example = "did not lead by example"
	if float(cp.fans) < 30.0:
		d -= 6.0
	cp["conf"] = _clamp(float(cp.conf) + d)
	cp["seasons"] = int(cp.seasons) + 1
	var out := {"verdict": verdict, "example": example, "conf": roundi(float(cp.conf)), "team": String(cp.name), "stripped": false, "slot": String(cp.slot)}
	if float(cp.conf) <= SACK_AT:
		out["stripped"] = true
		c.cap_hist.append("Season %d: lost the captaincy of %s." % [int(c.season), String(cp.name)])
		c.caps.remove_at(ci)
		c["cap_cool"] = CAP_COOLDOWN + 1
		c.rep = _clamp(float(c.rep) - 5.0)
	else:
		c.cap_hist.append("Season %d: captain of %s, %s." % [int(c.season), String(cp.name), verdict])
	while c.cap_hist.size() > 30:
		c.cap_hist.pop_front()
	return out

static func release_caps_not_here(c: Dictionary) -> Array:
	## A call-up adds a team and keeps the others; a drop takes one away. The captaincy of a team he has left passes to a team-mate; the others stay his.
	var out: Array = []
	var here: Dictionary = {}
	for m in c.player.get("mem", []):
		here[String(c.levels[int(m.level)][int(m.team_i)].id)] = true
	c.player["team_id"] = String(Career.user_team(c).id)
	var keep: Array = []
	for cp in c.caps:
		if here.has(String(cp.team)):
			keep.append(cp)
		else:
			out.append(String(cp.name))
			c.cap_hist.append("Season %d: handed over the captaincy of %s." % [int(c.season), String(cp.name)])
	c.caps = keep
	return out

static func player_rep_after_season(c: Dictionary, avg: float, matches: int, champion: bool, called_up: bool, dropped: bool, level: int) -> float:
	## A player's reputation follows his own figures against what his level asks of him, a trophy and a call-up. It rises slowly.
	var role := String(Career._me_role(c))
	var bar: float = float(Career.CALL_UP[role][mini(level, 2)]) * (1.1 if level == 3 else 1.0)
	var d := 0.0
	if matches >= 3:
		d = clampf((avg / bar - 0.75) * 14.0, -3.0, 9.0)
	else:
		d = -1.0
	if champion:
		d += 3.0
	if called_up:
		d += 3.0
	if dropped:
		d -= 4.0
	if d > 0.0:
		d *= clampf(1.2 - float(c.rep) / 100.0, 0.3, 1.0)       # the better known you are, the less one more good season adds
	c.rep = _clamp(float(c.rep) + d)
	if int(c.get("cap_cool", 0)) > 0:
		c["cap_cool"] = int(c.cap_cool) - 1
	return d

# ------------------------------------------------------------------------------------------------ validation
static func valid(c: Dictionary) -> bool:
	## Shape and rule checks used by Career.valid and the invariants tests. Careers saved before jobs existed pass (ensure() adds the fields).
	if not c.has("posts"):
		return true
	if typeof(c.posts) != TYPE_ARRAY or c.posts.size() > 2:
		return false
	var slots := {}
	for p in c.posts:
		if typeof(p) != TYPE_DICTIONARY:
			return false
		for k in ["team", "conf", "fans", "spirit", "level", "obj"]:
			if not p.has(k):
				return false
		if typeof(p.team) != TYPE_STRING or typeof(p.level) != TYPE_INT or p.level < 0 or p.level > 3:
			return false
		for k in ["conf", "fans", "spirit"]:
			if typeof(p[k]) not in [TYPE_FLOAT, TYPE_INT] or float(p[k]) < 0.0 or float(p[k]) > 100.0:
				return false
		var s := slot_of(int(p.level))
		if slots.has(s):
			return false                         # one club and one country at a time, never more
		slots[s] = true
	if c.has("rep") and (typeof(c.rep) not in [TYPE_FLOAT, TYPE_INT] or float(c.rep) < 0.0 or float(c.rep) > 100.0):
		return false
	for k in ["offers", "windows", "log", "caps", "cap_hist"]:
		if c.has(k) and typeof(c[k]) != TYPE_ARRAY:
			return false
	if c.has("caps"):
		var cs := {}
		for cp in c.caps:
			if typeof(cp) != TYPE_DICTIONARY or not cp.has("team") or not cp.has("slot") or not cp.has("conf") or typeof(cp.slot) != TYPE_STRING:
				return false
			if not ["club", "state", "country"].has(String(cp.slot)) or cs.has(String(cp.slot)):
				return false                         # at most one captaincy in each of: club or league, state, country
			if typeof(cp.conf) not in [TYPE_FLOAT, TYPE_INT] or float(cp.conf) < 0.0 or float(cp.conf) > 100.0:
				return false
			cs[String(cp.slot)] = true
	return true
