class_name Crest
extends Control
## Designed team crest (shield + colours + abbreviation). Used instead of licensed flags/logos.

var c1 := Color.WHITE
var c2 := Color.BLACK
var abbr := ""

static func make(team: Dictionary, sz: float = 64.0) -> Crest:
	var c := Crest.new()
	c.c1 = Color(team.c1)
	c.c2 = Color(team.c2)
	c.abbr = team.abbr
	c.custom_minimum_size = Vector2(sz, sz * 1.1)
	return c

func _draw() -> void:
	var w := size.x
	var h := size.y
	var pts := PackedVector2Array([Vector2(w * .06, h * .04), Vector2(w * .94, h * .04), Vector2(w * .94, h * .55),
		Vector2(w * .5, h * .98), Vector2(w * .06, h * .55)])
	draw_colored_polygon(pts, c1)
	# diagonal band
	var band := PackedVector2Array([Vector2(w * .06, h * .30), Vector2(w * .94, h * .12), Vector2(w * .94, h * .30), Vector2(w * .06, h * .48)])
	draw_colored_polygon(band, c2)
	var line := PackedVector2Array(pts)
	line.append(pts[0])
	draw_polyline(line, Color(1, 1, 1, 0.85), maxf(2.0, w * 0.04), true)
	var f := Tok.font("display")
	var fs := int(h * 0.26)
	var col := Tok.readable_on(c1)
	draw_string(f, Vector2(0, h * .70), abbr, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)
