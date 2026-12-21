extends Control

var sel := 0
var squad_box: VBoxContainer
var title: Label

func setup(_a: Dictionary) -> void:
	sel = int(Game.profile.settings.team)
	var f := Frame.build(self, "Teams & Players", true, 5)
	var row := UI.hbox([], 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(row)
	var lv := UI.vbox([], 6)
	var ls := UI.scroll(lv)
	ls.custom_minimum_size = Vector2(300, 0)
	ls.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(ls)
	var btns: Array = []
	for i in 8:
		var t: Dictionary = Game.world[i]
		var b := GButton.make("", "tab", 20)
		b.custom_minimum_size = Vector2(0, 64)
		b.selected = i == sel
		var h := UI.hbox([Crest.make(t, 36), UI.label(String(t.name).to_upper(), 20, Tok.TEXT, "display")], 10)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 10
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for c in h.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var ii: int = i
		b.pressed.connect(func():
			sel = ii
			for k in btns: k[1].selected = k[0] == ii
			_fill())
		lv.add_child(b)
		btns.append([i, b])
	squad_box = UI.vbox([], 4)
	var rs := UI.scroll(squad_box)
	row.add_child(rs)
	_fill()

func _fill() -> void:
	for c in squad_box.get_children():
		c.queue_free()
	var t: Dictionary = Game.world[sel]
	squad_box.add_child(UI.hbox([Crest.make(t, 50), UI.vbox([UI.label(String(t.name).to_upper(), 36, Tok.TEXT, "display"),
		UI.label(String(t.bio), 18, Tok.TEXT_2, "body")], -2), UI.spacer(),
		UI.vbox([UI.label(str(int(t.tier)), 36, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER), UI.label("TEAM RATING", 12, Tok.TEXT_2, "bold")], -4)], 12))
	var order: Array = range(t.squad.size())
	order.sort_custom(func(a, b): return Pl.overall(t.squad[a]) > Pl.overall(t.squad[b]))
	for i in order:
		var p: Dictionary = t.squad[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 52)
		var sb := Tok.box(Color(Tok.ELEVATED, 0.95), 8, Tok.DIVIDER, 1, 0, 4)
		for s in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(s, sb)
		b.add_theme_stylebox_override("hover", Tok.box(Color("2B3D4B"), 8, Tok.GOLD_DARK, 2, 0, 4))
		var rc: Color = {"BAT": Tok.BLUE, "BOWL": Tok.DANGER, "AR": Tok.GREEN_LIGHT, "WK": Tok.WARN}[p.role]
		var h := UI.hbox([Frame.chip(String(p.role), rc), UI.label(String(p.name), 21, Tok.TEXT, "bold"), UI.spacer(),
			UI.label(Pl.style_text(p), 16, Tok.TEXT_2, "body"), UI.label("OVR %d" % Pl.overall(p), 22, Tok.GOLD, "display")], 12)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 10
		h.offset_right = -10
		for c in h.get_children():
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var pp: Dictionary = p
		b.pressed.connect(func(): PlayerCard.open(self, pp, t))
		squad_box.add_child(b)
