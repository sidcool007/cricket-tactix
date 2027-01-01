extends Node
## Global app state: profile/settings, navigation, active match, persistence, career stats.

signal toast(text: String, kind: String)

const SCREENS := {
	"studio": "res://src/ui/screens/studio_splash.gd", "splash": "res://src/ui/screens/splash_screen.gd", "menu": "res://src/ui/screens/menu_screen.gd",
	"modes": "res://src/ui/screens/modes_screen.gd", "setup": "res://src/ui/screens/setup_screen.gd",
	"match": "res://src/ui/screens/match_screen.gd", "result": "res://src/ui/screens/result_screen.gd",
	"teams": "res://src/ui/screens/teams_screen.gd", "stats": "res://src/ui/screens/stats_screen.gd",
	"settings": "res://src/ui/screens/settings_screen.gd", "tournament": "res://src/ui/screens/tournament_screen.gd",
	"challenges": "res://src/ui/screens/challenges_screen.gd", "gallery": "res://src/ui/screens/gallery_screen.gd", "credits": "res://src/ui/screens/credits_screen.gd",
	"roster": "res://src/ui/screens/roster_screen.gd", "career": "res://src/ui/screens/career_screen.gd", "calendar": "res://src/ui/screens/calendar_screen.gd",
}
const ACHIEVEMENTS := {
	"first_win": ["First Victory", "Win your first match."],
	"century": ["Century!", "Score 100 in an innings."],
	"fifty": ["Half-century", "Score 50 in an innings."],
	"sixes10": ["Six Machine", "Hit 8+ sixes in a match."],
	"fifer": ["Four-for", "Take 4+ wickets with one bowler."],
	"vet_win": ["Veteran Slayer", "Beat the Veteran AI."],
	"legend_win": ["Legend Slayer", "Beat the Legend AI."],
	"defend_low": ["Defender", "Defend a total of 140 or fewer."],
	"super_win": ["Super Over Hero", "Win a match in a super over."],
	"cup": ["Tactix Cup Champions", "Win the tournament."],
	"stars5": ["Challenge Hunter", "Earn 10 challenge stars."],
	"wins10": ["Ten Wins", "Win 10 matches."],
	"wins25": ["Serial Winner", "Win 25 matches."],
	"matches25": ["Regular", "Play 25 matches."],
	"runs1000": ["Run Machine", "Score 1,000 career runs."],
	"wkts100": ["Wicket Hunter", "Take 100 career wickets."],
	"streak3": ["On a Roll", "Reach a 3-day daily challenge streak."],
	"level5": ["Rising Captain", "Reach captaincy level 5."],
	"level10": ["Seasoned Captain", "Reach captaincy level 10."],
}

var world: Array = []
var profile: Dictionary = {}
var cm: CricketMatch = null          # active match
var cm_ctx: Dictionary = {}          # how the active match was launched (mode, tournament fixture, scenario)
var main: Control
var _stack: Array = []

# ------------------------------------------------------------------------------ career (a league ladder; each season is a Cup on that league's teams)
var career: Dictionary = {}          # the active career, loaded from its own save slot
var career_active := false           # true while the Cup screens show the career league instead of the base world
var _base_world: Array = []
var _cup_backup: Dictionary = {}

func load_career() -> void:
	career = {}
	var d := SaveStore.read("career")
	if not d.is_empty() and d.has("c") and Career.valid(d.c):
		career = d.c
		Standing.ensure(career)             # a career saved before jobs, boards and captaincy existed gets those fields
		Cal.ensure_season(career)           # ... and one saved before the calendar existed gets its season's calendar
	elif SaveStore.has_files("career"):
		SaveStore.quarantine("career")
		notify("Your career file could not be read (it was damaged), so it was set aside.", "error")

func save_career() -> bool:
	if career.is_empty():
		return false
	if career_active:
		career["t"] = profile.tournament
	Cal.sync(career)
	var cur_t: Dictionary = career.get("t", {})
	if Cal.exists(career):
		career["t"] = {}                          # the calendar holds the Cups: the current one is not written twice (Cal.rebind restores it on load)
	var ok := SaveStore.write("career", {"c": career})
	career["t"] = cur_t
	return ok

