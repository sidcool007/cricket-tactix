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
func _new_career() -> void:
	var intro := UI.label("Take a small club to the top. Each season is a league: finish in the top two to move up a level, the bottom two go down. Players age, develop and retire; academy prospects arrive every year.", 20, Tok.TEXT, "body")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(300, 0)
	body.add_child(intro)
	body.add_child(UI.label("CHOOSE YOUR CLUB", 17, Tok.GOLD, "bold"))
	var sel := {"team": 0}
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	var btns: Array = []
	for i in 8:
		var d: Dictionary = Career.level_def(0, i)
		var b := GButton.make(String(d.name), "tab", 20)
		b.custom_minimum_size = Vector2(0, 84)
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
		Game.start_career("captain", int(sel.team), int(Game.profile.settings.diff))
		_render())
	body.add_child(go)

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
	body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 14, Tok.GOLD_DARK))
	if c.phase == "offseason":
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

func _offseason(c: Dictionary, team: Dictionary) -> void:
	var h: Dictionary = c.history.back() if not c.history.is_empty() else {}
	if not h.is_empty():
		var verdict := "Champions!" if h.champion else "Finished %s" % _ordinal(int(h.rank))
		var fate := "  Promoted." if h.promoted else ("  Relegated." if h.relegated else "")
		var v := UI.vbox([UI.label("SEASON %d  ·  %s" % [int(h.season), String(Career.LEVELS[int(h.level)].name).to_upper()], 16, Tok.GOLD, "bold"),
			UI.label(verdict + fate, 28, Tok.TEXT, "display")], 2)
		if not summary.is_empty() and not summary.get("retired", []).is_empty():
			var rl := UI.label("Retired from your squad: " + ", ".join(summary.retired), 18, Tok.TEXT_2, "body")
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.custom_minimum_size = Vector2(300, 0)
			v.add_child(rl)
		body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER))
	if not c.prospects.is_empty():
		var slot := Career.replaceable(team)
		var out_name := String(team.squad[slot].name) if slot >= 0 else ""
		body.add_child(UI.label("ACADEMY PROSPECTS  ·  SIGN ONE (REPLACES %s)" % out_name.to_upper(), 16, Tok.GOLD, "bold"))
		for i in c.prospects.size():
			var p: Dictionary = c.prospects[i]
			var tg: Array = Pl.tags(p)
			var info := UI.vbox([UI.label("%s  ·  %s" % [String(p.name), Pl.role_name(p)], 21, Tok.TEXT, "bold"),
				UI.label("age %d  ·  rated %d  ·  potential %d%s" % [int(p.age), Pl.overall(p), int(p.pot), ("  ·  " + tg[0]) if not tg.is_empty() else ""], 18, Tok.GOLD_LIGHT, "body")], 0)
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
