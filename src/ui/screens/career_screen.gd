extends Control
## Career hub: start a career, play the season (a Cup on this league's teams), and between seasons see the summary, sign an academy prospect and begin the next.

var f: Dictionary
var body: VBoxContainer
var summary: Dictionary = {}

func setup(a: Dictionary) -> void:
	Game.leave_career()                  # the hub works on the saved career directly; the Cup screens enter it when needed
	summary = a.get("summary", {})
	f = Frame.build(self, "Career", true, 8)
	body = f.body
	_render()

func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	if Game.career.is_empty():
		_new_career()
	else:
		_hub()

# ------------------------------------------------------------------------------------------------ new career
var new_kind := ""
var spec := {"name": "", "role": "BAT", "hand": "R", "kind": "medium"}

func _new_career() -> void:
	if new_kind == "":
		var intro := UI.label("Two ways to build a career. Both start at a small club and climb Club, State, Franchise and International. Players age, develop and retire.", 20, Tok.TEXT, "body")
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intro.custom_minimum_size = Vector2(300, 0)
		body.add_child(intro)
		for it in [["CAPTAIN CAREER", "Run the club. You make every decision, pick the team and sign academy youngsters. Finish in the top two to go up.", "captain"],
				["PLAYER CAREER", "Create your own cricketer. You decide only his batting and bowling; the team plays the rest. Score runs and take wickets to get called up.", "player"]]:
			var b := GButton.make(it[0], "primary" if it[2] == "player" else "secondary", 30)
			b.custom_minimum_size = Vector2(0, 76)
			var kind: String = it[2]
			b.pressed.connect(func():
				new_kind = kind
				_render())
			body.add_child(b)
			var d := UI.label(it[1], 18, Tok.TEXT_2, "body")
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(300, 0)
			body.add_child(d)
		return
	var sel := {"team": 0}
	if new_kind == "player":
		body.add_child(UI.label("YOUR CRICKETER", 17, Tok.GOLD, "bold"))
		var ne := LineEdit.new()
		ne.placeholder_text = "Name"
		ne.text = String(spec.name)
		ne.max_length = Roster.MAX_NAME
		ne.custom_minimum_size = Vector2(0, UI.TOUCH)
		ne.add_theme_font_size_override("font_size", 26)
		ne.text_changed.connect(func(t: String): spec.name = t)
		body.add_child(ne)
		body.add_child(_choice_row("ROLE", [["BATTER", "BAT"], ["BOWLER", "BOWL"], ["ALL-ROUNDER", "AR"], ["KEEPER", "WK"]], "role"))
		body.add_child(_choice_row("BATS", [["RIGHT-HANDED", "R"], ["LEFT-HANDED", "L"]], "hand"))
		if spec.role in ["BOWL", "AR"]:
			body.add_child(_choice_row("BOWLS", [["FAST", "fast"], ["MEDIUM", "medium"], ["OFF-SPIN", "offspin"], ["LEG-SPIN", "legspin"], ["LEFT-ARM SPIN", "slow_left"]], "kind"))
	body.add_child(UI.label("CHOOSE YOUR CLUB", 17, Tok.GOLD, "bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	var btns: Array = []
	for i in 8:
		var d: Dictionary = Career.level_def(0, i)
		var b := GButton.make(String(d.name), "tab", 20)
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = i == 0
		var ii: int = i
		b.pressed.connect(func():
			sel.team = ii
			for k in btns:
				k[1].selected = k[0] == ii)
		grid.add_child(b)
		btns.append([i, b])
	body.add_child(UI.spacer())
	var go := GButton.make("START CAREER", "primary", 32)
	go.custom_minimum_size = Vector2(0, 92)
	go.pressed.connect(func():
		Game.start_career(new_kind, int(sel.team), int(Game.profile.settings.diff), spec.duplicate())
		new_kind = ""
		_render())
	body.add_child(go)

func _choice_row(title: String, options: Array, key: String) -> Control:
	var row := UI.hbox([UI.label(title, 16, Tok.TEXT_2, "bold")], 6)
	var btns: Array = []
	for o in options:
		var b := GButton.make(String(o[0]), "tab", 18)
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = spec[key] == o[1]
		var val: String = o[1]
		b.pressed.connect(func():
			spec[key] = val
			if key == "role" and val in ["BOWL", "AR"] and spec.kind == "":
				spec.kind = "medium"
			_render())
		row.add_child(b)
		btns.append(b)
	return row

# ------------------------------------------------------------------------------------------------ hub
func _hub() -> void:
	var c: Dictionary = Game.career
	var team: Dictionary = Career.user_team(c)
	var lv: Dictionary = Career.LEVELS[int(c.level)]
	var v := UI.vbox([], 6)
	var head := UI.hbox([Crest.make(team, 56), UI.vbox([UI.label(String(team.name).to_upper(), 30, Tok.TEXT, "display"),
		UI.label("%s  ·  SEASON %d  ·  T%d" % [String(lv.name).to_upper(), int(c.season), int(lv.format)], 18, Tok.GOLD_LIGHT, "bold")], -2)], 12)
	v.add_child(head)
	v.add_child(_ladder(int(c.level)))
	v.add_child(UI.label("Seasons played %d  ·  Trophies %d" % [c.history.size(), int(c.trophies)], 18, Tok.TEXT_2, "body"))
	if String(c.kind) == "player":
		v.add_child(_player_line(c, team))
	body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 14, Tok.GOLD_DARK))
	if c.phase == "retired":
		_retired(c)
	elif c.phase == "offseason":
		_offseason(c, team)
	else:
		_season(c)
	var row := UI.hbox([], 8)
	var sq := GButton.make("SQUAD", "secondary", 22)
	sq.custom_minimum_size = Vector2(0, UI.TOUCH)
	sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sq.pressed.connect(func():
		Game.enter_career()
		Game.go("teams", {"team": int(c.user)}))
	row.add_child(sq)
	var end := GButton.make("END CAREER", "ghost", 20)
	end.custom_minimum_size = Vector2(0, UI.TOUCH)
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.pressed.connect(_confirm_end)
	row.add_child(end)
	body.add_child(row)

