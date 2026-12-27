class_name Glyphs
extends RefCounted
## Small original vector icons drawn in code (no external assets). `c` is the centre, `s` the nominal size in px.

static func draw(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var r := s * 0.5
	var w := maxf(2.0, s * 0.11)
	match name:
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.8), c + Vector2(r * 0.8, 0), c + Vector2(-r * 0.6, r * 0.8)]), col)
		"pause":
			ci.draw_rect(Rect2(c.x - r * 0.65, c.y - r * 0.75, r * 0.45, r * 1.5), col)
			ci.draw_rect(Rect2(c.x + r * 0.2, c.y - r * 0.75, r * 0.45, r * 1.5), col)
		"teams":
			ci.draw_circle(c + Vector2(-r * 0.4, -r * 0.35), r * 0.32, col)
			ci.draw_arc(c + Vector2(-r * 0.4, r * 0.85), r * 0.75, PI, TAU, 16, col, w, true)
			ci.draw_circle(c + Vector2(r * 0.45, -r * 0.2), r * 0.26, Color(col, 0.7))
			ci.draw_arc(c + Vector2(r * 0.45, r * 0.85), r * 0.6, PI, TAU, 16, Color(col, 0.7), w, true)
		"stats":
			for i in 3:
				var hh := r * (0.7 + i * 0.5)
				ci.draw_rect(Rect2(c.x - r * 0.9 + i * r * 0.65, c.y + r * 0.8 - hh, r * 0.45, hh), col)
		"gear":
			ci.draw_arc(c, r * 0.55, 0, TAU, 24, col, w * 1.3, true)
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 0.7, c + Vector2(cos(a), sin(a)) * r * 1.0, col, w * 1.2, true)
			ci.draw_circle(c, r * 0.2, col)
		"trophy":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.8), c + Vector2(r * 0.6, -r * 0.8), c + Vector2(r * 0.4, r * 0.1), c + Vector2(-r * 0.4, r * 0.1)]), col)
			ci.draw_rect(Rect2(c.x - r * 0.1, c.y + r * 0.1, r * 0.2, r * 0.5), col)
			ci.draw_rect(Rect2(c.x - r * 0.5, c.y + r * 0.6, r * 1.0, r * 0.25), col)
			ci.draw_arc(c + Vector2(-r * 0.62, -r * 0.45), r * 0.28, PI * 0.5, PI * 1.5, 10, col, w, true)
			ci.draw_arc(c + Vector2(r * 0.62, -r * 0.45), r * 0.28, -PI * 0.5, PI * 0.5, 10, col, w, true)
		"target":
			ci.draw_arc(c, r * 0.9, 0, TAU, 28, col, w, true)
			ci.draw_arc(c, r * 0.5, 0, TAU, 24, col, w, true)
			ci.draw_circle(c, r * 0.18, col)
		"card":
			ci.draw_rect(Rect2(c.x - r * 0.7, c.y - r * 0.85, r * 1.4, r * 1.7), col, false, w)
			for i in 3:
				ci.draw_line(c + Vector2(-r * 0.4, -r * 0.4 + i * r * 0.45), c + Vector2(r * 0.4, -r * 0.4 + i * r * 0.45), col, w * 0.8)
		"odds":
			for i in 3:
				var hh: float = r * [0.8, 1.4, 1.1][i]
				ci.draw_rect(Rect2(c.x - r * 0.9 + i * r * 0.65, c.y + r * 0.7 - hh, r * 0.45, hh), col)
		"field":
			ci.draw_arc(c, r * 0.9, 0, TAU, 28, col, w, true)
			ci.draw_rect(Rect2(c.x - r * 0.1, c.y - r * 0.4, r * 0.2, r * 0.8), col)
			for i in 5:
				var a := TAU * i / 5.0 + 0.4
				ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.12, col)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.15, -r), c + Vector2(-r * 0.6, r * 0.15), c + Vector2(-r * 0.05, r * 0.15), c + Vector2(-r * 0.2, r), c + Vector2(r * 0.65, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), col)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(r * 0.3, -r * 0.7), c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.3, r * 0.7)]), col, w * 1.3, true)
		"speed":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.7), c + Vector2(0, 0), c + Vector2(-r * 0.8, r * 0.7)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.7), c + Vector2(r * 0.8, 0), c + Vector2(0, r * 0.7)]), col)
		"ball":
			ci.draw_circle(c, r * 0.85, col)
			ci.draw_arc(c, r * 0.55, -0.8, 0.8, 10, Color(1, 1, 1, 0.75), w * 0.7, true)
			ci.draw_arc(c, r * 0.55, PI - 0.8, PI + 0.8, 10, Color(1, 1, 1, 0.75), w * 0.7, true)
		"sim":
			ci.draw_arc(c, r * 0.75, -PI * 0.2, PI * 1.5, 24, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.55, -r * 0.95), c + Vector2(r * 1.0, -r * 0.35), c + Vector2(r * 0.25, -r * 0.35)]), col)
