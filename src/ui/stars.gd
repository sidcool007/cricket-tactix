class_name Stars
extends Control
## Drawn star rating (font-independent).

var value := 0
var maxv := 3
var sz := 28.0

static func make(v: int, mx: int = 3, size_px: float = 28.0) -> Stars:
	var s := Stars.new()
	s.value = v
	s.maxv = mx
	s.sz = size_px
	s.custom_minimum_size = Vector2((size_px + 4.0) * mx, size_px)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s

func _draw() -> void:
	for k in maxv:
		var c := Vector2(sz * 0.5 + k * (sz + 4.0), sz * 0.5)
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + i * PI / 5.0
			var r := sz * 0.5 if i % 2 == 0 else sz * 0.22
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if k < value:
			draw_colored_polygon(pts, Tok.GOLD)
			pts.append(pts[0])
			draw_polyline(pts, Tok.GOLD_LIGHT, 1.5, true)
		else:
			draw_colored_polygon(pts, Color(Tok.DIVIDER, 0.7))
