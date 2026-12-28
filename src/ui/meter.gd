class_name Meter
extends Control
## A labelled horizontal gauge from 0 to 100 (board confidence, fan mood, squad spirit): a title on the left, a bar, and a plain word for how it stands.
## The word comes from the value only, so the same state always reads the same.

var title := ""
var value := 50.0
var tint := Color.WHITE

static func make(title_text: String, v: float) -> Meter:
	var m := Meter.new()
	m.title = title_text
	m.value = clampf(v, 0.0, 100.0)
	m.tint = colour_for(m.value)
	m.custom_minimum_size = Vector2(0, 40)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m

static func word_for(v: float) -> String:
	if v >= 80.0:
		return "Delighted"
	if v >= 62.0:
		return "Happy"
	if v >= 45.0:
		return "Satisfied"
	if v >= 30.0:
		return "Uneasy"
	return "Angry"

static func colour_for(v: float) -> Color:
	if v >= 62.0:
		return Tok.SUCCESS
	if v >= 40.0:
		return Tok.WARN
	return Tok.DANGER

func _draw() -> void:
	var f: Font = Tok.font("bold")
	var fs := 20
	var tw := 170.0
	var ww := 118.0
	draw_string(f, Vector2(0, size.y * 0.5 + 7), title, HORIZONTAL_ALIGNMENT_LEFT, tw, fs, Tok.TEXT_2)
	var bx := tw + 6.0
	var bw := maxf(size.x - tw - ww - 12.0, 40.0)
	var by := size.y * 0.5 - 8.0
	draw_rect(Rect2(bx, by, bw, 16.0), Color(1, 1, 1, 0.08))
	draw_rect(Rect2(bx, by, bw * value / 100.0, 16.0), tint)
	draw_string(f, Vector2(bx + bw + 10.0, size.y * 0.5 + 7), word_for(value), HORIZONTAL_ALIGNMENT_LEFT, ww, fs, tint)
