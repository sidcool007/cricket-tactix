class_name Avatar
extends Control
## A flat-illustrated portrait bust for a player: skin, hair, beard and headwear are picked from the player's id (the same person always looks the same),
## the kit takes the team's two colours. Drawn at runtime, so it is sharp at any size and costs no asset. Used wherever a player is named.

const SKINS := [Color("F1C7A1"), Color("E4B489"), Color("C68642"), Color("A86A3C"), Color("7B4A2A"), Color("56341F")]
const HAIRS := [Color("15110F"), Color("241711"), Color("3B2616"), Color("5A3B22"), Color("7A7A7A")]

var c1 := Color("1F5FD1")
var c2 := Color("F2A900")
var skin := SKINS[0]
var hair := HAIRS[0]
var hair_style := 0        # 0 short, 1 curly, 2 bald, 3 swept
var beard := 0             # 0 none, 1 stubble, 2 full
var head_gear := 0         # 0 bare, 1 cap, 2 helmet
var plate := true          # the coloured disc behind the bust
var ring := Color(1, 1, 1, 0.0)
var face_w := 0.5
var brow := 0.0

static func make(p: Dictionary, team: Dictionary, sz: float = 96.0, gear: String = "auto") -> Avatar:
	var a := Avatar.new()
	a.c1 = Color(String(team.get("c1", "1F5FD1")))
	a.c2 = Color(String(team.get("c2", "F2A900")))
	var h: int = absi(hash(String(p.get("id", p.get("name", "x")))))
	a.skin = SKINS[h % SKINS.size()]
	a.hair = HAIRS[(h / 7) % HAIRS.size()]
	a.hair_style = (h / 31) % 4
	a.beard = 0 if (h / 101) % 3 == 0 else ((h / 101) % 3)
	a.face_w = 0.46 + float((h / 13) % 5) * 0.012
	a.brow = float((h / 17) % 3) * 0.008
	var role := String(p.get("role", "BAT"))
	match gear:
		"cap": a.head_gear = 1
		"helmet": a.head_gear = 2
		"bare": a.head_gear = 0
		_: a.head_gear = 2 if role in ["BAT", "WK"] and (h / 3) % 2 == 0 else (1 if role in ["BOWL", "AR"] else 0)
	if a.head_gear != 0 and a.hair_style == 2:
		a.hair_style = 0
	a.custom_minimum_size = Vector2(sz, sz)
	a.size = Vector2(sz, sz)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a

func _ellipse(cx: float, cy: float, rx: float, ry: float, col: Color, n: int = 28) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var t := TAU * float(i) / float(n)
		pts.append(Vector2(cx + cos(t) * rx, cy + sin(t) * ry))
	draw_colored_polygon(pts, col)

