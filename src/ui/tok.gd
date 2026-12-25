class_name Tok
extends RefCounted
## Central design tokens. Never hardcode colours/fonts in screens.

const BG := Color("101820")
const BG_DEEP := Color("0A1118")
const SURFACE := Color("18232D")
const ELEVATED := Color("22313D")
const GOLD := Color("D8B45A")
const GOLD_DARK := Color("A98733")
const GOLD_LIGHT := Color("F0D58C")
const GREEN := Color("247A4B")
const GREEN_LIGHT := Color("55B985")
const TEXT := Color("F4F6F8")
const TEXT_2 := Color("A9B4BE")
const SUCCESS := Color("55B985")
const WARN := Color("E9B44C")
const DANGER := Color("DF6161")    # lightened from DC5C5C so red text on SURFACE reaches 4.5:1
const DIVIDER := Color("34424D")
const BLUE := Color("4C8DDB")

# --- component colours (buttons, tiles, panels, ball chips). Keep every UI chrome colour here, not inline in screens.
const INK := Color("10161C")             # dark text on gold / amber badges
const ON_GOLD := Color("1A1405")         # text on primary buttons
const ON_GREEN := Color("07210F")        # text on green chips
const PANEL_DEEP := Color("151E26")
const PANEL_DEEP_EDGE := Color("232E37")
const PANEL_PRESSED := Color("1B2831")
const PANEL_DISABLED := Color("1B2630")
const PANEL_HOVER := Color("2B3D4B")
const PANEL_SELECTED := Color("2D4252")
const BTN_DISABLED := Color("3A4651")
const BTN_DISABLED_EDGE := Color("2D3841")
const BTN_DANGER := Color("8F3434")
const BTN_DANGER_EDGE := Color("5E2020")
const BTN_DANGER_PRESSED := Color("6E2626")
const WARN_DARK := Color("3A3118")       # extras chip fill
const BLUE_DARK := Color("2A4B6B")       # run chip fill
const DANGER_LIGHT := Color("F28B8B")
const INTENT_1 := Color("4C8DDB")
const INTENT_2 := Color("37B7A5")
const INTENT_3 := Color("E9B44C")
const INTENT_4 := Color("F28B3C")
const INTENT_6 := Color("E0524F")

const S_DISPLAY := 56
const S_TITLE := 36
const S_HEAD := 26
const S_BODY := 22
const S_CAP := 17
const S_NUM := 44

const PAD := 16
const R := 10

static var _fonts: Dictionary = {}

static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f: Font
	match kind:
		"display":
			f = _num(load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"))
		"cond":
			f = _num(load("res://assets/fonts/BarlowCondensed-Bold.ttf"))
		"bold":
			f = _num(load("res://assets/fonts/BarlowSemiCondensed-Bold.ttf"))
		_:
			f = _num(load("res://assets/fonts/BarlowSemiCondensed-Medium.ttf"))
	_fonts[kind] = f
	return f

static func _num(base: Font) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.opentype_features = {"tnum": 1}
	return fv

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = S_BODY
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_font("font", "Button", font("bold"))
	t.set_stylebox("panel", "PanelContainer", box(SURFACE, R))
	t.set_stylebox("panel", "Panel", box(SURFACE, R))
	var sb := box(Color(0, 0, 0, 0), 0)
	t.set_stylebox("focus", "Button", sb)
	# scroll bars: slim
	var grab := box(Color(TEXT_2, 0.35), 4)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0), 4))
	t.set_stylebox("grabber", "HScrollBar", grab)
	t.set_stylebox("scroll", "HScrollBar", box(Color(0, 0, 0, 0), 4))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)
	return t

static func box(bg: Color, radius: int = R, border: Color = Color(0, 0, 0, 0), bw: int = 0, shadow: int = 0, pad: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	# House shape: broadcast-graphics chamfer. Top-left and bottom-right corners are cut at 45 degrees
	# (corner_detail 1 renders a rounded corner as a straight cut); the other two stay almost square.
	if radius >= 6:
		var cut := int(clampf(radius * 0.85, 5.0, 14.0))
		s.corner_detail = 1
		s.corner_radius_top_left = cut
		s.corner_radius_bottom_right = cut
		s.corner_radius_top_right = 2
		s.corner_radius_bottom_left = 2
	else:
		s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	if shadow > 0:
		s.shadow_size = shadow
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_offset = Vector2(0, 3)
	if pad > 0:
		s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

static func team_color(c: String) -> Color:
	return Color(c)

static func readable_on(c: Color) -> Color:
	return Color("10161C") if c.get_luminance() > 0.45 else Color("FFFFFF")
