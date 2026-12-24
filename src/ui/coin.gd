class_name Coin
extends Control
## Toss coin, drawn in code. flip(heads) plays a spin-and-bounce that lands on the result already decided by the engine;
## the animation never decides anything.

signal landed

var heads := true
var _spin := 0.0       # radians; face shown depends on cos()
var _lift := 0.0       # 0..1 height above the ground
var _rest := true

static func make(px: int = 150) -> Coin:
	var c := Coin.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func flip(result_heads: bool, secs: float = 1.25) -> void:
	_rest = false
	# whole number of half-turns so it lands flat on the requested face
	var turns := 6 if result_heads else 7
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): _spin = v; queue_redraw(), 0.0, PI * turns, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var up := create_tween()
	up.tween_method(func(v: float): _lift = v; queue_redraw(), 0.0, 1.0, secs * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	up.tween_method(func(v: float): _lift = v; queue_redraw(), 1.0, 0.0, secs * 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	_spin = PI * turns
	_lift = 0.0
	_rest = true
	heads = result_heads
	queue_redraw()
	landed.emit()

func _draw() -> void:
	var r := minf(size.x, size.y) * 0.34
	var c := Vector2(size.x * 0.5, size.y * 0.62 - _lift * size.y * 0.38)
	# shadow shrinks as the coin rises
	var sh := 1.0 - _lift * 0.5
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.9), 0.0, Vector2(sh, 0.28 * sh))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.35))
	var k := cos(_spin)
	var face_heads := k >= 0.0   # in flight: front face is heads, back is tails
	if _rest:
		k = 1.0
		face_heads = heads
	var sx := maxf(absf(k), 0.06)
	draw_set_transform(c, 0.0, Vector2(sx, 1.0))
	draw_circle(Vector2.ZERO, r, Tok.GOLD_DARK)
	draw_circle(Vector2.ZERO, r * 0.93, Tok.GOLD)
	draw_arc(Vector2.ZERO, r * 0.78, 0.0, TAU, 48, Tok.GOLD_DARK, 3.0, true)
	var f := Tok.font("display")
	var txt := "H" if face_heads else "T"
	var fs := int(r * 1.1)
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	draw_string(f, Vector2(-w * 0.5, fs * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("3A2A06"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