func start_career(kind: String, team_i: int, diff: int, spec: Dictionary = {}) -> void:
	## kind "captain": run a club up the ladder. kind "player": create a cricketer (spec: name, role, hand, kind) and play only his decisions.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var sd: int = rng.randi() & 0x7fffffff
	career = Career.create(kind, 0, team_i, sd, diff)
	if kind == "player":
		var me := Career.create_player(Career.user_team(career), spec, sd)
		Career.place_player(career, 0, team_i, me)
		career["player"] = {"id": Career.ME, "focus": "", "season": Career.empty_stats(), "career": Career.empty_stats(), "spec": spec}
	Cal.ensure_season(career)
	save_career()

func career_route() -> void:
	## Called by the Cup screen: the person's next fixture is the next one in calendar order, which may be another competition than the Cup on screen.
	## Where two of his teams play in the same week the one with the higher duty is chosen and the other is played without him now.
	if not career_active or not Cal.exists(career):
		return
	career["t"] = profile.tournament
	Cal.sync(career)
	var seq0: int = int(career.get("cal_seq", 0))
	var i := Cal.next_item(career)
	var fresh: Array = career.get("cal_notes", [])
	if int(career.get("cal_seq", 0)) > seq0 and not fresh.is_empty():
		notify(String(fresh.back()), "info")                    # the fixtures played without him while he was on duty elsewhere
	if i < 0 or i == int(career.cal.get("active", -1)):
		save_career()
		return
	leave_career()
	Cal.activate(career, i)
	save_career()
	enter_career()

func career_prepare_next() -> bool:
	## The person presses PLAY: the calendar picks his next fixture (a team of higher duty wins a clash, the other team's match is played without him now),
	## and the career points at that Cup.
	if career.is_empty():
		return false
	leave_career()
	if Cal.exists(career):
		var i := Cal.next_item(career)
		if i >= 0:
			Cal.activate(career, i)
		save_career()
	return enter_career()

func career_note_sim(res: Dictionary) -> void:
	## A season fixture the AI played for the user: the person's player's figures come from the fixture's summary lines.
	if career_active and String(career.kind) == "player":
		Career.record_stats(career, Career.stats_from_lines(res.get("lines", []), String(profile.tournament.get("format", "T20"))))
		save_career()

func finish_career_season() -> Dictionary:
	## The season's Cup is over: record it, move teams between leagues, age and renew the world. Returns the summary the career screen shows.
	if career.is_empty():
		return {}
	if career_active:
		career["t"] = profile.tournament
		leave_career()
	if not Cal.season_done(career):
		return {}
	var sm := Career.finish_season(career)
	save_career()
	return sm

func end_career() -> void:
	leave_career()
	career = {}
	SaveStore.remove("career")

func enter_career() -> bool:
	if career_active:
		return true
	if career.is_empty():
		return false
	_base_world = world
	_cup_backup = profile.tournament
	world = Roster.apply(career.levels[career.level], profile.get("roster", Roster.empty()))
	profile.tournament = career.t
	career_active = true
	return true

func leave_career() -> void:
	if not career_active:
		return
	career["t"] = profile.tournament
	save_career()
	world = _base_world
	profile.tournament = _cup_backup
	career_active = false

func _ready() -> void:
	load_profile()
	rebuild_world()
	load_career()

func load_profile() -> void:
	## Defaults first, then the saved profile merged over them (so a profile saved by an older build gains any new fields).
	## A profile file that exists but cannot be read is set aside as .corrupt and reported, never silently replaced by a blank career.
	profile = _default_profile()
	var saved := SaveStore.read("profile")
	if not saved.is_empty():
		_merge(profile, saved)
		if not Tournament.valid(profile.tournament):
			profile.tournament = {}          # an unusable cup is dropped; the rest of the profile stays
			cup_dropped = true
	elif SaveStore.has_files("profile"):
		SaveStore.quarantine("profile")
		profile_damaged = true
	Sfx.apply(profile.settings)

var cup_dropped := false         ## set when a saved Tactix Cup had an unusable shape and was reset (stats and progress are kept)
var profile_damaged := false     ## set when load_profile() had to set a damaged profile aside; the menu reports it once

func _default_profile() -> Dictionary:
	return {"v": 1, "settings": {"master": 0.9, "sfx": 0.9, "crowd": 0.5, "music": 0.6, "mute": false, "anim": 1, "hints": true, "vibrate": true, "calm": false, "diff": 1, "team": 0, "overs": 20},
		"stats": {"matches": 0, "wins": 0, "runs": 0, "wickets": 0, "fours": 0, "sixes": 0, "best": 0, "best_name": "", "best_fig": ""},
		"history": [], "stars": {}, "ach": {}, "cups": 0, "tournament": {},
		"daily": {"done_day": -1, "streak": 0, "best": 0, "wins": 0}, "xp": 0, "roster": {"v": 1, "teams": {}, "players": {}}, "tips": {}}

