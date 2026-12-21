extends Control

var _fill: ColorRect
var _status: Label

func _ready() -> void:
	var art := StadiumArt.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var col := UI.vbox([], 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := Logo.new()
	logo.custom_minimum_size = Vector2(620, 210)
	col.add_child(logo)
	col.add_child(UI.label("THE CRICKET STRATEGY SIMULATION", 22, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(col)
	add_child(cc)
	var bw := 380.0
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.12)
	bar.size = Vector2(bw, 8)
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-bw * 0.5, -90)
	add_child(bar)
	_fill = ColorRect.new()
	_fill.color = Tok.GOLD
	_fill.size = Vector2(2, 8)
	bar.add_child(_fill)
	_status = UI.label("Preparing the ground...", 20, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status.size = Vector2(bw, 30)
	_status.position = Vector2(-bw * 0.5, -70)
	add_child(_status)
	_load()

func _load() -> void:
	var t0 := Time.get_ticks_msec()
	var tw := create_tween()
	tw.tween_method(func(v): _fill.size.x = 380.0 * v, 0.0, 0.8, 1.2)
	await Sfx.build_all()
	_status.text = "Ready"
	var tw2 := create_tween()
	tw2.tween_property(_fill, "size:x", 380.0, 0.2)
	await get_tree().create_timer(maxf(0.05, 1.0 - (Time.get_ticks_msec() - t0) / 1000.0)).timeout
	Game.go("menu", {}, false)

class Logo extends Control:
	func _draw() -> void:
		var f := Tok.font("display")
		var w := size.x
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2(w * 0.05 + 40, 0)))
		draw_string(f, Vector2(0, 100), "CRICKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 100, Tok.TEXT)
		draw_string(f, Vector2(70, 196), "TACTIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 112, Tok.GOLD)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_arc(Vector2(w * 0.78, 120), 90, 3.6, 5.6, 24, Color(Tok.GOLD, 0.6), 5.0, true)
		draw_circle(Vector2(w * 0.9, 44), 17, Color("D32F2F"))
		draw_arc(Vector2(w * 0.9, 44), 12, 0.5, 2.6, 10, Color(1, 1, 1, 0.8), 1.5, true)
