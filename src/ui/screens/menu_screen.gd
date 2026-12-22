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
	var fx := BallFx.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fx)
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
	var tag := UI.label("TACTICAL T20 CRICKET  ·  FULLY OFFLINE", 16, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_LEFT)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hb := GButton.make("HOW TO PLAY", "ghost", 16)
	hb.custom_minimum_size = Vector2(150, 44)
	hb.pressed.connect(func(): HowTo.open(self))
	col.add_child(UI.hbox([tag, hb], 8))
	col.add_child(UI.spacer())
	col.add_child(_daily_card())
	var play := GButton.make("PLAY", "primary", 44)
	play.custom_minimum_size = Vector2(0, 104)
	play.glyph = "play"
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
	for it in [["Quick Match", "setup", "bolt"], ["Tactix Cup", "tournament", "trophy"], ["Challenges", "challenges", "target"]]:
		var b := GButton.make(it[0], "secondary", 19)
		b.glyph = it[2]
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var scr: String = it[1]
		b.pressed.connect(func(): Game.go(scr, {"mode": "quick"} if scr == "setup" else {}))
		modes.add_child(b)
	col.add_child(modes)
	var nav := UI.hbox([], 10)
	for it in [["Teams", "teams", "teams"], ["Stats", "stats", "stats"], ["Settings", "settings", "gear"]]:
		var b2 := GButton.make(it[0], "tab", 20)
		b2.glyph = it[2]
		b2.custom_minimum_size = Vector2(0, 60)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.pressed.connect(func(): Game.go(it[1]))
		nav.add_child(b2)
	col.add_child(nav)
	UI.appear(col)
	if not Game.profile.settings.get("seen_help", false):
		Game.profile.settings["seen_help"] = true
		Game.save_profile()
		get_tree().create_timer(0.6).timeout.connect(func(): if is_inside_tree(): HowTo.open(self))

func _daily_card() -> Control:
	var sc: Dictionary = Game.daily_scenario()
	var done := Game.daily_done()
	var streak := Game.daily_streak()
	var title := UI.label("DAILY CHALLENGE  ·  " + String(sc.title).to_upper(), 19, Tok.GOLD if not done else Tok.SUCCESS, "bold")
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sub := UI.label("Completed. Come back tomorrow to extend your streak." if done else String(sc.desc), 16, Tok.TEXT_2, "body")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.max_lines_visible = 2
	var left := UI.vbox([title, sub], 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sv := UI.vbox([UI.label(str(streak), 38, Tok.GOLD_LIGHT if streak > 0 else Tok.TEXT_2, "display", HORIZONTAL_ALIGNMENT_CENTER), UI.label("DAY STREAK", 12, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)], -4)
	var go := GButton.make("DONE" if done else "GO", "primary" if not done else "tab", 22)
	go.custom_minimum_size = Vector2(110, 64)
	go.disabled = done
	go.pressed.connect(func(): Game.start_scenario(sc, true))
	var p := UI.panel(UI.hbox([left, sv, go], 14), Color(Tok.SURFACE, 0.9), 12, 14, Tok.GOLD_DARK if not done else Tok.DIVIDER)
	return p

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

## A ball that is bowled up the pitch and clatters away in an arc, on a loop. Purely decorative.
class BallFx extends Control:
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t = fmod(t + d / 3.6, 1.0)
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var start := Vector2(w * 0.5, h * 0.66)
		var end := Vector2(w * 0.93, h * 0.34)
		var apex := h * 0.12
		for k in 9:
			var u := clampf(t - k * 0.018, 0.0, 1.0)
			var p := start.lerp(end, u)
			p.y -= sin(u * PI) * apex * 2.0
			var rr := lerpf(15.0, 6.0, u)
			var a := (1.0 - k / 9.0) * (1.0 - u * 0.6)
			draw_circle(p, rr, Color(0.86, 0.15, 0.12, a * (0.95 if k == 0 else 0.22)))
			if k == 0:
				draw_arc(p, rr * 0.6, 0.4, 2.4, 8, Color(1, 1, 1, 0.8 * a), 1.6, true)
