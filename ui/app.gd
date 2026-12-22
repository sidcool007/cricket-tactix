extends Control
## App shell: menu -> toss -> match -> result. Screens are rebuilt from code on demand.

const T = preload("res://ui/theme.gd")
const Data = preload("res://engine/core/data.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")
const MatchUI = preload("res://ui/match_ui.gd")
const XIScreen = preload("res://ui/xi_screen.gd")
const S = preload("res://ui/settings.gd")
const Sfx = preload("res://ui/sfx.gd")
const FieldView = preload("res://ui/field_view.gd")
const Checkpoint = preload("res://engine/persistence/checkpoint.gd")

const DIFFS := [["easy", "Rookie"], ["normal", "Pro"], ["hard", "Legend"]]
const PITCHES := [["balanced", "Balanced"], ["flat_belter", "Flat track"], ["green_seamer", "Green top"], ["dry_turner", "Dry turner"], ["dewy_night", "Dew night"]]

var nations: Dictionary = Data.nations()
var sel_team := "ind"
var sel_opp := "aus"
var sel_diff := "normal"
var sel_pitch := "balanced"
var user_xi: Array = []     # chosen batting order for the player's team; empty = default XI
var _seed := 0
var _screen: Control
var _match_ui


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	S.load_all()
	var sfx := Sfx.new()
	add_child(sfx)
	get_tree().node_added.connect(_wire_click)
	_seed = int(Time.get_unix_time_from_system()) % 1000000
	_menu()


func _swap(c: Control) -> void:
	if _screen:
		_screen.queue_free()
	_screen = c
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func team_color(id: String) -> Color:
	var h := absi(id.hash())
	return Color.from_hsv(float(h % 360) / 360.0, 0.55, 0.85)


func _wire_click(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_click):
		n.pressed.connect(_click)


func _click() -> void:
	Sfx.play("click")


# ------------------------------------------------------------------ home