func _me(team: Dictionary) -> Dictionary:
	for p in team.squad:
		if String(p.id) == Career.ME:
			return p
	return {}

func _player_line(c: Dictionary, team: Dictionary) -> Control:
	var me := _me(team)
	if me.is_empty():
		return UI.label("", 16)
	var ss: Dictionary = c.player.get("season", Career.empty_stats())
	var line := "%s  ·  age %d  ·  rated %d  ·  potential %d" % [String(me.name), int(me.age), Pl.overall(me), int(me.pot)]
	var l1 := UI.label(line, 19, Tok.GOLD_LIGHT, "bold")
	l1.clip_text = true
	var l2 := UI.label("This season: %d matches  ·  %d runs  ·  %d wickets" % [int(ss.matches), int(ss.runs), int(ss.wkts)], 18, Tok.TEXT_2, "body")
	return UI.vbox([l1, l2], 0)

func _ladder(level: int) -> Control:
	var h := UI.hbox([], 6)
	for i in 4:
		var l := UI.label(String(Career.LEVELS[i].short), 16, Tok.GOLD if i == level else Tok.TEXT_2, "bold" if i == level else "body", HORIZONTAL_ALIGNMENT_CENTER)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		var p := UI.panel(l, Color(Tok.GOLD, 0.18) if i == level else Color(0, 0, 0, 0.0), 8, 6, Tok.GOLD_DARK if i == level else Tok.DIVIDER)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(p)
	return h