func _merge(dst: Dictionary, src: Dictionary) -> void:
	## Saved values replace defaults, but only when they have the same kind of value (a number for a number, a list for a list). A field of the wrong
	## kind keeps its default, so one bad field cannot take the rest of the profile down.
	for k in src:
		if not dst.has(k):
			dst[k] = src[k]
			continue
		var a = dst[k]
		var b = src[k]
		if typeof(a) == TYPE_DICTIONARY and typeof(b) == TYPE_DICTIONARY:
			_merge(a, b)
		elif typeof(a) == typeof(b) or (typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]) or typeof(a) == TYPE_NIL:
			dst[k] = b

func reset_career() -> void:
	## Erases stats, stars, achievements, history, the cup, daily progress and XP. Settings are kept. Any saved match goes too.
	var keep: Dictionary = profile.settings
	var keep_roster: Dictionary = profile.get("roster", Roster.empty())      # the names the player typed are content, not progress
	var keep_tips: Dictionary = profile.get("tips", {})
	profile = _default_profile()
	profile.settings = keep
	profile.roster = keep_roster
	profile.tips = keep_tips
	discard_match()
	save_profile()

func rebuild_world() -> void:
	## The built-in fictional world with the player's own name edits layered on top.
	world = Roster.apply(Content.world(), profile.get("roster", Roster.empty()))

func set_roster(ov: Dictionary) -> void:
	profile["roster"] = ov
	save_profile()
	rebuild_world()

func save_profile() -> void:
	if career_active:
		var tmp: Dictionary = profile.tournament            # the career's Cup must never be written into the profile's own Cup slot
		profile.tournament = _cup_backup
		SaveStore.write("profile", profile)
		profile.tournament = tmp
		save_career()
	else:
		SaveStore.write("profile", profile)

func set_setting(k: String, v: Variant) -> void:
	profile.settings[k] = v
	Sfx.apply(profile.settings)
	save_profile()

func setting(k: String) -> Variant:
	return profile.settings.get(k, _default_profile().settings.get(k))

# ------------------------------------------------------------------------------ navigation
func go(name: String, args: Dictionary = {}, push: bool = true) -> void:
	if push and main.current_name != "" and main.current_name != "splash" and main.current_name != "studio":
		_stack.append({"name": main.current_name, "args": main.current_args})
	main.show_screen(name, args)

func back() -> void:
	if _stack.is_empty():
		go("menu", {}, false)
		return
	var p: Dictionary = _stack.pop_back()
	main.show_screen(p.name, p.args)

func stack_empty() -> bool:
	return _stack.is_empty()

func clear_stack() -> void:
	_stack.clear()

func show_tip(id: String, text: String) -> bool:
	## A short hint shown once, at the moment it is useful (never a long tutorial). Returns true if it was shown now.
	var tips: Dictionary = profile.get("tips", {})
	if tips.has(id):
		return false
	tips[id] = true
	profile["tips"] = tips
	save_profile()
	notify(text, "info")
	return true

func notify(text: String, kind: String = "info") -> void:
	toast.emit(text, kind)

# ------------------------------------------------------------------------------ match lifecycle
func check_save_health() -> bool:
	## A save file exists but cannot be read (damaged, truncated, from a newer build): tell the player instead of silently
	## dropping the resume option, and keep the damaged file aside. Returns true if that happened.
	if not SaveStore.has_files("match"):
		return false
	var d := SaveStore.read("match")
	# a file that reads cleanly can still describe an impossible match (another version, an edit, a bug): it is set aside and reported too,
	# instead of the resume option vanishing without a word
	if d.is_empty() or not d.has("m") or not CricketMatch.valid_save(d.m):
		SaveStore.quarantine("match")
		notify("A saved match was found but could not be restored (the file was damaged). It was set aside. Your career stats are safe.", "error")
		return true
	return false

func has_saved_match() -> bool:
	var d := SaveStore.read("match")
	return not d.is_empty() and d.has("m") and CricketMatch.valid_save(d.m) and d.m.get("phase", "") != "done"

