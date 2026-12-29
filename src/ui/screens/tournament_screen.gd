extends Control
## Tactix Cup hub: standings, next fixture, playoffs and leaders.

var f: Dictionary
var t: Dictionary

func setup(_a: Dictionary) -> void:
	if Game.career_active:
		Game.career_route()                 # the calendar decides which of the person's competitions is next
	t = Game.profile.tournament
	var ttl := "Tactix Cup"
	if Game.career_active:
		ttl = "%s · Season %d" % [Career.LEVELS[int(Game.career.level)].short.capitalize(), int(Game.career.season)]
		if Cal.exists(Game.career) and t.has("comp"):
			ttl = "%s · %s" % [String(Cal.COMPS[String(t.comp)].name), String(Rules.LABELS[String(t.get("format", "T20"))])]
	f = Frame.build(self, ttl, true, 10)
	if t.is_empty():
		_new_cup()
	else:
		_hub()

func _new_cup() -> void:
	var body: VBoxContainer = f.body
	var sel := {"team": int(Game.profile.settings.team), "diff": int(Game.profile.settings.diff)}
	var intro := UI.label("Eight teams, one trophy. Win your league rounds, make the top four, then win the semi-final and the final.", 20, Tok.TEXT, "body")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(300, 0)
	body.add_child(intro)
	var row := UI.vbox([], 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(row)
	var left := UI.vbox([UI.label("CHOOSE YOUR TEAM", 17, Tok.GOLD, "bold")], 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	row.add_child(left)
	var tbtns: Array = []
	for i in 8:
		var tm: Dictionary = Game.world[i]
		var b := GButton.make(String(tm.name).to_upper(), "tab", 17)
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = i == sel.team
		var ii: int = i
		b.pressed.connect(func():
			sel.team = ii
			for k in tbtns: k[1].selected = k[0] == ii)
		grid.add_child(b)
		tbtns.append([i, b])
	var right := UI.vbox([UI.label("DIFFICULTY", 17, Tok.GOLD, "bold")], 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var dbtns: Array = []
	for lv in Difficulty.LEVELS:
		var tl := Tile.make(String(lv.name).to_upper(), lv.desc, [Tok.SUCCESS, Tok.BLUE, Tok.WARN, Tok.DANGER][lv.id])
		tl.title_size = 30
		tl.custom_minimum_size = Vector2(0, 84)
		tl.selected = lv.id == sel.diff
		var di: int = lv.id
		tl.pressed.connect(func():
			sel.diff = di
			for k in dbtns: k[1].selected = k[0] == di)
		right.add_child(tl)
		dbtns.append([lv.id, tl])
	var go := GButton.make("START THE CUP", "primary", 32)
	go.custom_minimum_size = Vector2(0, 76)
	go.pressed.connect(func():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		Game.profile.tournament = Tournament.create(sel.team, sel.diff, rng.randi() & 0x7fffffff)
		Game.save_profile()
		Game.go("tournament", {}, false))
	body.add_child(go)

func _hub() -> void:
	var body: VBoxContainer = f.body
	var stage: String = t.stage
	var user: int = t.user
	var ut: Dictionary = Game.world[user]
	# header strip
	var stage_txt := "LEAGUE  ·  ROUND %d OF %d" % [t.round + 1, Tournament.rounds_total(t)]
	if stage == "semi": stage_txt = "SEMI-FINALS"
	elif stage == "final": stage_txt = "THE FINAL"
	elif stage == "done": stage_txt = "TOURNAMENT COMPLETE"
	f.head.add_child(UI.label(stage_txt, 24, Tok.GOLD, "display"))
	var row := UI.vbox([], 12)
	var hsc := UI.scroll(row)
	body.add_child(hsc)
	var rv := UI.vbox([], 12)
	row.add_child(rv)
	rv.add_child(_next_card())
	# standings
	var tv := UI.vbox([], 2)
	var tw := UI.vbox([UI.label("STANDINGS", 15, Tok.GOLD, "bold"), UI.panel(tv, Color(Tok.SURFACE, 0.95), 10)], 6)
	row.add_child(tw)
	var W := [30, 0, 34, 34, 34, 44, 64]
	tv.add_child(_trow(["#", "TEAM", "P", "W", "L", "PTS", "NRR"], W, Tok.TEXT_2, false))
	var tb := Tournament.table(t)
	for k in tb.size():
		var r: Dictionary = tb[k]
		var team: Dictionary = Game.world[r.team]
		var nrr := "%+.2f" % r.nrr
		var line := _trow([str(k + 1), team.name, str(r.p), str(r.w), str(r.l), str(r.pts), nrr], W, Tok.GOLD_LIGHT if r.team == user else Tok.TEXT, true)
		var pan := PanelContainer.new()
		pan.add_theme_stylebox_override("panel", Tok.box(Color(Tok.GOLD, 0.12) if r.team == user else Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 0, 0, 3))
		pan.add_child(UI.hbox([Crest.make(team, 22), line], 6))
		tv.add_child(pan)
		if k == 3:
			var d := UI.divider()
			d.color = Tok.GOLD_DARK
			tv.add_child(d)
	tv.add_child(UI.label("Top four reach the semi-finals.", 16, Tok.TEXT_2, "body"))
	row.add_child(_leaders())
	var foot := UI.hbox([UI.spacer()], 10)
	var ab := GButton.make("ABANDON CUP", "ghost", 18)
	ab.visible = not Game.career_active          # a career season cannot be abandoned: it is part of the ladder
	ab.custom_minimum_size = Vector2(230, UI.TOUCH)
	ab.pressed.connect(func(): _confirm_abandon())
	foot.add_child(ab)
	row.add_child(foot)

func _trow(cells: Array, W: Array, col: Color, bold: bool) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 6)
	for k in cells.size():
		var l := UI.label(String(cells[k]), 19, col, "bold" if bold else "body", HORIZONTAL_ALIGNMENT_LEFT if k == 1 else HORIZONTAL_ALIGNMENT_RIGHT)
		l.clip_text = true
		if W[k] > 0:
			l.custom_minimum_size = Vector2(W[k], 0)
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
	return h

func _next_card() -> Control:
	var v := UI.vbox([], 8)
	var p := UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 14, Tok.GOLD_DARK)
	if t.stage == "done":
		var won: bool = t.champion == t.user
		v.add_child(UI.label("CHAMPIONS!" if won else "CUP OVER", 44, Tok.GOLD if won else Tok.TEXT, "display", HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label(String(Game.world[t.champion].name).to_upper() + " lift the trophy.", 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		var nb := GButton.make("FINISH THE SEASON" if Game.career_active else "START A NEW CUP", "primary", 24)
		nb.custom_minimum_size = Vector2(0, 58)
		nb.pressed.connect(func():
			if Game.career_active:
				var sm: Dictionary = Game.finish_career_season()
				Game.go("career", {"summary": sm}, false)
				return
			Game.profile.tournament = {}
			Game.save_profile()
			Game.go("tournament", {}, false))
		v.add_child(nb)
		return p
	var fx := Tournament.user_fixture(t)
	if fx.is_empty():
		v.add_child(UI.label("ELIMINATED", 40, Tok.DANGER, "display", HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label("Your cup run has ended.", 20, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER))
		return p
	var opp: int = fx[1] if fx[0] == t.user else fx[0]
	var ot: Dictionary = Game.world[opp]
	var ut: Dictionary = Game.world[t.user]
	v.add_child(UI.label("YOUR NEXT MATCH", 15, Tok.GOLD, "bold"))
	v.add_child(UI.hbox([UI.spacer(), Crest.make(ut, 52), UI.label("v", 26, Tok.TEXT_2, "display"), Crest.make(ot, 52), UI.spacer()], 14))
	v.add_child(UI.label("%s  v  %s" % [ut.name, ot.name], 24, Tok.TEXT, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var rt := 0
	for tm in [ut, ot]:
		rt += int(tm.tier)
	v.add_child(UI.label("Opposition rating %d  ·  %s difficulty" % [int(ot.tier), String(Difficulty.get_level(t.diff).name)], 17, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var go := GButton.make("PLAY MATCH", "primary", 30)
	go.custom_minimum_size = Vector2(0, 64)
	go.pressed.connect(func():
		if Game.career_active and String(Game.career.kind) == "player":
			Game.start_tournament_match({})            # a player career has no squad to pick: you are in the XI
		else:
			Game.go("setup", {"mode": "tournament"}))
	v.add_child(go)
	var sim := GButton.make("SIMULATE (AI PLAYS YOUR SIDE)", "ghost", 18)
	sim.custom_minimum_size = Vector2(0, 40)
	sim.pressed.connect(_sim_user)
	v.add_child(sim)
	return p

func _sim_user() -> void:
	var fx := Tournament.user_fixture(t)
	if fx.is_empty():
		return
	var tag: String = Game._fixture_tag(t, fx)
	var res := Tournament.sim_fixture(t, fx[0], fx[1], "%s%d" % [tag, t.round], Game.world)
	if tag != "L" and res.winner < 0:
		res.winner = fx[0]
	Tournament.record(t, tag, fx[0], fx[1], res)
	Game.career_note_sim(res)
	Tournament.advance(t, Game.world)
	var guard := 0
	while t.stage in ["semi", "final"] and not Tournament.user_alive(t) and guard < 4:
		guard += 1
		Tournament.advance(t, Game.world)
	Game.save_profile()
	Game.notify(String(res.text).capitalize(), "info")
	Game.go("tournament", {}, false)

func _leaders() -> Control:
	var v := UI.vbox([], 3)
	var ld := Tournament.leaders(t)
	var cols := UI.hbox([], 14)
	for k in [["MOST RUNS", ld.runs, "runs"], ["MOST WICKETS", ld.wkts, "wkts"]]:
		var c := UI.vbox([UI.label(k[0], 14, Tok.GOLD, "bold")], 2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if k[1].is_empty():
			c.add_child(UI.label("-", 18, Tok.TEXT_2, "body"))
		for e in k[1].slice(0, 4):
			c.add_child(UI.hbox([UI.label("%s" % Pl.short_name({"name": e.name}), 17, Tok.TEXT, "body"), UI.spacer(), UI.label(str(e[k[2]]), 19, Tok.GOLD, "bold")], 4))
		cols.add_child(c)
	v.add_child(cols)
	return UI.panel(v, Color(Tok.SURFACE, 0.95), 12)

func _confirm_abandon() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var d := ColorRect.new()
	d.color = Color(0, 0, 0, 0.75)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(d)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tok.box(Tok.SURFACE, 16, Tok.DANGER, 2, 20, 20))
	cc.add_child(p)
	var q := UI.label("Abandon the Tactix Cup?", 26, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	var sub := UI.label("Your standings and results in this cup are lost. Career stats are kept.", 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	var hb := UI.hbox([], 10)
	var no := GButton.make("KEEP PLAYING", "secondary", 22)
	no.custom_minimum_size = Vector2(210, UI.TOUCH)
	no.pressed.connect(func(): layer.queue_free())
	var yes := GButton.make("ABANDON", "danger", 22)
	yes.custom_minimum_size = Vector2(210, UI.TOUCH)
	yes.pressed.connect(func():
		Game.profile.tournament = {}
		Game.save_profile()
		Game.go("tournament", {}, false))
	hb.add_child(no)
	hb.add_child(yes)
	p.add_child(UI.vbox([q, sub, hb], 14))
	add_child(layer)
