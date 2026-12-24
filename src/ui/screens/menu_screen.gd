extends Control

func _ready() -> void:
	Sfx.music_menu()
	var hero := MenuHero.new()
	hero.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hero)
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
		# gold slab behind the second word, cut on the diagonal like a broadcast lower-third
		draw_colored_polygon(PackedVector2Array([Vector2(0, 96), Vector2(430, 96), Vector2(402, 172), Vector2(0, 172)]), Tok.GOLD)
		draw_string(f, Vector2(0, 84), "CRICKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Tok.TEXT)
		draw_string(f, Vector2(14, 160), "TACTIX", HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color("10161C"))
		draw_string(Tok.font("bold"), Vector2(440, 150), "T20", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Tok.GOLD)

## Flat top-down illustration: an angled pitch with creases and stumps running across the screen, a red ball on a dotted arc.
class MenuHero extends Control:
	var t := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		t = fmod(t + d / 4.0, 1.0)
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), Color("0A1016"))
		# outfield disc cropped off the right edge, mowing stripes as flat rings
		var c := Vector2(w * 0.96, h * 0.44)
		var rr := h * 0.40
		for i in 7:
			draw_circle(c, rr * (1.0 - i / 7.0), Color("143626") if i % 2 == 0 else Color("113021"))
		draw_arc(c, rr, 0, TAU, 96, Color(1, 1, 1, 0.22), 3.0, true)
		draw_arc(c, rr * 0.55, 0, TAU, 80, Color(1, 1, 1, 0.12), 2.0, true)
		# pitch strip, angled
		var ang := -0.5
		var dir := Vector2(cos(ang), sin(ang))
		var nrm := Vector2(-dir.y, dir.x)
		var pc := Vector2(w * 0.50, h * 0.47)
		var half_l := h * 0.22
		var half_w := 34.0
		var q := PackedVector2Array([pc - dir * half_l - nrm * half_w, pc + dir * half_l - nrm * half_w, pc + dir * half_l + nrm * half_w, pc - dir * half_l + nrm * half_w])
		draw_colored_polygon(q, Color("B8996A"))
		for end in [-1.0, 1.0]:
			var e: Vector2 = pc + dir * half_l * end * 0.86
			draw_line(e - nrm * (half_w + 14), e + nrm * (half_w + 14), Color(1, 1, 1, 0.9), 3.0)
			for k in 3:
				var sp: Vector2 = pc + dir * half_l * end * 0.97 + nrm * (k - 1) * 8.0
				draw_circle(sp, 3.5, Color("F2E7CF"))
		# bowled ball: dotted arc then a bright ball
		var a := pc - dir * half_l * 0.9
		var b := pc + dir * half_l * 0.9
		for i in 18:
			var u := i / 17.0
			var p := a.lerp(b, u) + nrm * sin(u * PI) * -46.0
			draw_circle(p, 2.2, Color(1, 1, 1, 0.28))
		var bu := t
		var bp := a.lerp(b, bu) + nrm * sin(bu * PI) * -46.0
		draw_circle(bp, 11.0, Color("D6372C"))
		draw_arc(bp, 6.0, 0.3, 2.5, 8, Color(1, 1, 1, 0.85), 2.0, true)
		# darkening toward the text column
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.75, 0), Vector2(w * 0.75, h), Vector2(0, h)]), PackedColorArray([Color(0.04, 0.06, 0.09, 0.92), Color(0.04, 0.06, 0.09, 0.0), Color(0.04, 0.06, 0.09, 0.0), Color(0.04, 0.06, 0.09, 0.92)]))