func saved_match_summary() -> Dictionary:
	var d := SaveStore.read("match")
	if d.is_empty() or not d.has("m") or not CricketMatch.valid_save(d.m):
		return {}
	var m := CricketMatch.from_save(d.m)
	var inn: Dictionary = m.cur() if m.s.cur >= 0 else {}
	var mode_name: String = {"quick": "Quick Match", "tournament": "Tactix Cup", "scenario": "Challenge"}.get(String(d.get("ctx", {}).get("mode", "quick")), "Match")
	if inn.is_empty():
		return {"teams": "%s v %s" % [m.s.teams[0].abbr, m.s.teams[1].abbr], "line": "Toss pending  ·  %s" % mode_name}
	return {"teams": "%s v %s" % [m.s.teams[0].abbr, m.s.teams[1].abbr], "line": "%s %d/%d (%s ov)  ·  Innings %d  ·  %s" % [m.s.teams[inn.bat].abbr, inn.runs, inn.wkts, m.over_text(inn.balls), m.s.cur + 1, mode_name],
		"innings": m.s.cur + 1}

var _save_warned := false

func save_match() -> bool:
	if cm == null:
		return false
	var wrote := SaveStore.write("match", {"m": cm.s, "ctx": cm_ctx})
	if not wrote and not _save_warned:
		_save_warned = true   # tell the player once; the last good checkpoint is still intact
		notify("Could not save progress. Free up some storage.", "error")
	elif wrote:
		_save_warned = false
		if _trace_saves:
			print("SAVED_MATCH phase=%s ball=%d sha=%s" % [cm.s.phase, int(cm.s.ball_counter), SaveStore.digest(cm.s)])
	return wrote

var _trace_saves: bool = OS.get_environment("CT_TRACE_SAVES") != ""   ## developer trace for the kill-and-resume journey test (tests/journey_kill.sh)

func load_match() -> bool:
	var d := SaveStore.read("match")
	if d.is_empty() or not d.has("m"):
		return false
	if not CricketMatch.valid_save(d.m):
		SaveStore.quarantine("match")
		notify("Your saved match could not be read, so it was set aside.", "error")
		return false
	cm = CricketMatch.from_save(d.m)
	cm_ctx = d.get("ctx", {})
	return _align_with_ctx(cm_ctx)           # a career match resumes inside its own league

func _align_with_ctx(ctx: Dictionary) -> bool:
	## A saved match belongs either to the base Cup or to a career league; make the Cup screens and records point at the right one first.
	var want: bool = bool(ctx.get("career", false))
	if want and not career_active:
		return enter_career()
	if not want and career_active:
		leave_career()
	return true

func recover_finished_match() -> Dictionary:
	## The final ball is checkpointed like every other ball, but the result is only recorded when the match screen reaches the result
	## screen, a second or two later. If the app is killed in between, the save holds a finished match that has_saved_match() rightly
	## does not offer to resume. Record it now (once) so the result is never lost; returns the result summary, or {} if there is nothing to do.
	var d := SaveStore.read("match")
	if d.is_empty() or not d.has("m") or not CricketMatch.valid_save(d.m) or d.m.get("phase", "") != "done":
		return {}
	var m := CricketMatch.from_save(d.m)
	if _already_recorded(m):
		clear_match()           # killed after recording but before the file was cleared: nothing to count
		return {}
	cm = m
	cm_ctx = d.get("ctx", {})
	if not _align_with_ctx(cm_ctx):
		return {}
	return complete_match()

func clear_match() -> void:
	SaveStore.remove("match")

func settle_unfinished_cup_match() -> bool:
	## A Tactix Cup match that was started and never finished (left, or replaced by another match) counts as a forfeit.
	## Without this, starting any other match overwrote the save and the fixture stayed pending: a free retry of a losing game.
	var d := SaveStore.read("match")
	if d.is_empty() or not d.has("m"):
		return false
	var ctx: Dictionary = d.get("ctx", {})
	if ctx.get("mode", "") != "tournament" or d.m.get("phase", "") == "done":
		return false
	var old := CricketMatch.from_save(d.m)
	if _already_recorded(old):
		return false
	var was_active := career_active
	if not _align_with_ctx(ctx):
		return false
	var settled := false
	if not profile.tournament.is_empty():
		_mark_recorded(old)
		_record_tournament(old, ctx, true)
		settled = true
	if was_active != career_active:                  # put the screens back where they were
		if was_active:
			enter_career()
		else:
			leave_career()
	return settled

func start_match(m: CricketMatch, ctx: Dictionary) -> void:
	settle_unfinished_cup_match()
	cm = m
	cm_ctx = ctx
	save_match()
	_stack.clear()
	go("match", {}, false)

func discard_match() -> void:
	clear_match()
	cm = null
	cm_ctx = {}

