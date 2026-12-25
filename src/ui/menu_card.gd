class_name MenuCard
extends Button
## Square-ish home-screen card: drawn icon in a gold roundel, a title and a one-line subtitle. Everything is drawn here so the
## card stays crisp at any size and keeps the 16 px text floor.

var title := ""
var sub := ""
var glyph := ""
var badge := ""   # optional small pill, e.g. "NEW"

static func make(t: String, s: String, g: String) -> MenuCard:
	var c := MenuCard.new()
	c.title = t
	c.sub = s
	c.glyph = g
	c.custom_minimum_size = Vector2(0, 150)
	c.focus_mode = Control.FOCUS_NONE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := Tok.box(Tok.SURFACE, 16, Tok.DIVIDER, 1, 0, 0)
	var h := Tok.box(Tok.ELEVATED, 16, Tok.GOLD_DARK, 1, 0, 0)
	var p := Tok.box(Tok.PANEL_PRESSED, 16, Tok.GOLD, 2, 0, 0)
	c.add_theme_stylebox_override("normal", n)
	c.add_theme_stylebox_override("hover", h)
	c.add_theme_stylebox_override("pressed", p)
	c.add_theme_stylebox_override("focus", n)
	c.add_theme_stylebox_override("disabled", n)
	return c

func _ready() -> void:
	pivot_offset = size * 0.5
	resized.connect(func(): pivot_offset = size * 0.5)
	button_down.connect(func(): create_tween().tween_property(self, "scale", Vector2(0.96, 0.96), 0.06))
	button_up.connect(func(): create_tween().tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	pressed.connect(func():
		Sfx.play("click")
		Haptics.play("select"))

func _draw() -> void:
	var c := Vector2(46, 40)
	draw_circle(c, 26, Color(Tok.GOLD, 0.16))
	draw_arc(c, 26, 0, TAU, 40, Color(Tok.GOLD, 0.55), 2.0, true)
	Glyphs.draw(self, glyph, c, 28, Tok.GOLD_LIGHT)
	var f := Tok.font("display")
	var fb := Tok.font("bold")
	draw_string(f, Vector2(18, size.y - 36), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, 24, Tok.TEXT)
	draw_string(fb, Vector2(18, size.y - 14), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, UI.MIN_FONT, Tok.TEXT_2)
	if badge != "":
		var bw := 20.0 + badge.length() * 10.0
		draw_rect(Rect2(size.x - bw - 10, 10, bw, 28), Tok.DANGER, true)
		draw_string(fb, Vector2(size.x - bw - 10 + 10, 31), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT, Color.WHITE)
