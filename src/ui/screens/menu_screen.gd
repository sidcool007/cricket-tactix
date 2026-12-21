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
	var root := UI.margin(UI.hbox([], 24), 40, 28, 40, 28)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var cols: HBoxContainer = root.get_child(0)
	# left column: identity + actions
	var left := UI.vbox([], 14)
	left.custom_minimum_size = Vector2(440, 0)
	var logo := SplashLogo.new()
	logo.custom_minimum_size = Vector2(440, 150)
	left.add_child(logo)
	left.add_child(UI.spacer())
	var play := GButton.make("PLAY", "primary", 40)
	play.custom_minimum_size = Vector2(0, 86)
	play.pressed.connect(func(): Game.go("modes"))
	left.add_child(play)
	if Game.has_saved_match():
		var sm := Game.saved_match_summary()
		var cont := GButton.make("CONTINUE MATCH", "secondary", 28)
		cont.custom_minimum_size = Vector2(0, 70)
		cont.pressed.connect(_continue)
		left.add_child(cont)
		left.add_child(UI.label("%s  ·  %s" % [sm.get("teams", ""), sm.get("line", "")], 19, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var nav := UI.hbox([], 8)
	for it in [["Teams", "teams"], ["Stats", "stats"], ["Settings", "settings"]]:
		var b := GButton.make(it[0], "tab", 21)
		b.custom_minimum_size = Vector2(0, 52)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): Game.go(it[1]))
		nav.add_child(b)
	left.add_child(nav)
	cols.add_child(left)
	cols.add_child(UI.spacer())
	# right: profile chip
	var right := UI.vbox([], 10)
	right.custom_minimum_size = Vector2(300, 0)
	var st: Dictionary = Game.profile.stats
	var chip := UI.panel(UI.vbox([
		UI.label("YOUR CAPTAINCY", 17, Tok.GOLD, "bold"),
		UI.hbox([_stat("%d" % st.matches, "MATCHES"), _stat("%d" % st.wins, "WINS"), _stat("%d" % Game.total_stars(), "STARS")], 18),
	], 6), Color(Tok.SURFACE, 0.88), 16)
	right.add_child(chip)
	right.add_child(UI.spacer())
	var quick := GButton.make("Quick Match", "secondary", 24)
	quick.pressed.connect(func(): Game.go("setup", {"mode": "quick"}))
	right.add_child(quick)
	var tour := GButton.make("Tactix Cup", "secondary", 24)
	tour.pressed.connect(func(): Game.go("tournament"))
	right.add_child(tour)
	var ch := GButton.make("Challenges", "secondary", 24)
	ch.pressed.connect(func(): Game.go("challenges"))
	right.add_child(ch)
	cols.add_child(right)
	UI.appear(left)
	UI.appear(right, Vector2(24, 0))

func _stat(v: String, k: String) -> Control:
	return UI.vbox([UI.label(v, 40, Tok.TEXT, "display"), UI.label(k, 14, Tok.TEXT_2, "bold")], -2)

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
		draw_string(f, Vector2(0, 66), "CRICKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Tok.TEXT)
		draw_string(f, Vector2(52, 134), "TACTIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 80, Tok.GOLD)