# ------------------------------------------------------------------------------ results & career
static func better_figures(w: int, r: int, best_w: int, best_r: int) -> bool:
	## Bowling figures w/r beat the best so far: more wickets, or the same wickets for fewer runs.
	return w > best_w or (w == best_w and r < best_r)

func finish_match() -> Dictionary:
	## Records a completed match into the profile. Returns summary data for the result screen.
	var m := cm
	var r: Dictionary = m.s.result
	var user: int = m.s.user
	var st: Dictionary = profile.stats
	var won: bool = r.get("winner", -1) == user and r.type == "win"
	var newly: Array = []
	var best_runs := 0
	var sixes := 0
	var fours := 0
	var runs := 0
	var top_wk := 0
	for n in m.s.inn:
		if n.synthetic or n.so:
			continue
		if n.bat == user:
			for i in 11:
				var bc: Dictionary = n.bc[i]
				runs += bc.runs
				fours += bc.fours
				sixes += bc.sixes
				if bc.runs > best_runs:
					best_runs = bc.runs
					if m.s.scenario == "" and bc.runs > st.best:       # career records come from full matches only, like every other career figure
						st.best = bc.runs
						st.best_name = m.s.teams[user].xi[i].name
		else:
			for i in 11:
				top_wk = maxi(top_wk, n.wc[i].wkts)
	var wk := 0
	for n in m.s.inn:
		if not n.synthetic and not n.so and n.bowl == user:
			wk += n.wkts
	var first_user_total := 0
	for n in m.s.inn:
		if not n.synthetic and n.bat == user and n.target == 0:
			first_user_total = n.runs
	if m.s.scenario == "":
		# best bowling: most wickets, then fewest runs, by one of the user's bowlers in this match
		for n in m.s.inn:
			if n.synthetic or n.so or n.bowl != user:
				continue
			for i in 11:
				var wcard: Dictionary = n.wc[i]
				if wcard.balls <= 0:
					continue
				var cur_w := -1
				var cur_r := 0
				if String(st.get("best_fig", "")).contains("/"):
					cur_w = int(String(st.best_fig).split("/")[0])
					cur_r = int(String(st.best_fig).split("/")[1])
				if better_figures(int(wcard.wkts), int(wcard.runs), cur_w, cur_r):
					st["best_fig"] = "%d/%d" % [wcard.wkts, wcard.runs]
					st["best_fig_name"] = m.s.teams[user].xi[i].name
		st.matches += 1
		st.wins += 1 if won else 0
		st.runs += runs
		st.wickets += wk
		st.fours += fours
		st.sixes += sixes
		var line := {"date": Time.get_datetime_string_from_system(false, true), "a": m.s.teams[0].abbr, "b": m.s.teams[1].abbr, "user": user,
			"text": r.text, "won": won, "mode": cm_ctx.get("mode", "quick"), "diff": m.s.diff,
			"s0": _score_text(m, 0), "s1": _score_text(m, 1), "mom": r.get("mom", {}).get("name", "")}
		profile.history.push_front(line)
		if profile.history.size() > 40:
			profile.history.resize(40)
	var unlock := func(id: String) -> void:
		if not profile.ach.has(id):
			profile.ach[id] = Time.get_unix_time_from_system()
			newly.append(id)
	if won:
		unlock.call("first_win")
		if m.s.diff >= 2: unlock.call("vet_win")
		if m.s.diff >= 3: unlock.call("legend_win")
		if r.get("super", false): unlock.call("super_win")
		if first_user_total > 0 and first_user_total <= 140 and m.s.inn[0].bat == user and m.s.scenario == "":
			unlock.call("defend_low")
	if best_runs >= 100: unlock.call("century")
	if best_runs >= 50: unlock.call("fifty")
	if sixes >= 8: unlock.call("sixes10")
	if top_wk >= 4: unlock.call("fifer")
	if st.wins >= 10: unlock.call("wins10")
	if st.wins >= 25: unlock.call("wins25")
	if st.matches >= 25: unlock.call("matches25")
	if st.runs >= 1000: unlock.call("runs1000")
	if st.wickets >= 100: unlock.call("wkts100")
	if int(profile.daily.get("best", 0)) >= 3: unlock.call("streak3")
	var xp_gain := 0
	if m.s.scenario == "":
		xp_gain = match_xp(won, runs, wk, fours, sixes, int(m.s.diff), Rules.xp_overs(m.s.inn[0].rules))
	var lv_before: int = level_info().level
	profile.xp = int(profile.get("xp", 0)) + xp_gain
	var lv_after: int = level_info().level
	if lv_after >= 5: unlock.call("level5")
	if lv_after >= 10: unlock.call("level10")
	save_profile()
	clear_match()
	return {"won": won, "newly": newly, "runs": runs, "wk": wk, "xp": xp_gain, "level_up": lv_after > lv_before, "level_before": lv_before, "level": lv_after,
		"best_runs": best_runs, "fours": fours, "sixes": sixes}

