class_name Backdrop
extends Control
## Screen background in the game's flat "scoreboard" language: one dark field, one angled slab, faint crease lines.
## No glows, beams or gradients.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("0A1016"))
	# angled slab from the upper left, slightly lighter than the field
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.04), Vector2(w, 0), Vector2(w, h * 0.17), Vector2(0, h * 0.30)]), Color("0E1822"))
	# pitch creases at the foot of the screen: bowling crease, popping crease, return creases
	var col := Color(1, 1, 1, 0.035)
	var y0 := h * 0.80
	draw_line(Vector2(0, y0), Vector2(w, y0 - h * 0.02), col, 3.0)
	draw_line(Vector2(0, y0 + h * 0.07), Vector2(w, y0 + h * 0.05), col, 3.0)
	for i in 3:
		var x := w * (0.28 + i * 0.22)
		draw_line(Vector2(x, y0 - h * 0.02), Vector2(x, h), col, 2.0)
	# green foot: flat band
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.965), Vector2(w, h * 0.945), Vector2(w, h), Vector2(0, h)]), Color("123222"))
