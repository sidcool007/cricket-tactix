extends Control
## Playing XI selection: choose 11 of the squad and set the batting order.
## Validation mirrors what the engine can run: 11 players, a wicketkeeper, at least 5 bowlers (4-over cap).

const T = preload("res://ui/theme.gd")

signal confirmed(xi: Array)
signal back

const ROLE_NAME := {"bat": "Batter", "pace": "Pace bowler", "spin": "Spin bowler", "allrounder": "All-rounder", "keeper": "Wicketkeeper"}
const ROLE_COL := {"bat": Color("4aa8ff"), "pace": Color("ff7a59"), "spin": Color("b784f0"), "allrounder": Color("e9b44c"), "keeper": Color("38e0b0")}
const FILTERS := [["all", "All"], ["bat", "Bat"], ["bowl", "Bowl"], ["allrounder", "AR"], ["keeper", "WK"]]

var team: Dictionary
var by_id := {}
var xi: Array = []
var filter := "all"
var _list: VBoxContainer
var _count: Label
var _msg: Label
var _go: Button
var _tabs := {}


func setup(t: Dictionary) -> void:
	team = t
	xi = t.xi.duplicate()
	for p in t.players:
		by_id[p.id] = p


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = T.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 24)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var back_b := Button.new()
	back_b.text = "‹ Back"
	back_b.custom_minimum_size = Vector2(120, 60)
	T.style_button(back_b, T.PANEL_HI)
	back_b.pressed.connect(func() -> void: back.emit())
	head.add_child(back_b)
	var tt := VBoxContainer.new()
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tt)
	tt.add_child(T.label("Playing XI — %s" % team.name, 28, T.TEXT, true))
	_count = T.label("", 18, T.GOLD)
	tt.add_child(_count)
	var reset := Button.new()
	reset.text = "Reset"
	reset.custom_minimum_size = Vector2(110, 60)
	T.style_button(reset, T.PANEL_HI)
	reset.pressed.connect(func() -> void: xi = team.xi.duplicate(); _render())
	head.add_child(reset)
	_go = Button.new()
	_go.text = "CONFIRM XI"
	_go.custom_minimum_size = Vector2(230, 60)
	_go.add_theme_font_size_override("font_size", 22)
	T.style_button(_go, Color("1f8f6b"))
	_go.pressed.connect(func() -> void: confirmed.emit(xi.duplicate()))
	head.add_child(_go)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for f in FILTERS:
		var b := Button.new()
		b.text = f[1]
		b.custom_minimum_size = Vector2(90, 48)
		b.pressed.connect(func() -> void: filter = f[0]; _render())
		tabs.add_child(b)
		_tabs[f[0]] = b
	_msg = T.label("", 16, T.WARN)
	tabs.add_child(_msg)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	_render()


func problems() -> Array:
	var out: Array = []
	if xi.size() != 11:
		out.append("Pick exactly 11 players (%d selected)." % xi.size())
	var keepers := 0
	var bowlers := 0
	for id in xi:
		var p: Dictionary = by_id[id]
		if p.keeper:
			keepers += 1
		if p.bowling.style != "none":
			bowlers += 1
	if keepers == 0:
		out.append("Include a wicketkeeper.")
	if bowlers < 5:
		out.append("Need at least 5 bowlers (4-over limit); you have %d." % bowlers)
	return out


func _bowl_text(p: Dictionary) -> String:
	var b: Dictionary = p.bowling
	if b.style == "none":
		return "Does not bowl"
	return "%s%s" % [("Pace" if b.style == "pace" else "Spin"), (" · " + str(b.get("subtype", ""))) if str(b.get("subtype", "")) != "" else ""]


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	for k in _tabs:
		T.style_button(_tabs[k], T.ACCENT.darkened(0.3) if k == filter else T.PANEL, T.TEXT, 12)
		_tabs[k].custom_minimum_size.y = 48
	var pr := problems()
	_count.text = "%d/11 selected" % xi.size()
	_msg.text = ("   " + pr[0]) if pr.size() > 0 else "   XI is valid"
	_msg.add_theme_color_override("font_color", T.WARN if pr.size() > 0 else T.ACCENT)
	_go.disabled = pr.size() > 0
	var rows: Array = []
	for id in xi:
		rows.append(id)
	for p in team.players:
		if not xi.has(p.id):
			rows.append(p.id)
	for id in rows:
		var p: Dictionary = by_id[id]
		if not _match(p):
			continue
		_list.add_child(_row(p, xi.find(id)))


func _match(p: Dictionary) -> bool:
	match filter:
		"bat": return p.role == "bat" or p.role == "keeper"
		"bowl": return p.bowling.style != "none"
		"allrounder": return p.role == "allrounder"
		"keeper": return p.keeper
	return true


func _row(p: Dictionary, pos: int) -> Control:
	var inn := pos >= 0
	var pc := T.panel(8, T.PANEL_HI if inn else T.PANEL, 14)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)
	var no := T.label(str(pos + 1) if inn else "–", 22, T.GOLD if inn else T.MUTED, true)
	no.custom_minimum_size.x = 36
	no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(no)
	var nm := VBoxContainer.new()
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	nm.add_child(T.label(p.name + ("  (WK)" if p.keeper else ""), 20, T.TEXT, true))
	nm.add_child(T.label("%s · %s" % [ROLE_NAME.get(p.role, p.role), _bowl_text(p)], 14, T.MUTED))
	var bat_r := int((p.batting.technique + p.batting.timing + p.batting.power) / 3.0)
	var bowl_r := int((p.bowling.get("main", 0) + p.bowling.get("accuracy", 0) + p.bowling.get("control", 0)) / 3.0) if p.bowling.style != "none" else 0
	h.add_child(_stat("BAT", bat_r))
	h.add_child(_stat("BOWL", bowl_r))
	h.add_child(T.chip(ROLE_NAME.get(p.role, p.role), ROLE_COL.get(p.role, T.MUTED), 13))
	if inn:
		for d in [[-1, "▲"], [1, "▼"]]:
			var b := Button.new()
			b.text = d[1]
			b.custom_minimum_size = Vector2(64, 56)
			T.style_button(b, T.PANEL, T.TEXT, 12)
			b.disabled = pos + d[0] < 0 or pos + d[0] >= xi.size()
			b.pressed.connect(_move.bind(pos, d[0]))
			h.add_child(b)
	var t := Button.new()
	t.text = "Remove" if inn else "Add"
	t.custom_minimum_size = Vector2(110, 56)
	T.style_button(t, T.DANGER.darkened(0.4) if inn else Color("1f8f6b"), T.TEXT, 12)
	t.disabled = (not inn) and xi.size() >= 11
	t.pressed.connect(_toggle.bind(p.id))
	h.add_child(t)
	return pc


func _stat(lbl: String, v: int) -> Control:
	var b := VBoxContainer.new()
	b.custom_minimum_size.x = 64
	var n := T.label(str(v) if v > 0 else "–", 20, T.TEXT, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(n)
	var l := T.label(lbl, 11, T.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(l)
	return b


func _move(pos: int, d: int) -> void:
	var id = xi[pos]
	xi.remove_at(pos)
	xi.insert(pos + d, id)
	_render()


func _toggle(id: String) -> void:
	if xi.has(id):
		xi.erase(id)
	elif xi.size() < 11:
		xi.append(id)
	_render()
