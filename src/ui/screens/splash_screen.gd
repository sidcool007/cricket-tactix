extends Control
## The game's title card while the sounds are built. It stands on the same floodlit ground as the menu (the ball bowls down the pitch), so when loading ends the
## menu appears as a continuation of this screen, not a cut to something else. Decorative; never touches the match.

var _fill: ColorRect
var _status: Label

func _ready() -> void:
	var art := Floodlit.new()
	art.scene = "menu"
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	var col := UI.vbox([], 6)
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.set_anchors_preset(Control.PRESET_TOP_WIDE)
	col.offset_top = 40
	var logo := TextureRect.new()
	logo.texture = load("res://assets/brand/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 340)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var tag := UI.label("THE CRICKET STRATEGY SIMULATION", 22, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(tag)
	add_child(col)
	var bw := 380.0
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.14)
	bar.size = Vector2(bw, 8)
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position = Vector2(-bw * 0.5, -150)
	add_child(bar)
	_fill = ColorRect.new()
	_fill.color = Tok.GOLD
	_fill.size = Vector2(2, 8)
	bar.add_child(_fill)
	_status = UI.label("Preparing the ground...", 20, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status.size = Vector2(bw, 30)
	_status.position = Vector2(-bw * 0.5, -130)
	add_child(_status)
	var credit := UI.label(Brand.STUDIO, 16, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	credit.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	credit.size = Vector2(bw, 26)
	credit.position = Vector2(-bw * 0.5, -70)
	add_child(credit)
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
