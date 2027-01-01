class_name GButton
extends Button
## Reusable button with default / hover / pressed / selected / disabled states and tactile feedback.

var kind := "secondary"
var selected := false : set = set_selected
var glyph := "" : set = set_glyph
var _t := 0.0
var _apply_glyph_margin := false
var lead_margin := 0.0       # room kept at the left for a portrait (see set_portrait)

static func make(txt: String, k: String = "secondary", size: int = 24) -> GButton:
	var b := GButton.new()
	b.text = txt
	b.kind = k
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", maxi(size, UI.MIN_FONT))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.restyle()
	return b

func _ready() -> void:
	custom_minimum_size.y = maxf(custom_minimum_size.y, UI.TOUCH)
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	pivot_offset = size * 0.5
	resized.connect(func(): pivot_offset = size * 0.5)
	button_down.connect(_down)
	button_up.connect(_up)
	pressed.connect(func(): Sfx.play("click"))
	restyle()

func _down() -> void:
	if disabled: return
	create_tween().tween_property(self, "scale", Vector2(0.96, 0.96), 0.06)

func _up() -> void:
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func set_portrait(av: Control, sz: float) -> void:
	## A player portrait at the left edge of the button, vertically centred; the text starts after it.
	lead_margin = sz + 16.0
	av.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	av.anchor_top = 0.5
	av.anchor_bottom = 0.5
	av.offset_left = 8.0
	av.offset_right = 8.0 + sz
	av.offset_top = -sz * 0.5
	av.offset_bottom = sz * 0.5
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(av)
	restyle()

func set_glyph(g: String) -> void:
	glyph = g
	restyle()
	queue_redraw()

func set_selected(v: bool) -> void:
	selected = v
	restyle()

func restyle() -> void:
	_apply_glyph_margin = glyph != ""
	var n: StyleBoxFlat
	var h: StyleBoxFlat
	var p: StyleBoxFlat
	var d: StyleBoxFlat
	var fc := Tok.TEXT
	match kind:
		"primary":
			n = Tok.box(Tok.GOLD, 10, Tok.GOLD_DARK, 0, 6, 12)
			n.border_width_bottom = 4
			n.border_color = Tok.GOLD_DARK
			h = n.duplicate(); h.bg_color = Tok.GOLD_LIGHT
			p = n.duplicate(); p.bg_color = Tok.GOLD_DARK; p.border_width_bottom = 1
			d = Tok.box(Tok.BTN_DISABLED, 10, Tok.BTN_DISABLED_EDGE, 0, 0, 12)
			fc = Tok.ON_GOLD
		"danger":
			n = Tok.box(Tok.BTN_DANGER, 10, Tok.BTN_DANGER_EDGE, 0, 4, 12)
			n.border_width_bottom = 3
			h = n.duplicate(); h.bg_color = Tok.DANGER
			p = n.duplicate(); p.bg_color = Tok.BTN_DANGER_PRESSED
			d = Tok.box(Tok.BTN_DISABLED_EDGE, 10, Color(0, 0, 0, 0), 0, 0, 12)
		"ghost":
			n = Tok.box(Color(1, 1, 1, 0.0), 10, Color(0, 0, 0, 0), 0, 0, 10)
			h = Tok.box(Color(1, 1, 1, 0.08), 10, Color(0, 0, 0, 0), 0, 0, 10)
			p = Tok.box(Color(1, 1, 1, 0.14), 10, Color(0, 0, 0, 0), 0, 0, 10)
			d = n
		"tab":
			n = Tok.box(Tok.SURFACE, 8, Tok.DIVIDER, 1, 0, 10)
			h = Tok.box(Tok.ELEVATED, 8, Tok.DIVIDER, 1, 0, 10)
			p = Tok.box(Tok.ELEVATED, 8, Tok.GOLD, 1, 0, 10)
			d = n
		_:
			n = Tok.box(Tok.ELEVATED, 10, Tok.DIVIDER, 1, 4, 12)
			h = Tok.box(Tok.PANEL_HOVER, 10, Tok.GOLD_DARK, 1, 4, 12)
			p = Tok.box(Tok.PANEL_PRESSED, 10, Tok.GOLD, 1, 0, 12)
			d = Tok.box(Tok.PANEL_DISABLED, 10, Tok.DIVIDER, 1, 0, 12)
	if selected:
		if kind == "tab":
			n = Tok.box(Tok.GOLD, 8, Tok.GOLD_DARK, 0, 0, 10)
			fc = Tok.ON_GOLD
		else:
			n = Tok.box(Tok.PANEL_HOVER, 10, Tok.GOLD, 3, 6, 12)
		h = n
		d = n
	if glyph != "":
		for st in [n, h, p, d]:
			st.content_margin_left = 44.0
	if lead_margin > 0.0:
		for st in [n, h, p, d]:
			st.content_margin_left = lead_margin
	add_theme_stylebox_override("normal", n)
	add_theme_stylebox_override("hover", h)
	add_theme_stylebox_override("pressed", p)
	add_theme_stylebox_override("disabled", d)
	add_theme_stylebox_override("focus", n)
	add_theme_color_override("font_color", fc)
	add_theme_color_override("font_hover_color", fc)
	add_theme_color_override("font_pressed_color", fc)
	add_theme_color_override("font_disabled_color", fc if selected else Color(Tok.TEXT_2, 0.55))

func _draw() -> void:
	var dis := disabled
	var base: Color = Tok.ON_GOLD if kind == "primary" else (Tok.GOLD if selected and kind != "tab" else Tok.TEXT)
	if kind == "tab" and selected:
		base = Tok.ON_GOLD
	if glyph != "":
		var gx := 26.0
		Glyphs.draw(self, glyph, Vector2(gx, size.y * 0.5), minf(size.y * 0.42, 26.0), Color(base, 0.4 if dis else 0.95))
