extends Control
## Opening card: the studio fox traces in as a glowing outline, fills with colour, then
## "THE NERD FOX / GAMES STUDIO / presents". A tap skips it. Then the game splash loads.

const NAVY := Color("0b1026")
var _mark: FoxMark
var _texts: Array = []
var _done := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = NAVY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["offset_left", "offset_top"]:
		bg.set(side, -400.0)                       # reach under the safe-area margins: no stripes at the screen edges
	for side in ["offset_right", "offset_bottom"]:
		bg.set(side, 400.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var vb := UI.vbox([], 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vb)
	_mark = FoxMark.new()
	_mark.custom_minimum_size = Vector2(300, 285)
	_mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_mark)
	var name_l := UI.label(Brand.STUDIO_SHORT, 72, FoxMark.CREAM, "display", HORIZONTAL_ALIGNMENT_CENTER)
	var sub_l := UI.label("G A M E S    S T U D I O", 26, FoxMark.GLOW, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	var pres_l := UI.label("presents", 24, Color("9ea3c4"), "body", HORIZONTAL_ALIGNMENT_CENTER)
	for l in [name_l, sub_l, pres_l]:
		l.modulate.a = 0.0
		vb.add_child(l)
		_texts.append(l)
	var tw := create_tween()
	tw.tween_property(_mark, "outline", 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_mark, "fill", 1.0, 0.4)
	tw.tween_property(name_l, "modulate:a", 1.0, 0.3)
	tw.parallel().tween_property(sub_l, "modulate:a", 1.0, 0.35).set_delay(0.12)
	tw.parallel().tween_property(pres_l, "modulate:a", 1.0, 0.35).set_delay(0.3)
	tw.tween_interval(0.55)
	tw.tween_callback(_finish)

func _gui_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		_finish()

func _finish() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	Game.go("splash", {}, false)