# ------------------------------------------------------------------------------ captaincy level (cosmetic progression only)
const RANKS := ["Club Rookie", "Club Regular", "County Pro", "Domestic Star", "Franchise Captain", "National Captain", "Tactical Master", "Cricket Legend"]

## XP for a finished match: effort counts as well as winning, harder AI pays more. It never changes how matches resolve.
func match_xp(won: bool, runs: int, wk: int, fours: int, sixes: int, diff: int, overs: int = 20) -> int:
	return Progress.match_xp(won, runs, wk, fours, sixes, diff, overs)

func trail_color() -> Color:
	return Trails.color_for(String(profile.get("trail", "gold")), int(level_info().level))

## Level n needs 150 * n XP to reach n+1 (so level 10 is ~6.7k XP in total).
func level_info() -> Dictionary:
	var xp := int(profile.get("xp", 0))
	var lv := 1
	var need := 150
	while xp >= need and lv < 99:
		xp -= need
		lv += 1
		need = 150 * lv
	return {"level": lv, "xp": xp, "need": need, "title": RANKS[mini((lv - 1) / 3, RANKS.size() - 1)]}

func _score_text(m: CricketMatch, side: int) -> String:
	var parts: Array = []
	for n in m.s.inn:
		if n.so:
			continue
		if n.bat == side:
			parts.append("%d/%d" % [n.runs, n.wkts])
	return " & ".join(parts)

## Star thresholds, derived from each scenario's own starting position so that three stars is always reachable (the old fixed
## numbers made "Last Over Thriller" and "Defend the Death" capped at two). Scoring and the on-screen criteria both read this.
func star_thresholds(sc: Dictionary) -> Dictionary:
	match String(sc.get("mode", "")):
		"chase":
			var w0: int = 10 - int(sc.get("wk_down", 0))
			var l0: int = int(sc.get("balls_left", 6))
			var two_w := maxi(1, ceili(w0 / 2.0))
			return {"w_two": two_w, "w_three": maxi(two_w, ceili(w0 * 0.8)), "b_three": maxi(2, roundi(l0 * 0.2)), "r_two": 9999, "r_three": 9999}
		"super":
			return {"w_two": 2, "w_three": 9999, "b_three": 2, "r_two": 4, "r_three": 8}
		_:
			var t: int = int(sc.get("target_runs", 0))
			var two := maxi(3, roundi(t * 0.08))
			return {"w_two": 9999, "w_three": 9999, "b_three": 9999, "r_two": two, "r_three": maxi(two + 3, roundi(t * 0.2))}

func star_criteria(sc: Dictionary) -> String:
	var t := star_thresholds(sc)
	if String(sc.get("mode", "")) == "chase":
		return "1 star: win. 2 stars: win with %d+ wickets left. 3 stars: win with %d+ wickets left or %d+ balls to spare." % [t.w_two, t.w_three, t.b_three]
	return "1 star: win. 2 stars: win by %d+ runs. 3 stars: win by %d+ runs." % [t.r_two, t.r_three]

func scenario_stars(sc: Dictionary, m: CricketMatch) -> int:
	var r: Dictionary = m.s.result
	if r.get("winner", -1) != m.s.user:
		return 0
	var t := star_thresholds(sc)
	var stars := 1
	if r.by == "wickets":
		if r.margin >= t.w_two: stars += 1
		if r.balls_left >= t.b_three or r.margin >= t.w_three: stars += 1
	else:
		if r.margin >= t.r_two: stars += 1
		if r.margin >= t.r_three: stars += 1
	return stars

func award_stars(id: String, stars: int) -> void:
	var cur: int = profile.stars.get(id, 0)
	if stars > cur:
		profile.stars[id] = stars
	var total := 0
	for k in profile.stars:
		total += profile.stars[k]
	if total >= 10 and not profile.ach.has("stars5"):
		profile.ach["stars5"] = Time.get_unix_time_from_system()
		notify("Achievement: Challenge Hunter", "gold")
	save_profile()