func _season(c: Dictionary) -> void:
	var t: Dictionary = c.t
	var lv: Dictionary = Career.LEVELS[int(c.level)]
	var started: bool = int(t.get("round", 0)) > 0 or t.get("stage", "league") != "league"
	var msg := "A league of eight: 7 rounds, then the top four play semi-finals and a final. Finish in the top two to go up a level."
	if int(c.level) == 3:
		msg = "The top level. Win the league and the trophy; the bottom two are relegated."
	var l := UI.label(msg, 19, Tok.TEXT_2, "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	body.add_child(l)
	if String(t.get("stage", "league")) != "done":
		var nxt := _next_match_card(c)
		if nxt != null:
			body.add_child(nxt)
	if String(c.kind) == "captain":
		body.add_child(_coach_report(c))
	body.add_child(_table_card(c))
	body.add_child(UI.spacer())
	var play := GButton.make("CONTINUE SEASON" if started else "PLAY SEASON", "primary", 34)
	play.custom_minimum_size = Vector2(0, 100)
	play.glyph = "play"
	play.pressed.connect(func():
		if Game.enter_career():
			Game.go("tournament"))
	body.add_child(play)

func _table_card(c: Dictionary) -> Control:
	var v := UI.vbox([UI.label("LEAGUE TABLE", 16, Tok.GOLD, "bold")], 2)
	var teams: Array = c.levels[int(c.level)]
	var rows: Array = Tournament.table(c.t)
	var hdr := UI.hbox([UI.label("#", 18, Tok.TEXT_2, "bold"), UI.label("TEAM", 18, Tok.TEXT_2, "bold"), UI.spacer(), UI.label("P", 18, Tok.TEXT_2, "bold"), UI.label("W", 18, Tok.TEXT_2, "bold"), UI.label("PTS", 18, Tok.TEXT_2, "bold")], 14)
	v.add_child(hdr)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var me: bool = int(r.team) == int(c.user)
		var col: Color = Tok.GOLD_LIGHT if me else Tok.TEXT
		var nm := UI.label(String(teams[int(r.team)].name), 20, col, "bold" if me else "body")
		nm.clip_text = true
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.hbox([UI.label(str(k + 1), 20, col, "bold"), nm, UI.label(str(r.p), 20, col, "body"), UI.label(str(r.w), 20, col, "body"), UI.label(str(r.pts), 20, col, "bold")], 14))
		if k == 3:
			v.add_child(UI.divider())
	return UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER)

func _coach_report(c: Dictionary) -> Control:
	## The assistant coach looks after injuries, healing and replacements; this is his report to the captain.
	var team: Dictionary = Career.user_team(c)
	var hurt: Array = Career.injured_list(team)
	var rows: Array = [UI.label("ASSISTANT COACH", 16, Tok.GOLD, "bold")]
	if hurt.is_empty():
		rows.append(UI.label("The squad is fully fit. I pick the XI from the fit players and tell you who comes in.", 18, Tok.TEXT_2, "body"))
	else:
		for k in mini(hurt.size(), 4):
			var p: Dictionary = hurt[k]
			var r := UI.label("%s  ·  %s  ·  back in %d match%s" % [Pl.short_name(p), String(p.inj.name), int(p.inj.m), "" if int(p.inj.m) == 1 else "es"], 18, Tok.DANGER.lightened(0.2), "body")
			r.clip_text = true
			rows.append(r)
		if hurt.size() > 4:
			rows.append(UI.label("and %d more" % (hurt.size() - 4), 16, Tok.TEXT_2, "body"))
	var notes: Array = c.get("notes", [])
	if not notes.is_empty():
		var nl := UI.label(String(notes.back()), 17, Tok.TEXT, "body")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size = Vector2(300, 0)
		rows.append(nl)
	for r in rows:
		if r is Label and r.autowrap_mode == TextServer.AUTOWRAP_OFF and r.text.length() > 40:
			r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r.custom_minimum_size = Vector2(300, 0)
			r.clip_text = false
	return UI.panel(UI.vbox(rows, 2), Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER)

func team_role(c: Dictionary) -> String:
	for p in Career.user_team(c).squad:
		if String(p.id) == Career.ME:
			return String(p.role)
	return "BAT"

