extends Control
## Top-down ground. Purely presentational: it draws an already-resolved delivery event and
## can be skipped at any time without affecting the match.

const T = preload("res://ui/theme.gd")
signal finished

## Fielder positions per preset as [angle_deg, radius]; angle 0 = towards the bowler's end.
const FIELDS := {
	"balanced": [[170, .2], [-150, .45], [-100, .55], [-60, .85], [-20, .85], [25, .85], [70, .6], [110, .85], [150, .85]],
	"attacking": [[168, .18], [175, .2], [-140, .3], [-95, .45], [-55, .5], [30, .5], [75, .45], [120, .5], [-25, .55]],
	"defensive": [[-150, .9], [-110, .9], [-70, .9], [-30, .9], [10, .92], [50, .9], [90, .9], [130, .9], [165, .9]],
	"powerplay": [[170, .2], [-150, .4], [-95, .5], [-35, .5], [20, .5], [70, .55], [115, .9], [-120, .9], [150, .9]],
	"death_overs": [[-170, .95], [-130, .92], [-90, .9], [-50, .9], [-10, .93], [30, .9], [70, .9], [115, .9], [160, .92]],
	"spin_attack": [[172, .18], [-160, .25], [-100, .4], [-45, .45], [35, .45], [80, .4], [130, .5], [-130, .8], [150, .8]],
	"boundary_protection": [[-165, .93], [-125, .93], [-85, .92], [-45, .93], [-5, .95], [35, .93], [75, .92], [115, .93], [155, .93]],
}

var field_id := "balanced"
var ev: Dictionary = {}
var t := 1.0                 # animation progress 0..1
var _tween: Tween
var _flash := 0.0            # wicket flash


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_field(id: String) -> void:
	field_id = id if FIELDS.has(id) else "balanced"
	queue_redraw()