func _menu() -> void:
	var root := Control.new()
	var fv := Control.new()
	fv.set_script(FieldView)
	fv.set_anchors_preset(Control.PRESET_FULL_RECT)
	fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fv)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.09, 0.12, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 40)
	root.add_child(m)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 420
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(T.label("CRICKET", 64, T.TEXT, true))
	var t2 := T.label("TACTIX", 64, T.GOLD, true)
	t2.add_theme_constant_override("line_spacing", -16)
	v.add_child(t2)
	v.add_child(T.label("Every ball is a decision.", 22, T.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	v.add_child(gap)
	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(420, 88)
	T.style_button(play, T.GOLD, Color("1a1405"), 18)
	play.add_theme_font_size_override("font_size", 34)
	play.pressed.connect(_setup)
	v.add_child(play)
	if FileAccess.file_exists("user://match_autosave.ctx"):
		var cont := Button.new()
		cont.text = "CONTINUE MATCH"
		cont.custom_minimum_size = Vector2(420, 72)
		T.style_button(cont, T.PANEL_HI, T.TEXT, 18)
		cont.add_theme_font_size_override("font_size", 24)
		cont.pressed.connect(_continue)
		v.add_child(cont)
	var st := Button.new()
	st.text = "Settings"
	st.custom_minimum_size = Vector2(420, 64)
	T.style_button(st, T.PANEL, T.MUTED, 18)
	st.add_theme_font_size_override("font_size", 20)
	st.pressed.connect(_settings)
	v.add_child(st)
	v.add_child(T.label("T20 · single player · works offline", 15, T.MUTED))
	_swap(root)


func _settings() -> void:
	var root := Control.new()
	var bg := ColorRect.new()
	bg.color = T.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 40)
	root.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var bk := Button.new()
	bk.text = "‹ Back"
	bk.custom_minimum_size = Vector2(120, 64)
	T.style_button(bk, T.PANEL_HI, T.TEXT, 18)
	bk.add_theme_font_size_override("font_size", 20)
	bk.pressed.connect(func() -> void: S.save_all(); _menu())
	head.add_child(bk)
	head.add_child(T.label("  SETTINGS", 40, T.TEXT, true))
	var p := T.panel(20)
	p.custom_minimum_size.x = 640
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	p.add_child(col)
	col.add_child(T.label("Master volume", 18, T.MUTED))
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = S.volume
	sl.custom_minimum_size = Vector2(560, 40)
	sl.value_changed.connect(func(x: float) -> void: S.volume = x)
	sl.drag_ended.connect(func(_c: bool) -> void: Sfx.play("four"))
	col.add_child(sl)
	for spec in [["Sound effects", "sfx_on"], ["Vibration on boundaries and wickets", "haptics"], ["Coach hint on by default", "coach_default"]]:
		var cb := CheckButton.new()
		cb.text = spec[0]
		cb.button_pressed = S.get_flag(spec[1])
		cb.custom_minimum_size.y = 56
		cb.add_theme_font_size_override("font_size", 20)
		cb.toggled.connect(func(on: bool) -> void: S.set_flag(spec[1], on))
		col.add_child(cb)
	_swap(root)


# ------------------------------------------------------------------ setup

func _setup() -> void:
	var root := Control.new()
	var bg := ColorRect.new()
	bg.color = T.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 28)
	root.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var bk := Button.new()
	bk.text = "‹ Back"
	bk.custom_minimum_size = Vector2(120, 64)
	T.style_button(bk, T.PANEL_HI, T.TEXT, 18)
	bk.add_theme_font_size_override("font_size", 20)
	bk.pressed.connect(_menu)
	head.add_child(bk)
	var tt := VBoxContainer.new()
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tt)
	tt.add_child(T.label("  MATCH SETUP", 40, T.TEXT, true))
	tt.add_child(T.label("  Pick your side, the opposition, difficulty and pitch.", 18, T.MUTED))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	head.add_child(hb)
	var play := Button.new()
	play.text = "NEXT: SQUAD ›"
	play.custom_minimum_size = Vector2(300, 76)
	play.add_theme_font_size_override("font_size", 32)
	T.style_button(play, Color("1f8f6b"), T.TEXT, 22)
	play.pressed.connect(_xi)
	hb.add_child(play)
	v.add_child(_format_row())
	v.add_child(_pick_row("YOUR TEAM", sel_team, func(id: String) -> void: sel_team = id; user_xi = []; if sel_opp == id: sel_opp = _other(id); _setup()))
	v.add_child(_pick_row("OPPONENT", sel_opp, func(id: String) -> void: sel_opp = id; if sel_team == id: sel_team = _other(id); user_xi = []; _setup()))
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 40)
	v.add_child(opts)
	opts.add_child(_seg("DIFFICULTY", DIFFS, sel_diff, func(k: String) -> void: sel_diff = k; _setup()))
	opts.add_child(_seg("PITCH", PITCHES, sel_pitch, func(k: String) -> void: sel_pitch = k; _setup()))
	_swap(root)


func _format_row() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(T.label("FORMAT", 13, T.MUTED))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for f in [["T20", "20 overs a side", true], ["ODI", "Coming later", false], ["Test", "Coming later", false]]:
		var b := Button.new()
		b.text = "%s\n%s" % [f[0], f[1]]
		b.custom_minimum_size = Vector2(190, 64)
		b.disabled = not f[2]
		T.style_button(b, T.GOLD.darkened(0.45) if f[2] else T.PANEL, T.TEXT, 14)
		h.add_child(b)
	return v


func _xi() -> void:
	var scr := Control.new()
	scr.set_script(XIScreen)
	var t: Dictionary = nations[sel_team].duplicate(true)
	if not user_xi.is_empty():
		t.xi = user_xi.duplicate()
	scr.setup(t)
	scr.back.connect(_setup)
	scr.confirmed.connect(func(x: Array) -> void: user_xi = x; _toss())
	_swap(scr)


func _other(id: String) -> String:
	for k in nations:
		if k != id:
			return k
	return id


