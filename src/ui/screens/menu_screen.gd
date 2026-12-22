extends Control

func _ready() -> void:
	var art := StadiumArt.new()
	art.seed_v = 5
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.07, 0.1, 0.35)
	add_child(shade)
	var col := UI.vbox([], 12)
	var root := UI.margin(col, 28, 40, 28, 36)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# top: logo + profile chip
	var logo := SplashLogo.new()
	logo.custom_minimum_size = Vector2(440, 170)
	col.add_child(logo)
	var st: Dictionary = Game.profile.stats
	var chip := UI.panel(UI.hbox([
		UI.label("YOUR CAPTAINCY", 17, Tok.GOLD, "bold"), UI.spacer(),
		_stat("%d" % st.matches, "MATCHES"), _stat("%d" % st.wins, "WINS"), _stat("%d" % Game.total_stars(), "STARS")], 22),
		Color(Tok.SURFACE, 0.88), 14)
	col.add_child(chip)
	col.add_child(UI.spacer())
	var play := GButton.make("PLAY", "primary", 44)
	play.custom_minimum_size = Vector2(0, 104)
	play.pressed.connect(func(): Game.go("modes"))
	col.add_child(play)
	if Game.has_saved_match():
		var sm := Game.saved_match_summary()
		var cont := GButton.make("CONTINUE MATCH", "secondary", 28)
		cont.custom_minimum_size = Vector2(0, 76)
		cont.pressed.connect(_continue)
		col.add_child(cont)
		var cl := UI.label("%s  ·  %s" % [sm.get("teams", ""), sm.get("line", "")], 18, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		cl.clip_text = true
		col.add_child(cl)
	var modes := UI.hbox([], 10)
	for it in [["Quick Match", "setup"], ["Tactix Cup", "tournament"], ["Challenges", "challenges"]]:
		var b := GButton.make(it[0], "secondary", 22)
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var scr: String = it[1]
		b.pressed.connect(func(): Game.go(scr, {"mode": "quick"} if scr == "setup" else {}))
		modes.add_child(b)
	col.add_child(modes)
	var nav := UI.hbox([], 10)
	for it in [["Teams", "teams"], ["Stats", "stats"], ["Settings", "settings"]]:
		var b2 := GButton.make(it[0], "tab", 21)
		b2.custom_minimum_size = Vector2(0, 60)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.pressed.connect(func(): Game.go(it[1]))
		nav.add_child(b2)
	col.add_child(nav)
	UI.appear(col)

func _stat(v: String, k: String) -> Control:
	return UI.vbox([UI.label(v, 34, Tok.TEXT, "display"), UI.label(k, 14, Tok.TEXT_2, "bold")], -2)

func _continue() -> void:
	if Game.load_match():
		Game.clear_stack()
		Game.go("match", {"resume": true}, false)
	else:
		Game.notify("The saved match could not be restored.", "error")

class SplashLogo extends Control:
	func _draw() -> void:
		var f := Tok.font("display")
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2(26, 0)))
		draw_string(f, Vector2(0, 84), "CRICKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Tok.TEXT)
		draw_string(f, Vector2(70, 168), "TACTIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 104, Tok.GOLD)
