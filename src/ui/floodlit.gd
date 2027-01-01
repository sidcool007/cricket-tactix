class_name Floodlit
extends Control
## The house backdrop: a cricket ground at night. `scene` is "menu" (the ground in perspective from behind the bowler, a ball bowled toward the camera
## on a loop) or "soft" (sky, light towers and crowd only: cheap enough for every other screen). Decorative; never affects play.

var scene := "menu"
var accent := Color("F2A900")          # a team colour can tint the light
var _t := 0.0
var _crowd: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 64:
		_crowd.append([rng.randf(), rng.randf(), rng.randf_range(2.0, 5.0), rng.randi() % 5])

func _process(d: float) -> void:
	if scene == "menu":
		_t = fmod(_t + d / 2.8, 1.0)
		queue_redraw()

func _glow(c: Vector2, r: float, col: Color) -> void:
	for i in 6:
		var k := 1.0 - float(i) / 6.0
		draw_circle(c, r * (0.25 + 0.75 * k), Color(col, col.a * (0.10 + 0.10 * (1.0 - k))))

func _draw() -> void:
	var w := size.x
	var h := size.y
	# sky
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color("03100B"), Color("03100B"), Color("0A1F17"), Color("0A1F17")]))
	var hy := h * (0.27 if scene == "menu" else 0.075)
	# light towers and their cones
	for side in [0.10, 0.90]:
		var tx: float = w * side
		var tall := 0.16 if scene == "menu" else 0.05
		var ty := hy - h * tall
		draw_rect(Rect2(tx - 3, ty, 6, h * tall), Color("161F22"))
		for k in 5:
			draw_rect(Rect2(tx - 22 + k * 9, ty - 10, 7, 7), Color("FFF4D0"))
		_glow(Vector2(tx, ty - 4), 90.0 if scene == "menu" else 46.0, Color("FFF0C4", 0.55 if scene == "menu" else 0.35))
		var cone := PackedVector2Array([Vector2(tx - 10, ty), Vector2(tx + 10, ty), Vector2(w * 0.5 + (tx - w * 0.5) * -0.2 + 160, hy + h * 0.42), Vector2(w * 0.5 + (tx - w * 0.5) * -0.2 - 160, hy + h * 0.42)])
		draw_colored_polygon(cone, Color("FFF0C4", 0.035))
	# stands and crowd
	draw_rect(Rect2(0, hy - h * 0.055, w, h * 0.055), Color("0B1418"))
	for c in _crowd:
		var cx: float = c[0] * w
		var cy: float = hy - h * 0.052 + c[1] * h * 0.046
		var cols := [Color("E0524F", 0.55), Color("F2C94C", 0.5), Color("FFFFFF", 0.4), Color("4C8DDB", 0.5), Color("55B985", 0.45)]
		draw_circle(Vector2(cx, cy), c[2], Color(cols[c[3]], cols[c[3]].a * (1.0 if scene == "menu" else 0.55)))
	if scene != "menu":
		draw_polygon(PackedVector2Array([Vector2(0, hy), Vector2(w, hy), Vector2(w, h), Vector2(0, h)]), PackedColorArray([Color("0E2A1E"), Color("0E2A1E"), Color("071A12"), Color("071A12")]))
		_vignette(w, h)
		return
	# the ground in perspective: mowing bands that widen toward the camera
	var gh := h - hy
	var y := hy
	var band := 0
	var step := 6.0
	while y < h:
		var bh := step
		var col := Color("12402B") if band % 2 == 0 else Color("0F3626")
		draw_rect(Rect2(0, y, w, bh + 1.0), col)
		y += bh
		step *= 1.16
		band += 1
	# boundary rope curve near the horizon
	draw_arc(Vector2(w * 0.5, hy + gh * 0.92), w * 0.62, PI * 1.08, PI * 1.92, 40, Color(1, 1, 1, 0.16), 3.0, true)
	# pitch: a trapezoid toward the camera, creases and far stumps
	var cx2 := w * 0.5
	var far_w := 9.0
	var near_w := w * 0.105
	var py0 := hy + gh * 0.015
	var py1 := h * 0.485
	draw_colored_polygon(PackedVector2Array([Vector2(cx2 - far_w, py0), Vector2(cx2 + far_w, py0), Vector2(cx2 + near_w, py1), Vector2(cx2 - near_w, py1)]), Color("B99B6C"))
	draw_polygon(PackedVector2Array([Vector2(cx2 - far_w, py0), Vector2(cx2 + far_w, py0), Vector2(cx2 + near_w, py1), Vector2(cx2 - near_w, py1)]), PackedColorArray([Color(0, 0, 0, 0.32), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0)]))
	for cu in [0.08, 0.86]:
		var yy: float = lerpf(py0, py1, cu)
		var hw: float = lerpf(far_w, near_w, cu)
		draw_line(Vector2(cx2 - hw * 1.25, yy), Vector2(cx2 + hw * 1.25, yy), Color(1, 1, 1, 0.85), maxf(1.5, cu * 5.0))
	for k in 3:
		var sx: float = cx2 + (k - 1) * 3.6
		draw_line(Vector2(sx, py0 - 13), Vector2(sx, py0 + 2), Color("F2E7CF"), 2.0)
	# the ball, bowled toward the camera with a little bounce
	var u := clampf(_t * 1.25, 0.0, 1.0)
	var e := u * u * (1.2 - 0.2 * u)
	var bx: float = cx2 + sin(u * PI) * 10.0 * (1.0 - u)
	var by: float = lerpf(py0 - 6.0, py1 - 14.0, e) - absf(sin(u * PI * 2.4)) * 26.0 * (1.0 - u) * u * 3.0
	var br: float = lerpf(2.4, 15.0, e)
	for k in 5:
		var tu := clampf(u - 0.03 * (k + 1), 0.0, 1.0)
		var te := tu * tu * (1.2 - 0.2 * tu)
		draw_circle(Vector2(cx2 + sin(tu * PI) * 10.0 * (1.0 - tu), lerpf(py0 - 6.0, py1 - 14.0, te)), lerpf(2.4, 15.0, te) * 0.8, Color(1, 1, 1, 0.08 * (5 - k)))
	if u < 0.98:
		draw_circle(Vector2(bx, by), br, Color("D6372C"))
		draw_arc(Vector2(bx, by), br * 0.55, 0.3, 2.6, 10, Color(1, 1, 1, 0.85), maxf(1.0, br * 0.12), true)
	_vignette(w, h)

func _vignette(w: float, h: float) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0.01, 0.03, 0.02, 0.55), Color(0.01, 0.03, 0.02, 0.55)]))