func _pick_row(title: String, current: String, cb: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(T.label(title, 13, T.MUTED))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for id in nations:
		var b := Button.new()
		b.text = nations[id].name
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c: Color = team_color(id)
		T.style_button(b, c.darkened(0.35) if id == current else T.PANEL, T.TEXT, 14)
		b.pressed.connect(cb.bind(id))
		g.add_child(b)
	return v


func _seg(title: String, items: Array, current: String, cb: Callable) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(T.label(title, 13, T.MUTED))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	for it in items:
		var b := Button.new()
		b.text = it[1]
		b.custom_minimum_size = Vector2(120, 52)
		T.style_button(b, T.ACCENT.darkened(0.3) if it[0] == current else T.PANEL, T.TEXT, 14)
		b.pressed.connect(cb.bind(it[0]))
		h.add_child(b)
	return v


# ------------------------------------------------------------------ toss

func _new_engine():
	_seed += 1
	var mine: Dictionary = nations[sel_team].duplicate(true)
	if not user_xi.is_empty():
		mine.xi = user_xi.duplicate()
	return Engine_.new(Data.rules(), Data.model(), mine, nations[sel_opp], _seed, Data.conditions(sel_pitch))


func _toss() -> void:
	var eng = _new_engine()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7919
	var user_wins := rng.randi() % 2 == 0
	var root := Control.new()
	var bg := ColorRect.new()
	bg.color = T.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var vs := T.label("%s  vs  %s" % [nations[sel_team].name, nations[sel_opp].name], 28, T.MUTED)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(vs)
	var coin := T.label("◎", 120, T.GOLD)
	coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin.pivot_offset = Vector2(60, 70)
	v.add_child(coin)
	var res := T.label("Tossing…", 34, T.TEXT, true)
	res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(res)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	_swap(root)
	var tw := create_tween()
	tw.tween_property(coin, "scale:x", -1.0, 0.25)
	tw.tween_property(coin, "scale:x", 1.0, 0.25)
	tw.set_loops(3)
	await get_tree().create_timer(1.6).timeout
	if not is_instance_valid(res):
		return
	var uname: String = nations[sel_team].name
	var oname: String = nations[sel_opp].name
	if user_wins:
		res.text = "%s won the toss. Bat or bowl?" % uname
		for ch in [["bat", "BAT FIRST"], ["field", "BOWL FIRST"]]:
			var b := Button.new()
			b.text = ch[1]
			b.custom_minimum_size = Vector2(260, 76)
			b.add_theme_font_size_override("font_size", 26)
			T.style_button(b, Color("1f8f6b") if ch[0] == "bat" else T.PANEL_HI)
			b.pressed.connect(_start.bind(eng, 0, ch[0]))
			row.add_child(b)
	else:
		var choice := "bat" if rng.randi() % 2 == 0 else "field"
		res.text = "%s won the toss and chose to %s." % [oname, "bat" if choice == "bat" else "bowl"]
		await get_tree().create_timer(1.4).timeout
		_start(eng, 1, choice)


func _start(eng, winner: int, choice: String) -> void:
	eng.do_toss(winner, choice)
	eng.start_innings()
	_play(eng, 0, "full")


func _play(eng, user: int, mode: String) -> void:
	_match_ui = Control.new()
	_match_ui.set_script(MatchUI)
	_match_ui.setup(eng, user, sel_diff, mode)
	_match_ui.exit_requested.connect(_menu)
	_match_ui.rematch_requested.connect(_toss)
	_swap(_match_ui)
	if not S.tutorial_seen:
		_tutorial()


func _tutorial() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var p := T.panel(26)
	p.custom_minimum_size = Vector2(760, 0)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	dim.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(T.label("HOW TO PLAY", 34, T.GOLD, true))
	for l in ["Batting: choose 1, 2, 3, 4 or 6. It is your intent, not a promise. Bigger numbers are riskier.",
			"Bowling: pick a delivery, a line and a plan, then Bowl. Only deliveries your bowler can bowl are offered.",
			"Field: presets change where fielders stand and how the match plays out.",
			"Short on time? Use Stance to set attack, balanced or defend and play on, or Sim to let your captain play.",
			"Tap Coach hint any time for a suggestion. It only uses what you can see."]:
		var t := T.label("•  " + l, 20, T.TEXT)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 700
		v.add_child(t)
	var ok := Button.new()
	ok.text = "GOT IT"
	ok.custom_minimum_size = Vector2(260, 72)
	T.style_button(ok, T.GOLD, Color("1a1405"), 18)
	ok.add_theme_font_size_override("font_size", 26)
	ok.pressed.connect(func() -> void:
		S.tutorial_seen = true
		S.save_all()
		dim.queue_free())
	v.add_child(ok)


func _continue() -> void:
	var snap: Dictionary = Checkpoint.load_latest("user://match_autosave.ctx")
	var eng = Engine_.from_dict(snap) if not snap.is_empty() else null
	if eng == null:
		Checkpoint.delete("user://match_autosave.ctx")
		_menu()
		return
	var meta: Dictionary = snap.get("ui_meta", {})
	sel_diff = meta.get("difficulty", "normal")
	_play(eng, int(meta.get("user", 0)), "full")
