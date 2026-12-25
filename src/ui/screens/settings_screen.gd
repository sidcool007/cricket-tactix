extends Control

var _knob: ImageTexture
var _sliders: Array = []   # [HSlider, value Label, name Label]
var _mute_note: Label

func _apply_mute() -> void:
	## Mute never touches the stored levels: sliders stay at their values but are visibly inactive.
	var muted: bool = bool(Game.setting("mute"))
	for e in _sliders:
		e[0].editable = not muted
		e[0].modulate.a = 0.4 if muted else 1.0
		e[1].modulate.a = 0.4 if muted else 1.0
		e[2].modulate.a = 0.4 if muted else 1.0
	_mute_note.visible = muted

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "Settings", true, 2)
	_knob = _make_knob()
	var cols := UI.vbox([], 14)
	f.body.add_child(UI.scroll(cols))
	var st: Dictionary = Game.profile.settings
	# audio + gameplay
	var left := UI.vbox([UI.label("AUDIO", 17, Tok.GOLD, "bold")], 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lp := UI.panel(left, Color(Tok.SURFACE, 0.95), 16)
	cols.add_child(lp)
	_mute_note = UI.label("Sound is muted. Your volume levels are kept.", 16, Tok.WARN, "bold")
	left.add_child(_mute_note)
	left.add_child(_slider("Master volume", "master"))
	left.add_child(_slider("Music", "music"))
	left.add_child(_slider("Effects", "sfx"))
	left.add_child(_slider("Crowd ambience", "crowd"))
	left.add_child(_toggle("Mute all sound", "mute"))
	left.add_child(_toggle("Vibration on boundaries and wickets", "vibrate"))
	_apply_mute()
	var right := UI.vbox([UI.label("GAMEPLAY", 17, Tok.GOLD, "bold")], 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rp := UI.panel(right, Color(Tok.SURFACE, 0.95), 16)
	cols.add_child(rp)
	right.add_child(_toggle("Coach hints (Rookie and Pro only; Veteran and Legend never show them)", "hints"))
	right.add_child(_toggle("Calm effects (no screen shake, softer flashes)", "calm"))
	right.add_child(UI.label("Animation speed", 20, Tok.TEXT, "bold"))
	var hb := UI.hbox([], 8)
	var btns: Array = []
	for i in 3:
		var b := GButton.make(["SKIP", "NORMAL", "FAST"][i], "tab", 20)
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = int(st.anim) == i
		var ii: int = i
		b.pressed.connect(func():
			Game.set_setting("anim", ii)
			for k in btns: k[1].selected = k[0] == ii)
		hb.add_child(b)
		btns.append([i, b])
	right.add_child(hb)
	right.add_child(UI.label("Animations only show what the engine already decided. Skipping never changes a result.", 16, Tok.TEXT_2, "body"))
	(right.get_child(right.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var how := GButton.make("HOW TO PLAY", "secondary", 20)
	how.custom_minimum_size = Vector2(0, UI.TOUCH)
	how.pressed.connect(func(): HowTo.open(self))
	right.add_child(how)
	var cr := GButton.make("ABOUT, CREDITS AND PRIVACY", "secondary", 20)
	cr.custom_minimum_size = Vector2(0, UI.TOUCH)
	cr.pressed.connect(func(): Game.go("credits"))
	right.add_child(cr)
	var reset := GButton.make("RESET CAREER DATA", "danger", 20)
	reset.custom_minimum_size = Vector2(0, UI.TOUCH)
	reset.pressed.connect(_confirm_reset)
	right.add_child(reset)

func _make_knob() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length()
			var a := clampf(15.0 - d, 0.0, 1.0)
			var c := Tok.GOLD if d < 12.0 else Tok.GOLD_DARK
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)

func _slider(label: String, key: String) -> Control:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Game.setting(key))
	s.custom_minimum_size = Vector2(200, UI.TOUCH)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_theme_stylebox_override("slider", Tok.box(Tok.DIVIDER, 4, Color(0, 0, 0, 0), 0, 0, 3))
	var track := Tok.box(Tok.GOLD_DARK, 4, Color(0, 0, 0, 0), 0, 0, 3)
	s.add_theme_stylebox_override("grabber_area", track)
	s.add_theme_stylebox_override("grabber_area_highlight", track)
	s.add_theme_icon_override("grabber", _knob)
	s.add_theme_icon_override("grabber_highlight", _knob)
	s.add_theme_icon_override("grabber_disabled", _knob)
	var val := UI.label("%d%%" % int(s.value * 100), 18, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(54, 0)
	s.value_changed.connect(func(v: float):
		Game.set_setting(key, v)
		Sfx.apply(Game.profile.settings)
		val.text = "%d%%" % int(v * 100))
	s.drag_ended.connect(func(_c): Sfx.play("click", 0.8))
	var l := UI.label(label, 20, Tok.TEXT, "bold")
	l.custom_minimum_size = Vector2(200, 0)
	_sliders.append([s, val, l])
	return UI.hbox([l, s, val], 10)

func _toggle(label: String, key: String) -> Control:
	var b := GButton.make("", "tab", 19)
	b.custom_minimum_size = Vector2(96, UI.TOUCH)
	var upd := func() -> void:
		var on: bool = bool(Game.setting(key))
		b.text = "ON" if on else "OFF"
		b.selected = on
	upd.call()
	b.pressed.connect(func():
		Game.set_setting(key, not bool(Game.setting(key)))
		Sfx.apply(Game.profile.settings)
		upd.call()
		if key == "mute":
			_apply_mute())
	var l := UI.label(label, 20, Tok.TEXT, "bold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	return UI.hbox([l, b], 10)

func _confirm_reset() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var d := ColorRect.new()
	d.color = Color(0, 0, 0, 0.75)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(d)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tok.box(Tok.SURFACE, 16, Tok.DANGER, 2, 20, 20))
	cc.add_child(p)
	var q := UI.label("Erase stats, stars, achievements, history and the cup?", 24, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q.custom_minimum_size = Vector2(460, 0)
	var v := UI.vbox([q,
		UI.label("This cannot be undone. Settings are kept.", 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)], 14)
	var hb := UI.hbox([], 10)
	var no := GButton.make("CANCEL", "secondary", 22)
	no.custom_minimum_size = Vector2(220, UI.TOUCH)
	no.pressed.connect(func(): layer.queue_free())
	var yes := GButton.make("ERASE", "danger", 22)
	yes.custom_minimum_size = Vector2(220, UI.TOUCH)
	yes.pressed.connect(func():
		var keep: Dictionary = Game.profile.settings
		Game.profile = Game._default_profile()
		Game.profile.settings = keep
		Game.discard_match()
		Game.save_profile()
		Game.notify("Career data erased.", "info")
		layer.queue_free())
	hb.add_child(no)
	hb.add_child(yes)
	v.add_child(hb)
	p.add_child(v)
	add_child(layer)
