extends Control

var _fill: ColorRect
var _status: Label

func _ready() -> void:
	var art := Backdrop.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var col := UI.vbox([], 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var logo := TextureRect.new()
	logo.texture = load("res://assets/brand/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(600, 520)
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