func total_stars() -> int:
	var t := 0
	for k in profile.stars:
		t += profile.stars[k]
	return t

# ------------------------------------------------------------------------------ launching matches
## Daily challenge: one scenario per calendar day (UTC), chosen deterministically from the day number.
## Offline, so a device-clock change can skip ahead; that only affects this optional streak, never match fairness.
var test_day := -1     ## tests only: when >= 0, "today" is this UTC day number instead of the system clock

static func day_of(unix_seconds: float) -> int:
	return int(floor(unix_seconds / 86400.0))      # whole UTC days since 1970-01-01; the device time zone plays no part

func today() -> int:
	return test_day if test_day >= 0 else day_of(Time.get_unix_time_from_system())

func daily_scenario() -> Dictionary:
	return Content.SCENARIOS[(today() * 7 + 3) % Content.SCENARIOS.size()]

func daily_done() -> bool:
	# >= and not ==: if the device clock is moved backwards, a day in the "future" still counts as done, so the streak cannot be farmed
	return int(profile.daily.done_day) >= today()

## Streak shown to the player; it lapses if yesterday was missed.
func daily_streak() -> int:
	var d: Dictionary = profile.daily
	return Streak.live(int(d.done_day), int(d.streak), today())

func _record_daily(won: bool) -> void:
	if not won or daily_done():
		return
	var d: Dictionary = profile.daily
	d.streak = Streak.after_win(int(d.done_day), int(d.streak), today())
	d.best = maxi(int(d.best), int(d.streak))
	d.wins = int(d.wins) + 1
	d.done_day = today()
	notify("Daily complete. %d day streak" % int(d.streak), "gold")
	save_profile()

