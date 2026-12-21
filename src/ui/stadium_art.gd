class_name StadiumArt
extends Control
## Procedural floodlit stadium hero art (original, no external images).

var seed_v := 3
var tint := Tok.GREEN
var show_pitch := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var w := size.x
	var h := size.y
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# sky gradient
	var top := Color("060B12")
	var mid := Color("10243A")
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.62), Vector2(0, h * 0.62)])
	draw_polygon(pts, PackedColorArray([top, top, mid, mid]))
	# stands (tiers of crowd)
	var hz := h * 0.58
	for tier in 4:
		var y0 := hz - h * (0.20 - tier * 0.045)
		var y1 := hz - h * (0.16 - tier * 0.045) + 6.0
		draw_rect(Rect2(0, y0, w, y1 - y0), Color(0.07, 0.10, 0.15).lightened(tier * 0.03))
		var n := int(w / 5.0)
		for i in n:
			var x := rng.randf() * w
			var y := y0 + rng.randf() * (y1 - y0)
			var cols := [Color("3B4F63"), Color("5A3B3B"), Color("3B5A4C"), Color("8A7A55"), Color("52667A"), Color("A06A3C")]
			draw_circle(Vector2(x, y), 1.8 + rng.randf() * 1.4, Color(cols[rng.randi() % cols.size()], 0.85))
	# roof / scoreboard silhouette
	draw_rect(Rect2(0, hz - h * 0.235, w, h * 0.018), Color("0A1018"))
	# floodlight towers with glow
	for tx in [w * 0.12, w * 0.88, w * 0.34, w * 0.66]:
		var ty: float = hz - h * 0.34 - (0.0 if tx < w * 0.2 or tx > w * 0.8 else h * 0.02)
		draw_line(Vector2(tx, hz - h * 0.1), Vector2(tx, ty), Color("1A2430"), 4.0)
		for g in 6:
			draw_circle(Vector2(tx, ty), h * (0.22 - g * 0.03), Color(1.0, 0.96, 0.8, 0.018 + g * 0.012))
		for r in 2:
			for c in 3:
				draw_circle(Vector2(tx - 12 + c * 12, ty - 6 + r * 11), 4.2, Color(1, 0.98, 0.9, 0.95))
	# field
	var cx := w * 0.5
	var cy := hz + h * 0.38
	var rx := w * 0.78
	var ry := h * 0.52
	var gpts := PackedVector2Array()
	for i in 64:
		var a := TAU * i / 64.0
		gpts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(gpts, tint.darkened(0.35))
	for i in 10:
		var k := 1.0 - i / 10.0
		var p2 := PackedVector2Array()
		for j in 64:
			var a2 := TAU * j / 64.0
			p2.append(Vector2(cx + cos(a2) * rx * k, cy + sin(a2) * ry * k))
		draw_colored_polygon(p2, tint.darkened(0.35 if i % 2 == 0 else 0.5))
	# boundary rope
	var rp := PackedVector2Array(gpts)
	rp.append(gpts[0])
	draw_polyline(rp, Color(1, 1, 1, 0.7), 2.0, true)
	if show_pitch:
		var pw := w * 0.05
		var px := cx
		var p_top := hz + h * 0.1
		var p_bot := h * 0.99
		var poly := PackedVector2Array([Vector2(px - pw * 0.35, p_top), Vector2(px + pw * 0.35, p_top), Vector2(px + pw * 1.15, p_bot), Vector2(px - pw * 1.15, p_bot)])
		draw_colored_polygon(poly, Color("B79A62"))
		draw_line(Vector2(px - pw * 0.45, p_top + 6), Vector2(px + pw * 0.45, p_top + 6), Color(1, 1, 1, 0.8), 1.5)
	# haze + vignette
	draw_rect(Rect2(0, hz - 4, w, 8), Color(1, 1, 1, 0.04))
	var vg := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
	draw_polygon(vg, PackedColorArray([Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