func _draw() -> void:
	var s := minf(size.x, size.y)
	var u := s / 100.0
	if plate:
		_ellipse(50 * u, 50 * u, 49 * u, 49 * u, Color(c1, 0.32))
		_ellipse(50 * u, 50 * u, 49 * u, 49 * u, Color(c1.darkened(0.55), 0.85))
	# shoulders and kit
	var sh := PackedVector2Array([Vector2(10, 100), Vector2(14, 80), Vector2(32, 71), Vector2(68, 71), Vector2(86, 80), Vector2(90, 100)])
	var shp := PackedVector2Array()
	for v in sh:
		shp.append(v * u)
	draw_colored_polygon(shp, c1)
	draw_colored_polygon(PackedVector2Array([Vector2(14, 80) * u, Vector2(22, 77) * u, Vector2(17, 100) * u, Vector2(10, 100) * u]), c2)          # sleeve stripe
	draw_colored_polygon(PackedVector2Array([Vector2(86, 80) * u, Vector2(78, 77) * u, Vector2(83, 100) * u, Vector2(90, 100) * u]), c2)
	# neck
	draw_rect(Rect2(43 * u, 62 * u, 14 * u, 14 * u), skin.darkened(0.12))
	# collar
	draw_colored_polygon(PackedVector2Array([Vector2(38, 71) * u, Vector2(50, 84) * u, Vector2(62, 71) * u, Vector2(56, 70) * u, Vector2(50, 77) * u, Vector2(44, 70) * u]), c2)
	# ears
	_ellipse((50 - face_w * 100.0 * 0.5) * u, 47 * u, 3.6 * u, 5.0 * u, skin.darkened(0.06))
	_ellipse((50 + face_w * 100.0 * 0.5) * u, 47 * u, 3.6 * u, 5.0 * u, skin.darkened(0.06))
	# hair behind the head for the curly and swept styles
	if hair_style == 1 and head_gear == 0:
		for i in 7:
			var a := PI + PI * float(i) / 6.0
			_ellipse((50 + cos(a) * (face_w * 50.0 + 2.0)) * u, (40 + sin(a) * 19.0) * u, 7.5 * u, 7.5 * u, hair, 14)
	# head
	_ellipse(50 * u, 44 * u, face_w * 50.0 * u, 24 * u, skin)
	# beard
	if beard == 2:
		draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 48, 47) * u, Vector2(50 - face_w * 40, 62) * u, Vector2(50, 69) * u, Vector2(50 + face_w * 40, 62) * u, Vector2(50 + face_w * 48, 47) * u, Vector2(50 + face_w * 30, 54) * u, Vector2(50, 57) * u, Vector2(50 - face_w * 30, 54) * u]), hair)
	elif beard == 1:
		draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 46, 50) * u, Vector2(50 - face_w * 34, 63) * u, Vector2(50, 67) * u, Vector2(50 + face_w * 34, 63) * u, Vector2(50 + face_w * 46, 50) * u, Vector2(50 + face_w * 30, 56) * u, Vector2(50, 58) * u, Vector2(50 - face_w * 30, 56) * u]), Color(hair, 0.42))
	# hair on top
	if head_gear == 0:
		if hair_style == 0:
			draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 52, 44) * u, Vector2(50 - face_w * 46, 28) * u, Vector2(50, 19) * u, Vector2(50 + face_w * 46, 28) * u, Vector2(50 + face_w * 52, 44) * u, Vector2(50 + face_w * 38, 33) * u, Vector2(50, 30) * u, Vector2(50 - face_w * 38, 33) * u]), hair)
		elif hair_style == 3:
			draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 52, 46) * u, Vector2(50 - face_w * 44, 27) * u, Vector2(50 + 6, 18) * u, Vector2(50 + face_w * 50, 30) * u, Vector2(50 + face_w * 52, 42) * u, Vector2(50 + face_w * 34, 31) * u, Vector2(50 - 6, 28) * u, Vector2(50 - face_w * 36, 36) * u]), hair)
		elif hair_style == 1:
			draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 48, 36) * u, Vector2(50, 22) * u, Vector2(50 + face_w * 48, 36) * u, Vector2(50, 32) * u]), hair)
	elif head_gear == 1:
		_ellipse(50 * u, 34 * u, (face_w * 50.0 + 2.5) * u, 15 * u, c1)
		draw_rect(Rect2((50 - face_w * 50.0 - 2.5) * u, 33 * u, (face_w * 100.0 + 5.0) * u, 4.5 * u), c1)
		draw_colored_polygon(PackedVector2Array([Vector2(50 - face_w * 52, 36) * u, Vector2(50 + face_w * 60, 36) * u, Vector2(50 + face_w * 70, 41) * u, Vector2(50 - face_w * 30, 41) * u]), c2)     # peak
		draw_circle(Vector2(50 * u, 21 * u), 2.4 * u, c2)
	else:
		_ellipse(50 * u, 35 * u, (face_w * 50.0 + 3.5) * u, 17 * u, c1)
		draw_rect(Rect2((50 - face_w * 50.0 - 3.5) * u, 34 * u, (face_w * 100.0 + 7.0) * u, 5.0 * u), c1)
		draw_rect(Rect2(47 * u, 19 * u, 6 * u, 15 * u), c2)                        # helmet stripe
		var gc := Color(0.86, 0.88, 0.9, 0.62)
		for gy in [53.0, 58.0, 63.0]:                                              # face guard: bars across the chin and mouth, eyes stay clear
			draw_line(Vector2((50 - face_w * 38) * u, gy * u), Vector2((50 + face_w * 38) * u, gy * u), gc, maxf(1.0, 1.0 * u))
		for gx in [-0.22, 0.0, 0.22]:
			draw_line(Vector2((50 + gx * face_w * 100.0) * u, 51 * u), Vector2((50 + gx * face_w * 80.0) * u, 64 * u), gc, maxf(1.0, 1.0 * u))
	# face
	var ey := 45.0
	var ex := face_w * 20.0
	_ellipse((50 - ex) * u, ey * u, 2.5 * u, 2.9 * u, Color("17110E"), 12)
	_ellipse((50 + ex) * u, ey * u, 2.5 * u, 2.9 * u, Color("17110E"), 12)
	draw_line(Vector2((50 - ex - 4) * u, (ey - 6.0 - brow * 100.0) * u), Vector2((50 - ex + 4) * u, (ey - 7.0) * u), Color(hair, 0.9), maxf(1.0, 1.6 * u))
	draw_line(Vector2((50 + ex - 4) * u, (ey - 7.0) * u), Vector2((50 + ex + 4) * u, (ey - 6.0 - brow * 100.0) * u), Color(hair, 0.9), maxf(1.0, 1.6 * u))
	draw_line(Vector2(50 * u, 47 * u), Vector2(48.6 * u, 54 * u), skin.darkened(0.22), maxf(1.0, 1.3 * u))
	draw_line(Vector2(45 * u, 58.5 * u), Vector2(55 * u, 58.5 * u), skin.darkened(0.42), maxf(1.0, 1.4 * u))
	if ring.a > 0.0:
		draw_arc(Vector2(50 * u, 50 * u), 49 * u, 0, TAU, 48, ring, maxf(2.0, 2.2 * u), true)