func start_scenario(sc: Dictionary, daily: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var mine: int = profile.settings.team
	var opp: int = (mine + 1 + rng.randi() % 7) % 8
	var vd: Dictionary = Content.VENUES[rng.randi() % Content.VENUES.size()].duplicate(true)
	if sc.has("pitch"):
		vd["pitch"] = sc.pitch
	var m := new_match_for(mine, opp, {"overs": sc.overs, "diff": sc.diff, "venue": Content.make_venue(vd, rng)})
	m.setup_scenario(sc)
	start_match(m, {"mode": "scenario", "scenario": sc.id, "daily": daily})

func tournament() -> Dictionary:
	return profile.tournament

func start_tournament_match(opts: Dictionary) -> void:
	## opts carries the user's XI choices from the setup screen.
	if settle_unfinished_cup_match():
		notify("Your unfinished Cup match was counted as a forfeit.", "error")
	var t: Dictionary = profile.tournament
	var f := Tournament.user_fixture(t)
	if f.is_empty():
		notify("No fixture to play.", "error")
		return
	var opp: int = f[1] if f[0] == t.user else f[0]
	var o := opts.duplicate()
	o["diff"] = t.diff
	o["overs"] = int(t.get("overs", 20))               # a career league has its own format (Club: T10)
	if t.has("format"):
		o["format"] = String(t.format)
	if career_active and String(career.kind) == "player":
		# the person plays one cricketer: he is always in the XI and the AI captain runs everything else
		var ut: Dictionary = world[t.user]
		var xi: Array = Career.xi_for(ut)
		o["xi_user"] = xi
		o["keeper_user"] = _find_keeper(ut, xi)
		o["meta"] = {"focus": Career.ME, "captain": Standing.is_captain(career)}      # a captain also chooses the bowler and the field
	var m := new_match_for(t.user, opp, o)
	if career_active:
		career["last_xi"] = o.get("xi_user", Content.default_xi(world[t.user]))        # who played, for the injury roll after the match
	start_match(m, {"mode": "tournament", "a": f[0], "b": f[1], "tag": _fixture_tag(t, f), "career": career_active})

func _fixture_tag(t: Dictionary, f: Array) -> String:
	if t.stage == "league":
		return "L"
	for p in t.playoffs:
		if p[0] == f[0] and p[1] == f[1]:
			return p[2]
	return "F"

func _match_key(m: CricketMatch) -> String:
	return "%d" % int(m.s.seed)

func _already_recorded(m: CricketMatch) -> bool:
	return profile.get("recorded", []).has(_match_key(m))

func _mark_recorded(m: CricketMatch) -> void:
	## Remembers the last matches that have been counted, so a double tap, or resuming a match that finished just before
	## the app was killed, can never record it twice (stats, achievements, daily streak, cup progress).
	var rec: Array = profile.get("recorded", [])
	rec.append(_match_key(m))
	if rec.size() > 40:
		rec = rec.slice(rec.size() - 40)
	profile["recorded"] = rec

func complete_match() -> Dictionary:
	var m := cm
	var ctx := cm_ctx
	if _already_recorded(m):
		var user: int = m.s.user
		clear_match()
		return {"won": m.s.result.get("winner", -1) == user and m.s.result.get("type", "") == "win", "newly": [], "runs": 0, "wk": 0, "ctx": ctx, "stars": 0, "repeat": true}
	_mark_recorded(m)
	var summary := finish_match()
	summary["ctx"] = ctx
	summary["stars"] = 0
	if ctx.get("mode", "") == "scenario":
		for sc in Content.SCENARIOS:
			if sc.id == ctx.get("scenario", ""):
				var st := scenario_stars(sc, m)
				award_stars(sc.id, st)
				summary["stars"] = st
				summary["scenario"] = sc
				if ctx.get("daily", false):
					_record_daily(st > 0)
					summary["daily_streak"] = daily_streak()
	elif ctx.get("mode", "") == "tournament":
		_record_tournament(m, ctx, false)
		summary["cup"] = profile.tournament.get("stage", "") == "done"
	return summary

func forfeit_tournament_match() -> void:
	if cm != null and cm_ctx.get("mode", "") == "tournament" and not _already_recorded(cm):
		_mark_recorded(cm)
		_record_tournament(cm, cm_ctx, true)

func _record_tournament(m: CricketMatch, ctx: Dictionary, forfeit: bool) -> void:
	var t: Dictionary = profile.tournament
	if t.is_empty() or t.stage == "done":
		return
	var a: int = ctx.a
	var b: int = ctx.b
	var tag: String = ctx.tag
	var res: Dictionary
	if forfeit:
		var opp: int = b if a == t.user else a
		res = {"a": a, "b": b, "winner": opp, "ra_runs": 0, "ra_balls": 0, "rb_runs": 0, "rb_balls": 0, "text": "FORFEIT"}   # no runs or balls: a forfeit must not move anyone's net run rate
	else:
		res = Tournament.result_from_match(m, a, b, 0 if a == t.user else 1)
	if tag != "L" and res.winner < 0:
		res.winner = a
	Tournament.record(t, tag, a, b, res)
	if career_active and not forfeit and String(career.kind) == "player":
		Career.record_stats(career, Career.stats_from_match(m))
	Tournament.advance(t, world)
	var guard := 0
	while t.stage in ["semi", "final"] and not Tournament.user_alive(t) and guard < 4:
		guard += 1
		Tournament.advance(t, world)
	if career_active:
		for nt in Career.tick(career):
			notify(String(nt), "info")
	if t.stage == "done" and t.champion == t.user and not profile.ach.has("cup") and not career_active:
		profile.ach["cup"] = Time.get_unix_time_from_system()
		profile.cups += 1
		notify("Achievement: Tactix Cup Champions", "gold")
	save_profile()

# ------------------------------------------------------------------------------ helpers
func new_match_for(user_team: int, opp_team: int, o: Dictionary) -> CricketMatch:
	var ta: Dictionary = world[user_team]
	var tb: Dictionary = world[opp_team]
	var xi_a: Array = o.get("xi_user", Content.default_xi(ta))
	var xi_b: Array = Content.default_xi(tb)
	var kp_a: int = o.get("keeper_user", -1)
	if kp_a < 0:
		kp_a = _find_keeper(ta, xi_a)
	var kp_b := _find_keeper(tb, xi_b)
	var cap_a: int = o.get("captain_user", 0)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var sd: int = o.get("seed", rng.randi() & 0x7fffffff)
	var venue: Dictionary = o.get("venue", Content.pick_venue(rng))
	return CricketMatch.create({"teams": [ta, tb], "xi": [xi_a, xi_b], "captain": [cap_a, 0], "keeper": [kp_a, kp_b], "user": 0,
		"diff": o.get("diff", profile.settings.diff), "rules": (Rules.make(String(o.format)) if o.has("format") else Rules.for_overs(int(o.get("overs", 20)))), "venue": venue, "seed": sd,
		"meta": o.get("meta", {})})

func _find_keeper(team: Dictionary, xi: Array) -> int:
	var best := 0
	var bs := -1
	for j in xi.size():
		var k: int = team.squad[xi[j]].a.keeping
		if team.squad[xi[j]].role == "WK":
			k += 100
		if k > bs:
			bs = k
			best = j
	return best