func _next_match_card(c: Dictionary) -> Control:
	## What a player wants to know before pressing play: who is next, how they are doing, what is at stake.
	var t: Dictionary = c.t
	var f: Array = Tournament.user_fixture(t)
	if f.is_empty():
		return null
	var teams: Array = c.levels[int(c.level)]
	var opp_i: int = int(f[1]) if int(f[0]) == int(t.user) else int(f[0])
	var opp: Dictionary = teams[opp_i]
	var tb: Array = Tournament.table(t)
	var pos := 0
	var pts := 0
	for k in tb.size():
		if int(tb[k].team) == opp_i:
			pos = k + 1
			pts = int(tb[k].pts)
	var stage := String(t.get("stage", "league"))
	var head := "NEXT  ·  ROUND %d OF 7" % (int(t.get("round", 0)) + 1)
	if stage == "semi":
		head = "NEXT  ·  SEMI-FINAL"
	elif stage == "final":
		head = "NEXT  ·  THE FINAL"
	var rate := "%d against your %d" % [roundi(Career.strength(opp)), roundi(Career.strength(teams[int(t.user)]))]
	var v := UI.vbox([UI.label(head, 16, Tok.GOLD, "bold"),
		UI.label("vs %s" % String(opp.name), 26, Tok.TEXT, "display"),
		UI.label("%s in the league (%d pts)  ·  team rating %s" % [_ordinal(pos), pts, rate], 18, Tok.TEXT_2, "body")], 2)
	return UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD_DARK)

func _offseason(c: Dictionary, team: Dictionary) -> void:
	var h: Dictionary = c.history.back() if not c.history.is_empty() else {}
	if not h.is_empty():
		var verdict := "Champions!" if h.champion else "Finished %s" % _ordinal(int(h.rank))
		var fate := " Promoted." if h.promoted else (" Relegated." if h.relegated else "")
		var v := UI.vbox([UI.label("SEASON %d  ·  %s" % [int(h.season), String(Career.LEVELS[int(h.level)].name).to_upper()], 16, Tok.GOLD, "bold"),
			UI.label(verdict + fate, 28, Tok.TEXT, "display")], 2)
		if String(c.kind) == "player" and not summary.is_empty() and summary.has("player"):
			var pr: Dictionary = summary.player
			var pv := "Called up to the %s." % String(Career.LEVELS[int(c.level)].name) if pr.called_up else ("Dropped down to the %s." % String(Career.LEVELS[int(c.level)].name) if pr.dropped else "You stay at this level.")
			var pl := UI.label("%s  Your season: %d runs, %d wickets, %.0f match points on average." % [pv, int(pr.stats.runs), int(pr.stats.wkts), float(pr.avg)], 19, Tok.TEXT, "body")
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.custom_minimum_size = Vector2(300, 0)
			v.add_child(pl)
		if not summary.is_empty() and not summary.get("retired", []).is_empty():
			var rl := UI.label("Retired from your squad: " + ", ".join(summary.retired), 18, Tok.TEXT_2, "body")
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.custom_minimum_size = Vector2(300, 0)
			v.add_child(rl)
		body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER))
	if String(c.kind) == "player":
		body.add_child(UI.label("TRAINING FOCUS THIS OFF-SEASON", 16, Tok.GOLD, "bold"))
		var fr := UI.hbox([], 6)
		var fbtns: Array = []
		var cur_focus: String = String(c.player.get("focus", ""))
		if cur_focus == "":           # a sensible default for the role, so doing nothing is still training
			cur_focus = {"BOWL": "BOWLING", "AR": "POWER"}.get(String(team_role(c)), "TECHNIQUE")
			Game.career.player["focus"] = cur_focus
			Game.save_career()
		var fdesc := {"POWER": "Power and timing: more boundaries.", "TECHNIQUE": "Technique, placement and handling pace, spin, short balls and yorkers: fewer dismissals.",
			"BOWLING": "Pace or spin, accuracy, control, variation and swing: more wickets, fewer runs.", "FITNESS": "Stamina, running, agility, throwing, catching: a better all-round game and fielding.",
			"MENTAL": "Temperament: calmer under pressure."}
		var fl := UI.label("", 18, Tok.TEXT_2, "body")
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.custom_minimum_size = Vector2(300, 0)
		for f_name in Career.FOCI:
			var fb := GButton.make(String(f_name), "tab", 18)
			fb.custom_minimum_size = Vector2(0, UI.TOUCH)
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fb.selected = f_name == cur_focus
			var fname: String = f_name
			fb.pressed.connect(func():
				Game.career.player["focus"] = fname
				Game.save_career()
				fl.text = "+2 points. " + String(fdesc[fname])
				for k in fbtns:
					k[1].selected = k[0] == fname)
			fr.add_child(fb)
			fbtns.append([f_name, fb])
		body.add_child(fr)
		fl.text = "+2 points. " + String(fdesc[cur_focus])
		body.add_child(fl)
	if not c.prospects.is_empty() and String(c.kind) != "player":
		body.add_child(UI.label("ACADEMY PROSPECTS  ·  SIGN ONE", 16, Tok.GOLD, "bold"))
		for i in c.prospects.size():
			var p: Dictionary = c.prospects[i]
			var tg: Array = Pl.tags(p)
			var slot := Career.replaceable(team, String(p.role))
			var out_name := String(team.squad[slot].name) if slot >= 0 else ""
			var info := UI.vbox([UI.label("%s  ·  %s" % [String(p.name), Pl.role_name(p)], 21, Tok.TEXT, "bold"),
				UI.label("age %d  ·  rated %d  ·  potential %d%s" % [int(p.age), Pl.overall(p), int(p.pot), ("  ·  " + tg[0]) if not tg.is_empty() else ""], 18, Tok.GOLD_LIGHT, "body"),
				UI.label("replaces %s" % out_name, 18, Tok.TEXT_2, "body")], 0)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sign := GButton.make("SIGN", "secondary", 22)
			sign.custom_minimum_size = Vector2(120, UI.TOUCH)
			var pi: int = i
			sign.pressed.connect(func():
				var r := Career.sign(Game.career, pi)
				if not r.is_empty():
					Game.save_career()
					Game.notify("%s signed, %s released." % [r["in"], r["out"]], "info")
				_render())
			body.add_child(UI.panel(UI.hbox([info, sign], 8), Color(Tok.SURFACE, 0.96), 12, 10, Tok.DIVIDER))
	body.add_child(UI.spacer())
	var go := GButton.make("START SEASON %d" % int(c.season), "primary", 30)
	go.custom_minimum_size = Vector2(0, 92)
	go.pressed.connect(func():
		Career.start_season(Game.career)
		Game.save_career()
		_render())
	body.add_child(go)

