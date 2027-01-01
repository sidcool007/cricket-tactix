class_name Floodlit
extends Control
## The house backdrop: a cricket ground at night. The static art (FloodlitArt) is drawn ONCE into a texture and shown as one textured rectangle, so a
## full-screen backdrop costs one cheap draw per frame instead of several large blended layers (measured: the layered version made the software-rendered
## UI bots far slower). `scene` is "menu" (ground in perspective, a ball bowled toward the camera on a loop, drawn live on top) or "soft" (sky, towers, crowd).
## Decorative; never affects play.

var scene := "menu"
var _vp: SubViewport
var _art: FloodlitArt
var _tex: TextureRect
var _ball: Control = null
var _baked_size := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = false
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_art = FloodlitArt.new()
	_art.scene = scene
	_vp.add_child(_art)
	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.texture = _vp.get_texture()
	add_child(_tex)
	if scene == "menu":
		_ball = FloodlitBall.new()
		_ball.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_ball)
	resized.connect(_bake)
	_bake()

func _bake() -> void:
	if size.x < 8.0 or size.y < 8.0 or size == _baked_size:
		return
	_baked_size = size
	_vp.size = Vector2i(int(size.x), int(size.y))
	_art.size = size
	_art.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## The moving ball and its trail, the only thing drawn every frame on the menu.
class FloodlitBall extends Control:
	var _t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		_t = fmod(_t + d / 2.8, 1.0)
		queue_redraw()
	func _draw() -> void:
		var g := FloodlitArt.geom(size)
		var cx2: float = g.cx
		var py0: float = g.py0
		var py1: float = g.py1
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
