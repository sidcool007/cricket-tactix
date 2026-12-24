class_name Confetti
extends Control
## One-shot celebratory burst (gold, green, white). Purely decorative; frees itself.

var parts: Array = []
var t := 0.0
var life := 3.2

static func burst(host: Control, origin: Vector2, count: int = 90, behind: bool = false) -> void:
	var c := Confetti.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(c)
	if behind:
		host.move_child(c, 0)      # under the content: confetti never covers text or controls
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cols := [Tok.GOLD, Tok.GOLD_LIGHT, Tok.GREEN_LIGHT, Color.WHITE, Tok.BLUE]
	for i in count:
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		var sp := rng.randf_range(260.0, 760.0)
		c.parts.append({"p": origin, "v": Vector2(cos(a), sin(a)) * sp, "r": rng.randf() * TAU, "w": rng.randf_range(-9.0, 9.0),
			"c": cols[rng.randi() % cols.size()], "s": rng.randf_range(7.0, 14.0)})

func _process(d: float) -> void:
	t += d
	for q in parts:
		q.v.y += 900.0 * d
		q.v.x *= 1.0 - 0.8 * d
		q.p += q.v * d
		q.r += q.w * d
	if t > life:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var fade := clampf((life - t) / 0.8, 0.0, 1.0)
	for q in parts:
		draw_set_transform(q.p, q.r, Vector2(1.0, absf(sin(q.r * 1.7)) * 0.9 + 0.15))
		draw_rect(Rect2(-q.s * 0.5, -q.s * 0.3, q.s, q.s * 0.6), Color(q.c, fade))
