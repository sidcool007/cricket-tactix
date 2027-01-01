extends Control
## Match setup: format + difficulty, teams + venue, then squad selection. Tournament matches only show the squad step.

const MINUTES := {"T20": 28, "T10": 14, "T5": 7, "H100": 24, "ODI": 75, "TEST": 180}      # at 1x with ordinary thinking time (docs/FORMATS.md); SIM and 3x shorten them

var mode := "quick"
var step := 0
var overs := 20
var fmt := "T20"
var diff := 1
var mine := 0
var opp := 1
var venue_i := -1
var chosen: Array = []
var keeper_sq := -1
var cap_pos := 0
var body_root: Control
var content: VBoxContainer
var title_lbl: Label
var step_btns: Array = []
var next_btn: GButton
var back_btn: GButton
var msg: Label
var squad_tab := 0
var assist := false          # the assistant coach plays the ball-by-ball decisions inside the captain's plan

func setup(a: Dictionary) -> void:
	mode = String(a.get("mode", "quick"))
	step = int(a.get("step", 0))
	squad_tab = int(a.get("tab", 0))
	var st: Dictionary = Game.profile.settings
	overs = int(st.overs)
	fmt = String(st.get("format", Rules.format_of(Rules.for_overs(overs))))
	if not Rules.FORMATS.has(fmt):
		fmt = "T20"
	diff = int(st.diff)
	mine = int(st.team)
	opp = int(st.get("opp", (mine + 1) % 8))
	venue_i = int(st.get("venue", -1))
	assist = bool(st.get("assist", Game.career_active and String(Game.career.get("kind", "")) == "captain"))      # a captain's career starts with the coach on
	if opp == mine:
		opp = (mine + 1) % 8
	if mode == "tournament":
		var t: Dictionary = Game.profile.tournament
		mine = t.user
		diff = t.diff
		var f := Tournament.user_fixture(t)
		opp = f[1] if f[0] == t.user else f[0]
		fmt = String(t.get("format", Rules.format_of(Rules.for_overs(int(t.get("overs", 20))))))
		overs = int(t.get("overs", 20))
		step = 2
	var f2 := Frame.build(self, "Tactix Cup · Playing XI" if mode == "tournament" else "New Match", true, 4)
	body_root = f2.body
	content = f2.body
	title_lbl = f2.title
	if mode != "tournament":
		var steps := UI.hbox([], 8)
		for i in 3:
			var b := GButton.make("%d  %s" % [i + 1, ["MATCH", "TEAMS", "SQUAD"][i]], "tab", 21)
			b.custom_minimum_size = Vector2(0, 50)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ii: int = i
			b.pressed.connect(func(): _go_step(ii))
			steps.add_child(b)
			step_btns.append(b)
		f2.root.add_child(steps)
		f2.root.move_child(steps, 1)
	var foot := UI.vbox([], 6)
	msg = UI.label("", 19, Tok.WARN, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(300, 0)
	foot.add_child(msg)
	var fb := UI.hbox([], 10)
	foot.add_child(fb)
	back_btn = GButton.make("PREVIOUS", "secondary", 24)
	back_btn.custom_minimum_size = Vector2(200, 66)
	back_btn.pressed.connect(func(): _go_step(step - 1))
	fb.add_child(back_btn)
	next_btn = GButton.make("NEXT", "primary", 28)
	next_btn.custom_minimum_size = Vector2(0, 66)
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.pressed.connect(_next)
	fb.add_child(next_btn)
	f2.root.add_child(foot)
	_reset_xi()
	_render()

func _save_prefs() -> void:
	if mode == "tournament":
		return
	var st: Dictionary = Game.profile.settings
	st.overs = overs
	st.format = fmt
	st.diff = diff
	st.team = mine
	st.opp = opp
	st.venue = venue_i
	Game.save_profile()

func _go_step(i: int) -> void:
	if mode == "tournament":
		return
	if i == 2 and step < 2 and xi_for != mine:
		_reset_xi()               # only when the team changed: never throw away the player's own picks
	step = clampi(i, 0, 2)
	_render()

func _next() -> void:
	if step < 2:
		_go_step(step + 1)
		return
	_start()

func _reset_xi() -> void:
	xi_for = mine
	var team: Dictionary = Game.world[mine]
	chosen = Content.default_xi(team)
	keeper_sq = -1
	for i in chosen:
		if team.squad[i].role == "WK":
			keeper_sq = i
	if keeper_sq < 0:
		keeper_sq = chosen[0]
	cap_pos = 0
	var best := -1
	for k in chosen.size():
		var t: int = team.squad[chosen[k]].a.temperament
		if t > best:
			best = t
			cap_pos = k

var xi_for := -1

func _render() -> void:
	for c in body_root.get_children():
		body_root.remove_child(c)       # leave the layout immediately; queue_free alone keeps the old step visible for a frame
		c.queue_free()
	if step == 2:
		content = body_root                 # the squad step manages its own scrolling lists
	else:
		# MATCH and TEAMS can be taller than a phone: scroll them, and keep PREVIOUS/NEXT pinned below
		var inner := UI.vbox([], 8)
		body_root.add_child(UI.scroll(inner))
		content = inner
	for i in step_btns.size():
		step_btns[i].selected = i == step
	msg.text = ""
	back_btn.visible = step > 0 and mode != "tournament"
	next_btn.text = "NEXT" if step < 2 else ("PLAY MATCH" if mode == "tournament" else "START MATCH")
	match step:
		0: _step_match()
		1: _step_teams()
		2: _step_squad()
	if step == 2:
		var err := Content.validate_xi(Game.world[mine], chosen, keeper_sq)
		next_btn.disabled = err != ""
		msg.text = err
	else:
		next_btn.disabled = false
	UI.appear(content, Vector2.ZERO, 0.15)

# ------------------------------------------------------------------------------ step 1
func _step_match() -> void:
	content.add_child(UI.label("FORMAT", 16, Tok.GOLD, "bold"))
	var rows := UI.vbox([], 8)
	content.add_child(rows)
	var fr: HBoxContainer = null
	for i in Rules.FORMATS.size():
		if i % 3 == 0:
			fr = UI.hbox([], 8)
			rows.add_child(fr)
		var fid: String = Rules.FORMATS[i]
		var t := Tile.make(String(Rules.LABELS[fid]).to_upper() if fid != "H100" else "100", ("%s OVERS" % String(Rules.SUBS[fid]).split(" ")[0]) if fid in ["T5", "T10", "T20", "ODI"] else ("BALLS" if fid == "H100" else "5 DAYS"), Tok.GOLD)
		t.title_size = 36
		t.custom_minimum_size = Vector2(0, 96)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.selected = fid == fmt
		if t.selected:
			t.tag = "SELECTED"
		t.pressed.connect(func():
			fmt = fid
			overs = int(Rules.make(fid).overs)
			_save_prefs()
			_render())
		fr.add_child(t)
	var later := UI.label("%s: %s. Takes about %s at normal speed. SIM and 3x make it shorter." % [Rules.LABELS[fmt], String(Rules.SUBS[fmt]).to_lower(), _dur_text(int(MINUTES[fmt]))], 18, Tok.TEXT_2, "body")
	later.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	later.custom_minimum_size = Vector2(300, 0)
	content.add_child(later)
	content.add_child(UI.spacer(false, 4))
	content.add_child(UI.label("DIFFICULTY", 16, Tok.GOLD, "bold"))
	for lv in Difficulty.LEVELS:
		var t2 := Tile.make(String(lv.name).to_upper(), lv.desc, [Tok.SUCCESS, Tok.BLUE, Tok.WARN, Tok.DANGER][lv.id])
		t2.title_size = 32
		t2.custom_minimum_size = Vector2(0, 104)
		t2.risk = [1, 2, 4, 5][int(lv.id)]        # a threat meter: how sharp the opposition is (pips turn red as they rise)
		t2.selected = lv.id == diff
		if t2.selected:
			t2.tag = "SELECTED"
		var di: int = lv.id
		t2.pressed.connect(func():
			diff = di
			_save_prefs()
			_render())
		content.add_child(t2)
	var note := UI.label("Difficulty changes how well the AI captains and executes. It never rigs a ball.", 16, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	content.add_child(note)

func _dur_text(mins: int) -> String:
	return "%d minutes" % mins if mins < 90 else "%d hours" % int(round(mins / 60.0))

# ------------------------------------------------------------------------------ step 2
func _team_btn(i: int, selected: bool, cb: Callable, disabled: bool = false) -> Button:
	var t: Dictionary = Game.world[i]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, UI.TOUCH)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = disabled
	var n := Tok.box(Tok.ELEVATED, 10, Tok.DIVIDER, 1, 3, 6)
	var s := Tok.box(Tok.PANEL_SELECTED, 10, Tok.GOLD, 3, 6, 6)
	b.add_theme_stylebox_override("normal", s if selected else n)
	b.add_theme_stylebox_override("hover", s if selected else Tok.box(Tok.PANEL_HOVER, 10, Tok.GOLD_DARK, 2, 3, 6))
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("disabled", Tok.box(Tok.PANEL_DEEP, 10, Tok.PANEL_DEEP_EDGE, 1, 0, 6))
	var tv := UI.vbox([_clip(UI.label(String(t.name).to_upper(), 20, Tok.TEXT if not disabled else Tok.TEXT_2, "display")),
		_clip(UI.label("Rating %d" % int(t.tier), 20, Tok.GOLD_LIGHT if not disabled else Tok.TEXT_2, "bold"))], -3)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.hbox([Crest.make(t, 40), tv], 8)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_top = 4
	h.offset_right = -6
	_ignore(h)
	b.add_child(h)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b

func _clip(l: Label) -> Label:
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _ignore(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore(c)

func _step_teams() -> void:
	var cols := UI.vbox([], 8)
	content.add_child(cols)
	for side in 2:
		var v := UI.vbox([UI.label("YOUR TEAM" if side == 0 else "OPPONENT", 17, Tok.GOLD, "bold")], 6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for i in 8:
			var sel: bool = (i == mine) if side == 0 else (i == opp)
			var dis: bool = (i == opp) if side == 0 else (i == mine)
			var ii: int = i
			var sd: int = side
			grid.add_child(_team_btn(i, sel, func():
				if sd == 0:
					mine = ii
				else:
					opp = ii
				_save_prefs()
				_render(), dis))
		v.add_child(grid)
		# the concise profile of the selected team, in full (it used to be cut off inside each button)
		var picked: Dictionary = Game.world[mine if side == 0 else opp]
		var prof := UI.label("%s: %s" % [String(picked.name), String(picked.bio).split(".")[0]], 20, Tok.TEXT_2, "body")
		prof.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(prof)
		cols.add_child(v)
	# venue
	content.add_child(UI.label("VENUE & CONDITIONS", 16, Tok.GOLD, "bold"))
	var vr := GridContainer.new()
	vr.columns = 3
	vr.add_theme_constant_override("h_separation", 6)
	vr.add_theme_constant_override("v_separation", 6)
	var names: Array = ["RANDOM"]
	for v2 in Content.VENUES:
		names.append(String(v2.name).to_upper())
	for k in names.size():
		var b := GButton.make(names[k], "tab", 15)
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = (k - 1) == venue_i
		var kk: int = k - 1
		b.pressed.connect(func():
			venue_i = kk
			_save_prefs()
			_render())
		vr.add_child(b)
	content.add_child(vr)
	var txt := "A random ground and weather are chosen at the toss. Expect anything from a flat road to a green seamer."
	if venue_i >= 0:
		var vd: Dictionary = Content.VENUES[venue_i]
		var pit: Dictionary = Content.PITCHES[vd.pitch]
		txt = "%s, %s  ·  %s: %s  ·  Par score about %d  ·  %s" % [vd.name, vd.city, pit.name, pit.desc, int(pit.par), "Night match under lights, dew likely" if vd.night else "Day match"]
	var l := UI.label(txt, 17, Tok.TEXT, "body")
	l.custom_minimum_size = Vector2(300, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(UI.panel(l, Color(Tok.SURFACE, 0.94), 12))

# ------------------------------------------------------------------------------ step 3
func _step_squad() -> void:
	var team: Dictionary = Game.world[mine]
	var oppt: Dictionary = Game.world[opp]
	var tn := UI.label(String(team.name).to_upper(), 22, Tok.TEXT, "display")
	tn.clip_text = true
	tn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on_ := UI.label(String(oppt.name).to_upper(), 22, Tok.TEXT_2, "display")
	on_.clip_text = true
	on_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sub := UI.hbox([Crest.make(team, 32), tn, UI.label("v", 20, Tok.TEXT_2, "bold"), Crest.make(oppt, 32), on_], 8)
	content.add_child(sub)
	var ar := UI.hbox([UI.label("ASSISTANT COACH", 16, Tok.GOLD, "bold"), UI.spacer()], 6)
	for ov in [["ON", true], ["OFF", false]]:
		var ab := GButton.make(String(ov[0]), "tab", 18)
		ab.custom_minimum_size = Vector2(96, 46)
		ab.selected = bool(ov[1]) == assist
		var av: bool = ov[1]
		ab.pressed.connect(func():
			assist = av
			Game.profile.settings["assist"] = av
			Game.save_profile()
			_render())
		ar.add_child(ab)
	content.add_child(ar)
	var ahint := UI.label("You pick the bowler, plan and field. The coach plays each ball inside your plan and only advises. You can take over any ball." if assist else "You make every decision yourself, ball by ball.", 16, Tok.TEXT_2, "body")
	ahint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ahint.custom_minimum_size = Vector2(300, 0)
	content.add_child(ahint)
	var tabs := UI.hbox([], 8)
	content.add_child(tabs)
	var tb := [["PICK SQUAD  %d / 11" % chosen.size(), 0], ["ORDER & ROLES", 1]]
	for tt in tb:
		var tbtn := GButton.make(tt[0], "tab", 20)
		tbtn.custom_minimum_size = Vector2(0, 52)
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.selected = tt[1] == squad_tab
		var tv: int = tt[1]
		tbtn.pressed.connect(func():
			squad_tab = tv
			_render())
		tabs.add_child(tbtn)
	var row := UI.vbox([], 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	# left: squad
	var sq := UI.vbox([], 4)
	var sc := UI.scroll(sq)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sqw := UI.vbox([UI.label("SQUAD  (tap to pick or drop)  ·  B = batting, W = bowling rating", 15, Tok.GOLD, "bold"), sc], 4)
	sqw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sqw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if squad_tab == 0:
		row.add_child(sqw)
	for i in team.squad.size():
		var p: Dictionary = team.squad[i]
		var on: bool = chosen.has(i)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		var sbn := Tok.box(Tok.PANEL_SELECTED if on else Tok.ELEVATED, 8, Tok.GOLD if on else Tok.DIVIDER, 2 if on else 1, 0, 4)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sbn)
		var rc: Color = {"BAT": Tok.BLUE, "BOWL": Tok.DANGER, "AR": Tok.GREEN_LIGHT, "WK": Tok.WARN}[p.role]
		var hurt: bool = Content.is_out(p)
		var tail: Control = UI.label("OUT %d" % int(p.inj.m), 18, Tok.DANGER, "bold") if hurt else UI.label("B%d" % Pl.bat_ovr(p), 18, Tok.TEXT, "bold")
		var h := UI.hbox([Frame.chip(String(p.role), rc), UI.label(Pl.short_name(p), 21, Tok.TEXT_2 if hurt else Tok.TEXT, "bold"),
			UI.spacer(), tail, UI.label("W%d" % Pl.bowl_ovr(p) if Pl.can_bowl(p) else "W-", 18, Tok.TEXT_2, "bold")], 10)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 8
		h.offset_right = -8
		_ignore(h)
		b.add_child(h)
		var ii: int = i
		b.pressed.connect(func(): _toggle(ii))
		var info := GButton.make("INFO", "secondary", 16)
		info.custom_minimum_size = Vector2(96, UI.TOUCH)
		info.tooltip_text = "Player details"
		info.pressed.connect(func(): PlayerCard.open(self, team.squad[ii], team))
		var rowh := UI.hbox([b, info], 4)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sq.add_child(rowh)
	# right: XI
	var xv := UI.vbox([], 4)
	var xs := UI.scroll(xv)
	var xw := UI.vbox([UI.hbox([UI.label("YOUR XI · BATTING ORDER  ·  C = captain, WK = keeper", 15, Tok.GOLD, "bold"), UI.spacer()], 4), xs], 4)
	xw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if squad_tab == 1:
		row.add_child(xw)
		sqw.queue_free()      # built above but not shown on this tab: free it or it leaks as an orphan on every render
	for k in chosen.size():
		var i: int = chosen[k]
		var p: Dictionary = team.squad[i]
		var line := UI.hbox([], 4)
		var nm := UI.label("%d  %s" % [k + 1, Pl.short_name(p)], 21, Tok.TEXT, "bold")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(nm)
		var cb := GButton.make("C", "tab", 17)
		cb.custom_minimum_size = Vector2(UI.TOUCH, UI.TOUCH)
		cb.selected = k == cap_pos
		var kk: int = k
		cb.pressed.connect(func():
			cap_pos = kk
			_render())
		line.add_child(cb)
		var kb := GButton.make("WK", "tab", 17)
		kb.custom_minimum_size = Vector2(UI.TOUCH, UI.TOUCH)
		kb.selected = i == keeper_sq
		var sqi: int = i
		kb.pressed.connect(func():
			keeper_sq = sqi
			_render())
		line.add_child(kb)
		var up := GButton.make("UP", "ghost", 15)
		up.custom_minimum_size = Vector2(UI.TOUCH, UI.TOUCH)
		up.disabled = k == 0
		up.pressed.connect(func(): _move(kk, -1))
		line.add_child(up)
		var dn := GButton.make("DN", "ghost", 15)
		dn.custom_minimum_size = Vector2(UI.TOUCH, UI.TOUCH)
		dn.disabled = k == chosen.size() - 1
		dn.pressed.connect(func(): _move(kk, 1))
		line.add_child(dn)
		xv.add_child(line)
	var tools := UI.hbox([], 8)
	var auto := GButton.make("AUTO PICK BEST XI", "secondary", 18)
	auto.custom_minimum_size = Vector2(0, 46)
	auto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto.pressed.connect(func():
		_reset_xi()
		_render())
	tools.add_child(auto)
	var ord := GButton.make("AUTO ORDER", "secondary", 18)
	ord.custom_minimum_size = Vector2(0, 46)
	ord.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ord.pressed.connect(func():
		var cap_sq: int = chosen[cap_pos] if cap_pos < chosen.size() else -1
		chosen = Content.auto_order(team, chosen)
		cap_pos = maxi(chosen.find(cap_sq), 0)
		_render())
	tools.add_child(ord)
	xw.add_child(tools)
	if squad_tab == 0:
		xw.queue_free()

func _toggle(i: int) -> void:
	var team: Dictionary = Game.world[mine]
	if Content.is_out(team.squad[i]) and not chosen.has(i):
		msg.text = "%s is injured (out %d more matches). The assistant coach manages injuries and replacements." % [String(team.squad[i].name), int(team.squad[i].inj.m)]
		Sfx.play("tick")
		return
	var cap_sq: int = chosen[cap_pos] if cap_pos < chosen.size() else -1
	if chosen.has(i):
		chosen.erase(i)
		if keeper_sq == i:
			keeper_sq = -1
	elif chosen.size() < 11:
		chosen.append(i)
		if keeper_sq < 0 and team.squad[i].role == "WK":
			keeper_sq = i
	else:
		msg.text = "Your XI is full. Drop a player first."
		Sfx.play("tick")
		return
	cap_pos = maxi(chosen.find(cap_sq), 0)
	_render()

func _move(k: int, d: int) -> void:
	var j := k + d
	if j < 0 or j >= chosen.size():
		return
	var cap_sq: int = chosen[cap_pos] if cap_pos < chosen.size() else -1
	var t: int = chosen[k]
	chosen[k] = chosen[j]
	chosen[j] = t
	cap_pos = maxi(chosen.find(cap_sq), 0)
	_render()

func _start() -> void:
	var team: Dictionary = Game.world[mine]
	var err := Content.validate_xi(team, chosen, keeper_sq)
	if err != "":
		msg.text = err
		Sfx.play("groan", 0.6)
		return
	var o := {"overs": overs, "format": fmt, "diff": diff, "xi_user": chosen.duplicate(), "keeper_user": chosen.find(keeper_sq), "captain_user": cap_pos, "meta": {"coach": true, "assist": assist}}
	if mode == "tournament":
		Game.start_tournament_match(o)
		return
	if venue_i >= 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		o["venue"] = Content.make_venue(Content.VENUES[venue_i].duplicate(true), rng)
	_save_prefs()
	var m := Game.new_match_for(mine, opp, o)
	Game.start_match(m, {"mode": "quick"})
