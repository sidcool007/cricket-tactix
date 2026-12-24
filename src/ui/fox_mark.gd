class_name FoxMark
extends Control
## The studio's fox head, drawn from primitives (no image files). `outline` (0..1) traces a glowing outline around
## the head, `fill` (0..1) fades the colours in. 200 x 190 design units, scaled to fit the control and centred.

const HEAD := [Vector2(18, 0), Vector2(68, 48), Vector2(132, 48), Vector2(182, 0), Vector2(200, 92), Vector2(100, 186), Vector2(0, 92)]
const MUZZLE := [Vector2(26, 98), Vector2(100, 136), Vector2(174, 98), Vector2(100, 186)]
const EAR_L := [Vector2(30, 16), Vector2(60, 46), Vector2(26, 62)]
const EAR_R := [Vector2(170, 16), Vector2(140, 46), Vector2(174, 62)]
const ORANGE := Color("f2711c")
const GLOW := Color("ffa63a")
const CREAM := Color("fbeed3")
const DARK := Color("1b1630")

var outline := 0.0:
	set(v):
		outline = v
		queue_redraw()
var fill := 0.0:
	set(v):
		fill = v
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x / 200.0, size.y / 190.0)
	var o := Vector2((size.x - 200.0 * s) / 2.0, 0.0)  # centred; never taller than its box, so labels below cannot be overlapped
	if fill > 0.0:
		_poly(HEAD, o, s, Color(ORANGE, fill))
		_poly(MUZZLE, o, s, Color(CREAM, fill))
		_poly(EAR_L, o, s, Color(DARK, fill * 0.85))
		_poly(EAR_R, o, s, Color(DARK, fill * 0.85))
		for cx in [66.0, 134.0]:
			var c := o + Vector2(cx, 98) * s
			draw_circle(c, 26 * s, Color(1, 1, 1, 0.22 * fill))
			draw_arc(c, 26 * s, 0, TAU, 40, Color(DARK, fill), 7.0 * s, true)
			draw_arc(c + Vector2(0, 6) * s, 11 * s, PI * 1.12, PI * 1.88, 12, Color(DARK, fill), 5.0 * s, true)  # happy eye
		draw_line(o + Vector2(92, 96) * s, o + Vector2(108, 96) * s, Color(DARK, fill), 6.0 * s, true)  # bridge
		draw_circle(o + Vector2(100, 168) * s, 8.0 * s, Color(DARK, fill))
	if outline > 0.0:
		_trace(o, s)


func _poly(pts: Array, o: Vector2, s: float, col: Color) -> void:
	var p := PackedVector2Array()
	for v in pts:
		p.append(o + (v as Vector2) * s)
	draw_colored_polygon(p, col)


## Glowing outline drawn along the perimeter up to `outline` of its length, with a bright spark at the leading edge.
func _trace(o: Vector2, s: float) -> void:
	var pts: Array = HEAD.duplicate()
	pts.append(HEAD[0])
	var total := 0.0
	for i in pts.size() - 1:
		total += (pts[i] as Vector2).distance_to(pts[i + 1])
	var left := total * outline
	var tip := o + (pts[0] as Vector2) * s
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := a.distance_to(b)
		var t := 1.0 if left >= d else maxf(left / d, 0.0)
		var e := a.lerp(b, t)
		for pass_i in 3:
			var w: float = [16.0, 9.0, 4.0][pass_i]
			var al: float = [0.10, 0.22, 1.0][pass_i]
			draw_line(o + a * s, o + e * s, Color(GLOW, al * (1.0 - fill * 0.55)), w * s * 0.6, true)
		tip = o + e * s
		left -= d
		if left <= 0.0:
			break
	if outline < 1.0:
		draw_circle(tip, 7.0 * s, Color(1, 0.95, 0.8, 0.95))
		draw_circle(tip, 16.0 * s, Color(GLOW, 0.25))
