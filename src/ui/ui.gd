class_name UI
extends RefCounted
## Layout/builder helpers shared by every screen.

const MIN_FONT := 20     # about 10-11 dp on a typical phone (720 px canvas = 0.5-0.57 dp/px)
const FIELD_FONT := 16   # on-pitch markers only: they sit inside small discs
## 48 dp touch target. 1 canvas px is about 0.57 dp on a 411 dp wide phone (720 px canvas), so 48 dp is 84 px.
const TOUCH := 84.0

static func label(text: String, size: int = Tok.S_BODY, color: Color = Tok.TEXT, font: String = "body", align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	# Legibility floor: the 720 px canvas maps to about 0.57 dp per px on a typical phone, so 16 px is about 9 dp.
	l.add_theme_font_size_override("font_size", maxi(size, MIN_FONT))
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", Tok.font(font))
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func title(text: String, size: int = Tok.S_TITLE) -> Label:
	return label(text.to_upper(), size, Tok.TEXT, "display")

static func caption(text: String) -> Label:
	return label(text, Tok.S_CAP, Tok.TEXT_2, "bold")

static func vbox(children: Array = [], sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	for c in children:
		v.add_child(c)
	return v

static func hbox(children: Array = [], sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	for c in children:
		h.add_child(c)
	return h

static func spacer(expand: bool = true, w: float = 0.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(w, w)
	return c

static func margin(child: Control, l: int = 0, t: int = 0, r: int = 0, b: int = 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	m.add_child(child)
	return m

static func panel(child: Control = null, bg: Color = Tok.SURFACE, pad: int = 14, radius: int = Tok.R, border: Color = Tok.DIVIDER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tok.box(bg, radius, border, 1, 0, pad))
	if child:
		p.add_child(child)
	return p

static func expand(c: Control, h: bool = true, v: bool = true) -> Control:
	if h: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if v: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

static func divider(vertical: bool = false) -> ColorRect:
	var r := ColorRect.new()
	r.color = Tok.DIVIDER
	r.custom_minimum_size = Vector2(1, 1) if not vertical else Vector2(1, 1)
	if vertical:
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

static var bpo: int = 6          # presentation only: balls in an over of the match on screen (5 in the Hundred); set by the match screen

static func overs_text(balls: int) -> String:
	return "%d.%d" % [balls / bpo, balls % bpo]

static func sr(runs: int, balls: int) -> String:
	return "%.1f" % (runs * 100.0 / balls) if balls > 0 else "-"

static func econ(runs: int, balls: int) -> String:
	return "%.2f" % (runs * float(bpo) / balls) if balls > 0 else "-"

## Fade a node in (position is container-managed, so never tween it).
static func appear(n: Control, _from: Vector2 = Vector2.ZERO, t: float = 0.28) -> void:
	n.modulate.a = 0.0
	n.create_tween().tween_property(n, "modulate:a", 1.0, t)

## Trims `text` with an ellipsis so it renders no wider than max_w at the given font size (used where a name can be arbitrarily long).
static func fit(text: String, font: Font, size: int, max_w: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= max_w:
		return text
	var t := text
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
		t = t.left(t.length() - 1)
	return t + "…"
