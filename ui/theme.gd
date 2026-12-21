extends RefCounted
## Visual language: dark broadcast look, one accent per meaning, generous touch targets.
## Everything is drawn from code so the UI scales on any aspect ratio.

const BG := Color("0a1020")
const PANEL := Color("131d33")
const PANEL_HI := Color("1c2a47")
const LINE := Color("2a3b60")
const TEXT := Color("eef3ff")
const MUTED := Color("8fa0c4")
const ACCENT := Color("38e0b0")      # go / positive
const GOLD := Color("ffc94a")        # highlight
const DANGER := Color("ff5d73")      # wicket / risk
const GRASS_A := Color("1f6b45")
const GRASS_B := Color("1b5f3d")
const PITCH := Color("c9b27c")

## Risk ladder for batting intents 1, 2, 3, 4, 6 (cool = safe, hot = risky).
const INTENT_COL := {1: Color("4aa8ff"), 2: Color("38e0b0"), 3: Color("b8e04a"), 4: Color("ffa63d"), 6: Color("ff4f8b")}
const INTENT_NAME := {1: "Rotate", 2: "Push", 3: "Run hard", 4: "Drive", 6: "Slog"}
const INTENT_RISK := {1: 1, 2: 2, 3: 3, 4: 4, 6: 5}
const MIN_TOUCH := 64.0

const DELIVERY_NAME := {
	"yorker": "Yorker", "good_length": "Good length", "full": "Full", "short": "Short", "bouncer": "Bouncer",
	"slower_ball": "Slower ball", "stock": "Stock", "topspinner": "Top-spinner", "googly": "Googly",
	"flipper": "Flipper", "slider": "Slider", "arm_ball": "Arm ball"}
const FIELD_NAME := {
	"attacking": "Attacking", "balanced": "Balanced", "defensive": "Defensive", "powerplay": "Powerplay",
	"death_overs": "Death overs", "spin_attack": "Spin attack", "boundary_protection": "Boundary guard"}
const MODE_NAME := {"control": "Control", "standard": "Standard", "attack": "Attack", "variation": "Mix it up"}
const LINE_NAME := {"off": "Off", "stump": "Stumps", "leg": "Leg"}


static func box(bg: Color, radius := 14, border := Color(0, 0, 0, 0), bw := 0, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	if pad > 0:
		s.set_content_margin_all(pad)
	return s


static func style_button(b: Button, col: Color, text_col := TEXT, radius := 16) -> void:
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, MIN_TOUCH)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_color_override("font_disabled_color", MUTED)
	var n := box(col, radius, col.lightened(0.25), 2)
	var h := box(col.lightened(0.12), radius, col.lightened(0.4), 2)
	var p := box(col.darkened(0.2), radius, col.lightened(0.25), 2)
	var d := box(PANEL, radius, LINE, 2)
	for st in [n, h, p, d]:
		st.content_margin_left = 12
		st.content_margin_right = 12
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)


static func label(text: String, size := 18, col := TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_constant_override("outline_size", 1)
		l.add_theme_color_override("font_outline_color", col)
	return l


static func panel(pad := 14, bg := PANEL, radius := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, LINE, 1, pad))
	return p


static func chip(text: String, col: Color, size := 15) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(col.darkened(0.55), 99, col, 1, 8))
	var l := label(text, size, col.lightened(0.35))
	l.name = "L"
	p.add_child(l)
	return p
