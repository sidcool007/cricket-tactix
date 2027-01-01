extends Control

var sel := 0
var squad_box: VBoxContainer
var title: Label

func setup(a: Dictionary) -> void:
	sel = int(a.get("team", Game.profile.settings.team))
	var f := Frame.build(self, "Teams & Players", true, 5)
	var col := UI.vbox([], 10)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(col)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	var btns: Array = []
	for i in 8:
		var t: Dictionary = Game.world[i]
		var b := GButton.make("", "tab", 18)
		b.custom_minimum_size = Vector2(0, 84)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = i == sel
		var cr := Crest.make(t, 38)
		var h := UI.vbox([cr, UI.label(String(t.abbr), 15, Tok.TEXT, "display", HORIZONTAL_ALIGNMENT_CENTER)], 0)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		cr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in h.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ii: int = i
		b.pressed.connect(func():
			sel = ii
			for k in btns: k[1].selected = k[0] == ii
			_fill())
		grid.add_child(b)
		btns.append([i, b])
	squad_box = UI.vbox([], 4)
	var rs := UI.scroll(squad_box)
	col.add_child(rs)
	_fill()

func _fill() -> void:
	for c in squad_box.get_children():
		c.queue_free()
	var t: Dictionary = Game.world[sel]
	squad_box.add_child(UI.hbox([Crest.make(t, 50), _hdr(t), UI.spacer(),
		UI.vbox([UI.label(str(int(t.tier)), 36, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER), UI.label("TEAM RATING", 12, Tok.TEXT_2, "bold")], -4)], 12))
	if not Game.career_active:          # the editor works on the base teams; career leagues keep their own names
		var edit := GButton.make("EDIT NAMES", "secondary", 20)
		edit.custom_minimum_size = Vector2(0, UI.TOUCH)
		edit.pressed.connect(func(): Game.go("roster", {"team": sel}))
		squad_box.add_child(edit)
	var order: Array = range(t.squad.size())
	order.sort_custom(func(a, b): return Pl.overall(t.squad[a]) > Pl.overall(t.squad[b]))
	for i in order:
		var p: Dictionary = t.squad[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 88)
		var sb := Tok.box(Color(Tok.ELEVATED, 0.95), 8, Tok.DIVIDER, 1, 0, 4)
		for s in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, sb)
		b.add_theme_stylebox_override("hover", Tok.box(Tok.PANEL_HOVER, 8, Tok.GOLD_DARK, 2, 0, 4))
		var rc: Color = {"BAT": Tok.BLUE, "BOWL": Tok.DANGER, "AR": Tok.GREEN_LIGHT, "WK": Tok.WARN}[p.role]
		var nm := UI.label(String(p.name), 21, Tok.TEXT, "bold")
		nm.clip_text = true
		var st := UI.label(Pl.style_text(p).replace("Right-hand bat", "RHB").replace("Left-hand bat", "LHB") + "  ·  %dy" % int(p.get("age", 0)), 20, Tok.TEXT_2, "body")   # full wording lives on the player card
		st.clip_text = true
		var chip := Frame.chip(String(p.role), rc)
		chip.custom_minimum_size = Vector2(58, 0)          # one width for every role so the styles line up
		var av := Avatar.make(p, t, 64.0, "bare")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(52, 0)
		var sub := UI.hbox([nm, chip], 8)
		var h := UI.hbox([av, UI.vbox([sub, st], -2), UI.spacer(), UI.label("%d" % Pl.overall(p), 32, Tok.GOLD, "display")], 12)
		h.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 10
		h.offset_right = -10
		for c in h.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var pp: Dictionary = p
		b.pressed.connect(func(): PlayerCard.open(self, pp, t))
		squad_box.add_child(b)

func _hdr(t: Dictionary) -> Control:
	var n := UI.label(String(t.name).to_upper(), 30, Tok.TEXT, "display")
	n.clip_text = true
	var bio := UI.label(String(t.bio), 15, Tok.TEXT_2, "body")
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size = Vector2(260, 0)
	var v := UI.vbox([n, bio], -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v