static func _ordinal(n: int) -> String:
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suf]

func _retired(c: Dictionary) -> void:
	var me := _me(Career.user_team(c))
	var cs: Dictionary = c.player.get("career", Career.empty_stats())
	var v := UI.vbox([UI.label("RETIRED", 40, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label("%s hangs up the bat at %d." % [String(me.get("name", "Your cricketer")), int(me.get("age", 40))], 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label("%d seasons  ·  %d matches  ·  %d runs  ·  %d wickets  ·  %d trophies" % [c.history.size(), int(cs.matches), int(cs.runs), int(cs.wkts), int(c.trophies)], 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)], 8)
	body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 16, Tok.GOLD_DARK))
	body.add_child(UI.spacer())

func _confirm_end() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.06, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var q := UI.label("End this career?", 28, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	var sub := UI.label("The leagues, squads and history are deleted. Your match stats stay.", 20, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	var hb := UI.hbox([], 10)
	var no := GButton.make("KEEP PLAYING", "secondary", 22)
	no.custom_minimum_size = Vector2(210, UI.TOUCH)
	no.pressed.connect(func(): layer.queue_free())
	var yes := GButton.make("END CAREER", "danger", 22)
	yes.custom_minimum_size = Vector2(210, UI.TOUCH)
	yes.pressed.connect(func():
		Game.end_career()
		layer.queue_free()
		_render())
	hb.add_child(no)
	hb.add_child(yes)
	var p := UI.panel(UI.vbox([q, sub, hb], 14), Tok.SURFACE, 16, 20, Tok.DANGER)
	cc.add_child(p)
	add_child(layer)