func play(event: Dictionary, dur := 1.15) -> void:
	ev = event
	field_id = event.field if FIELDS.has(event.field) else field_id
	_flash = 0.0
	if _tween:
		_tween.kill()
	t = 0.0
	_tween = create_tween()
	_tween.tween_method(_set_t, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.finished.connect(func() -> void: finished.emit())


func skip() -> void:
	if t < 1.0:
		if _tween:
			_tween.kill()
		t = 1.0
		queue_redraw()
		finished.emit()


func is_animating() -> bool:
	return t < 1.0


func _set_t(v: float) -> void:
	t = v
	queue_redraw()


func _geo() -> Dictionary:
	var c: Vector2 = size * 0.5
	var ry: float = size.y * 0.47
	var rx: float = minf(size.x * 0.48, ry * 1.5)
	return {"c": c, "rx": rx, "ry": ry}


func _pt(g: Dictionary, ang_deg: float, rad: float) -> Vector2:
	var a := deg_to_rad(ang_deg)
	return g.c + Vector2(sin(a) * g.rx * rad, -cos(a) * g.ry * rad)


func _draw() -> void:
	var g := _geo()
	var c: Vector2 = g.c
	draw_rect(Rect2(Vector2.ZERO, size), Color("0d1a2c"))
	# grass: concentric stripes
	for i in range(8, 0, -1):
		var f := float(i) / 8.0
		_ellipse(c, g.rx * f, g.ry * f, T.GRASS_A if i % 2 == 0 else T.GRASS_B)
	# rope + 30-yard circle
	_ellipse_line(c, g.rx, g.ry, Color(1, 1, 1, 0.85), 3.0)
	_ellipse_line(c, g.rx * 0.5, g.ry * 0.5, Color(1, 1, 1, 0.22), 2.0)
	# pitch
	var pw: float = g.rx * 0.07
	var ph: float = g.ry * 0.42
	draw_rect(Rect2(c.x - pw, c.y - ph, pw * 2, ph * 2), T.PITCH)
	draw_line(Vector2(c.x - pw * 1.6, c.y - ph * 0.78), Vector2(c.x + pw * 1.6, c.y - ph * 0.78), Color(1, 1, 1, 0.8), 2)
	draw_line(Vector2(c.x - pw * 1.6, c.y + ph * 0.78), Vector2(c.x + pw * 1.6, c.y + ph * 0.78), Color(1, 1, 1, 0.8), 2)
	for e in [-ph, ph]:
		for dx in [-4.0, 0.0, 4.0]:
			draw_line(Vector2(c.x + dx, c.y + e - 6), Vector2(c.x + dx, c.y + e + 6), Color("f4ecd6"), 2)
	# fielders
	var spots: Array = FIELDS[field_id]
	for s in spots:
		var p := _pt(g, float(s[0]), float(s[1]))
		draw_circle(p + Vector2(1, 3), 10, Color(0, 0, 0, 0.3))
		draw_circle(p, 10, Color("f2f6ff"))
		draw_circle(p, 10, T.INTENT_COL[1], false, 2.5)
	draw_circle(c + Vector2(0, ph + 14), 8, Color("f2f6ff"))   # keeper
	draw_circle(c + Vector2(0, ph + 14), 8, T.GOLD, false, 2.0)
	draw_circle(c + Vector2(0, -ph - 6), 8, T.ACCENT)           # bowler end
	draw_circle(c + Vector2(0, ph - 6), 9, T.GOLD)              # batter
	if ev.is_empty():
		return
	_draw_ball(g, c, ph)


func _draw_ball(g: Dictionary, c: Vector2, ph: float) -> void:
	var seed_a := float((int(ev.n) * 2654435761) % 360)
	var line_off: float = {"off": -1.0, "stump": 0.0, "leg": 1.0}.get(ev.line, 0.0) * g.rx * 0.03
	var from := c + Vector2(0, -ph + 4)
	var to := c + Vector2(line_off, ph - 8)
	var pitch_t := 0.42
	if t < pitch_t:
		var k := t / pitch_t
		var p := from.lerp(to, k)
		var bounce := sin(k * PI) * 10.0 * (0.4 if ev.delivery in ["yorker", "full"] else 1.0)
		draw_circle(p + Vector2(0, -bounce), 5, Color("ff4a3a"))
		return
	var k := (t - pitch_t) / (1.0 - pitch_t)
	var kind := _kind()
	var dest := to
	var arc := 0.0
	match kind:
		"wicket":
			dest = c + Vector2(0, ph + 2)
			_flash = k
			draw_rect(Rect2(c.x - 14, c.y + ph - 12, 28, 26), Color(T.DANGER.r, T.DANGER.g, T.DANGER.b, 0.55 * (1.0 - k)))
		"wide":
			dest = to + Vector2(g.rx * 0.18 * (1 if int(seed_a) % 2 == 0 else -1), 24)
		"dot":
			dest = to + Vector2(sin(deg_to_rad(seed_a)) * g.rx * 0.08, -g.ry * 0.12)
		"1", "2", "3":
			var dist: float = {"1": 0.35, "2": 0.55, "3": 0.72}[kind]
			dest = _pt(g, seed_a, dist)
		"4":
			dest = _pt(g, seed_a, 1.0)
		"6":
			dest = _pt(g, seed_a, 1.12)
			arc = 1.0
	var e := 1.0 - pow(1.0 - k, 2.0)
	var p2 := to.lerp(dest, e)
	var lift: float = sin(e * PI) * (g.ry * 0.5 if arc > 0.0 else g.ry * 0.06)
	var trail_col: Color = T.INTENT_COL.get(int(ev.intent), T.GOLD)
	var steps := 14
	for i in steps:
		var kk := float(i) / steps * e
		var q := to.lerp(dest, kk)
		var ql: float = sin(kk * PI) * (g.ry * 0.5 if arc > 0.0 else g.ry * 0.06)
		draw_circle(q + Vector2(0, -ql), 3.0 * (0.4 + float(i) / steps), Color(trail_col.r, trail_col.g, trail_col.b, 0.5 * float(i) / steps))
	var size_b := 5.0 + (3.0 * sin(e * PI) if arc > 0.0 else 0.0)
	draw_circle(p2 + Vector2(0, -lift + 4), size_b, Color(0, 0, 0, 0.25))
	draw_circle(p2 + Vector2(0, -lift), size_b, Color("ff4a3a"))
	if kind == "4" and k > 0.9:
		draw_arc(dest, 22, 0, TAU, 24, T.GOLD, 3.0)
	if kind == "6" and k > 0.8:
		draw_arc(dest, 30, 0, TAU, 28, T.INTENT_COL[6], 4.0)


func _kind() -> String:
	if ev.wicket != null:
		return "wicket"
	if ev.extra == "wide":
		return "wide"
	if ev.boundary == "6":
		return "6"
	if ev.boundary == "4":
		return "4"
	var r := int(ev.bat_runs)
	return "dot" if r == 0 else str(mini(r, 3))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _ellipse_line(c: Vector2, rx: float, ry: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 65:
		var a := TAU * i / 64.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w, true)
