class_name Backdrop
extends Control
## Premium screen background: deep gradient, gold top glow, floodlight beams and faint mowing stripes. Cheap to draw (one static pass).

var accent := Tok.GOLD

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color("060B11")
	var mid := Color("0F1B27")
	var bot := Color("0B2418")
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.55), Vector2(0, h * 0.55)]), PackedColorArray([top, top, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]), PackedColorArray([mid, mid, bot, bot]))
	# floodlight beams from the top corners
	for side in 2:
		var x0 := w * (0.08 if side == 0 else 0.92)
		var dir := 1.0 if side == 0 else -1.0
		draw_polygon(PackedVector2Array([Vector2(x0, -10), Vector2(x0 + dir * w * 0.08, -10), Vector2(x0 + dir * w * 0.85, h * 0.7), Vector2(x0 + dir * w * 0.25, h * 0.7)]),
			PackedColorArray([Color(1, 0.96, 0.85, 0.035), Color(1, 0.96, 0.85, 0.035), Color(1, 0.96, 0.85, 0.0), Color(1, 0.96, 0.85, 0.0)]))
	# soft accent glow at the top centre
	for i in 7:
		draw_circle(Vector2(w * 0.5, -h * 0.02), w * (0.9 - i * 0.11), Color(accent, 0.012 + i * 0.004))
	# mowing stripes at the bottom
	var sh := h * 0.34
	for i in 9:
		if i % 2 == 0:
			draw_polygon(PackedVector2Array([Vector2(0, h - sh + sh * i / 9.0), Vector2(w, h - sh + sh * i / 9.0), Vector2(w, h - sh + sh * (i + 1) / 9.0), Vector2(0, h - sh + sh * (i + 1) / 9.0)]),
				PackedColorArray([Color(1, 1, 1, 0.012 + i * 0.002), Color(1, 1, 1, 0.012 + i * 0.002), Color(1, 1, 1, 0.012 + i * 0.002), Color(1, 1, 1, 0.012 + i * 0.002)]))
	# vignette
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
