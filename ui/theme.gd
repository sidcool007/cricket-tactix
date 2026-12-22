extends RefCounted
## Visual language: dark broadcast look, one accent per meaning, generous touch targets.
## Everything is drawn from code so the UI scales on any aspect ratio.

const BG := Color("101820")
const PANEL := Color("18232D")
const PANEL_HI := Color("22313D")
const LINE := Color("34424D")
const TEXT := Color("F4F6F8")
const MUTED := Color("A9B4BE")
const ACCENT := Color("55B985")      # success / go
const GOLD := Color("D8B45A")        # primary accent
const WARN := Color("E9B44C")
const DANGER := Color("DC5C5C")      # wicket / critical
const GRASS_A := Color("247A4B")
const GRASS_B := Color("1F6B42")
const PITCH := Color("c9b27c")

## Risk ladder for batting intents 1, 2, 3, 4, 6 (cool = safe, hot = risky).
const INTENT_COL := {1: Color("4aa8ff"), 2: Color("38e0b0"), 3: Color("b8e04a"), 4: Color("ffa63d"), 6: Color("ff4f8b")}
const INTENT_NAME := {1: "Rotate", 2: "Push", 3: "Run hard", 4: "Drive", 6: "Slog"}
const INTENT_DESC := {1: "Rotate Strike", 2: "Push for Two", 3: "Find the Gap", 4: "Find the Boundary", 6: "Attack the Boundary"}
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


## Insets (in canvas units) that keep content out of cut-outs and rounded corners.
static func safe_insets(vp: Viewport) -> Dictionary:
	var out := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var win := DisplayServer.window_get_size()
	var scr := DisplayServer.screen_get_size()
	var sa := DisplayServer.get_display_safe_area()
	if win.x <= 0 or scr.x <= 0 or sa.size.x <= 0:
		return out
	var k: float = vp.get_visible_rect().size.x / float(win.x)
	out.left = maxf(0.0, float(sa.position.x)) * k
	out.top = maxf(0.0, float(sa.position.y)) * k
	out.right = maxf(0.0, float(scr.x - sa.end.x)) * k
	out.bottom = maxf(0.0, float(scr.y - sa.end.y)) * k
	return out


static func style_tabs(tc: TabContainer) -> void:
	tc.add_theme_font_size_override("font_size", 18)
	tc.add_theme_color_override("font_selected_color", GOLD)
	tc.add_theme_color_override("font_unselected_color", MUTED)
	tc.add_theme_color_override("font_hovered_color", TEXT)
	var sel := box(PANEL, 10, GOLD, 0, 12)
	sel.border_width_bottom = 3
	var un := box(Color(0, 0, 0, 0), 10, Color(0, 0, 0, 0), 0, 12)
	tc.add_theme_stylebox_override("tab_selected", sel)
	tc.add_theme_stylebox_override("tab_hovered", un)
	tc.add_theme_stylebox_override("tab_unselected", un)
	tc.add_theme_stylebox_override("panel", box(PANEL, 12, LINE, 1, 14))
