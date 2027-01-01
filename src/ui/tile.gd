class_name Tile
extends Button
## Large selectable tile (batting intents, formats, deliveries). Draws a big title and caption.

var title := ""
var sub := ""
var accent := Tok.GOLD
var selected := false : set = set_selected
var badge := ""
var title_size := 44
var tag := ""   # small top-left tag e.g. "RECOMMENDED"
var risk := 0   # 0 = none; 1..5 draws a risk meter of pips along the bottom edge
var odds_lines: Array = []   # up to two short lines of real odds under the caption, e.g. ["avg 1.5", "out 7%"]; the last one is tinted as the danger

static func make(t: String, s: String, acc: Color = Tok.GOLD) -> Tile:
	var b := Tile.new()
	b.title = t
	b.sub = s
	b.accent = acc
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 96)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.restyle()
	return b

func _ready() -> void:
	custom_minimum_size.y = maxf(custom_minimum_size.y, UI.TOUCH)
	pivot_offset = size * 0.5
	resized.connect(func(): pivot_offset = size * 0.5)
	button_down.connect(func(): if not disabled: create_tween().tween_property(self, "scale", Vector2(0.95, 0.95), 0.06))
	button_up.connect(func(): create_tween().tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	pressed.connect(func():
		Sfx.play("click")
		Haptics.play("select"))
	restyle()

func set_selected(v: bool) -> void:
	selected = v
	restyle()
	queue_redraw()

func restyle() -> void:
	# calm dark panels with a thin accent edge; the selected tile is the only one that glows
	var base := Tok.ELEVATED.lerp(accent, 0.06)
	var n := Tok.box(base, 12, Color(accent, 0.30), 1, 2, 8)
	var h := Tok.box(base.lightened(0.07), 12, Color(accent, 0.85), 2, 4, 8)
	var p := Tok.box(Tok.PANEL_PRESSED, 12, accent, 2, 0, 8)
	var d := Tok.box(Tok.PANEL_DEEP, 12, Tok.PANEL_DEEP_EDGE, 1, 0, 8)
	if selected:
		n = Tok.box(Tok.ELEVATED.lerp(accent, 0.20), 12, accent, 3, 14, 8)
		h = n
		d = n
	add_theme_stylebox_override("normal", n)
	add_theme_stylebox_override("hover", h)
	add_theme_stylebox_override("pressed", p)
	add_theme_stylebox_override("disabled", d)
	add_theme_stylebox_override("focus", n)

func _draw() -> void:
	var tc: Color = Tok.TEXT if (not disabled or selected) else Color(Tok.TEXT_2, 0.5)
	var f := Tok.font("display")
	var fs := title_size
	var th := f.get_height(fs)
	var sf := Tok.font("bold")
	var ss := UI.MIN_FONT
	var has_sub := sub != ""
	var lh: float = sf.get_height(ss) + 2.0
	var total := th + (lh if has_sub else 0.0) + lh * odds_lines.size()
	var y0 := (size.y - total) * 0.5 - (6.0 if risk > 0 else 0.0)
	# gloss + accent bar
	if selected:
		draw_rect(Rect2(10, 0, size.x - 20, 5), accent)
	elif not disabled:
		draw_rect(Rect2(size.x * 0.5 - 14, 6, 28, 3), Color(accent, 0.40))
	draw_string(f, Vector2(0, y0 + f.get_ascent(fs) + 4), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, tc)
	if has_sub:
		var sc: Color = accent.lerp(Tok.TEXT, 0.35) if not disabled else Color(Tok.TEXT_2, 0.4)
		draw_string(sf, Vector2(4, y0 + th + sf.get_ascent(ss) + 2), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, ss, sc)
	for oi in odds_lines.size():
		var oc: Color = Tok.TEXT_2 if oi < odds_lines.size() - 1 else Tok.DANGER_LIGHT
		if disabled and not selected:
			oc = Color(oc, 0.4)
		draw_string(sf, Vector2(4, y0 + th + (lh if has_sub else 0.0) + lh * oi + sf.get_ascent(ss) + 2), String(odds_lines[oi]), HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, ss, oc)
	if risk > 0:
		var pw := 14.0
		var gap := 5.0
		var x0 := (size.x - (pw * 5.0 + gap * 4.0)) * 0.5
		for i in 5:
			var col: Color = Tok.TEXT_2.darkened(0.45) if i >= risk else Tok.SUCCESS.lerp(Tok.DANGER, float(i) / 4.0)
			if disabled and not selected:
				col = Color(col, 0.4)
			draw_rect(Rect2(x0 + i * (pw + gap), size.y - 20, pw, 7), col)
	if tag == "SELECTED":
		var cc := Vector2(size.x - 22, 24)
		draw_circle(cc, 13, accent)
		draw_polyline(PackedVector2Array([cc + Vector2(-6, 0), cc + Vector2(-2, 5), cc + Vector2(7, -5)]), Tok.ON_GOLD, 3.0, true)
	elif tag != "":
		var tf := Tok.font("bold")
		var tw := tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT).x
		draw_rect(Rect2(size.x - tw - 14, 4, tw + 10, 26), Tok.SUCCESS, true)
		draw_string(tf, Vector2(size.x - tw - 9, 24), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT, Tok.ON_GREEN)
	if badge != "":
		var bf := Tok.font("bold")
		var bw := bf.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT).x
		draw_rect(Rect2(8, size.y - 32, bw + 12, 26), Color(0, 0, 0, 0.45), true)
		draw_string(bf, Vector2(14, size.y - 12), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT, Tok.TEXT_2)
