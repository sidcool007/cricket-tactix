extends Control

func _ready() -> void:
	var recovered: Dictionary = Game.recover_finished_match()
	if not recovered.is_empty():
		# the app was closed right as the last ball was bowled: record that match and show its result
		Game.notify("Your last match had finished. Here is its result.", "info")
		Game.go.call_deferred("result", recovered, false)
		return
	Game.leave_career()                  # the menu always shows the base world
	Sfx.music_menu()
	var hero := Floodlit.new()
	hero.scene = "menu"
	hero.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(hero)
	var col := UI.vbox([], 12)
	var root := UI.margin(col, 28, 40, 28, 36)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# top: logo
	var logo := TextureRect.new()
	logo.texture = load("res://assets/brand/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 196)
	col.add_child(logo)
	col.add_child(UI.spacer())
	Game.check_save_health()
	if Game.profile_damaged:
		Game.profile_damaged = false
		Game.notify("Your career data could not be read (the file was damaged), so it was set aside and a new career was started.", "error")
	if Game.cup_dropped:
		Game.cup_dropped = false
		Game.notify("Your Tactix Cup data could not be read, so the cup was reset. Your stats and progress are kept.", "error")
	# hero action: continue a saved match, otherwise start one
	if Game.has_saved_match():
		var sm := Game.saved_match_summary()
		var cont := GButton.make("CONTINUE MATCH", "primary", 36)
		cont.custom_minimum_size = Vector2(0, 100)
		cont.glyph = "play"
		cont.pressed.connect(_continue)
		col.add_child(cont)
		var cl := UI.label("%s  ·  %s" % [sm.get("teams", ""), sm.get("line", "")], 17, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		cl.clip_text = true
		col.add_child(cl)
	else:
		var play := GButton.make("PLAY", "primary", 44)
		play.custom_minimum_size = Vector2(0, 100)
		play.glyph = "play"
		play.pressed.connect(func(): Game.go("modes"))
		col.add_child(play)
	# a Cup in progress and the career are one tap away from the menu; everything else about modes lives behind PLAY
	var modes_row := UI.hbox([], 10)
	var tour: Dictionary = Game.profile.tournament
	if not tour.is_empty() and tour.stage != "done":
		var where: String = ("Round %d of 7" % (int(tour.round) + 1)) if tour.stage == "league" else ("Semi-finals" if tour.stage == "semi" else "The Final")
		var cup := GButton.make("TACTIX CUP\n%s" % where.to_upper(), "secondary", 20)
		cup.custom_minimum_size = Vector2(0, 84)
		cup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cup.glyph = "trophy"
		cup.pressed.connect(func(): Game.go("tournament"))
		modes_row.add_child(cup)
	if not Game.career.is_empty():
		var cr: Dictionary = Game.career
		var ph := "RETIRED" if cr.phase == "retired" else ("OFF-SEASON" if cr.phase == "offseason" else "SEASON %d" % int(cr.season))
		var cb := GButton.make("CAREER\n%s  ·  %s" % [String(Career.LEVELS[int(cr.level)].short), ph], "secondary", 20)
		cb.custom_minimum_size = Vector2(0, 84)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.glyph = "stats"
		cb.pressed.connect(func(): Game.go("career"))
		modes_row.add_child(cb)
	if modes_row.get_child_count() > 0:
		col.add_child(modes_row)
	else:
		modes_row.free()                    # nothing to show: never leave a detached container behind
	var dock := UI.hbox([], 8)
	var items := [["TEAMS", "teams", "teams"], ["STATS", "stats", "stats"], ["HOW TO", "target", "help"], ["SETTINGS", "gear", "settings"]]
	for it in items:
		var db := GButton.make(it[0], "ghost", 17)
		db.custom_minimum_size = Vector2(0, 76)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.glyph = it[1]
		var scr: String = it[2]
		if scr == "help":
			db.pressed.connect(func(): HowTo.open(self))
		else:
			db.pressed.connect(func(): Game.go(scr, {}))
		dock.add_child(db)
	col.add_child(dock)
	col.add_child(_captain_card())
	col.add_child(_daily_card())
	var foot := UI.hbox([UI.label(Brand.STUDIO, 16, Tok.TEXT_2, "bold"), UI.spacer(), UI.label("v" + Brand.version(), 16, Tok.TEXT_2, "bold")], 8)
	col.add_child(foot)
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

func _captain_card() -> Control:
	var st: Dictionary = Game.profile.stats
	var lv: Dictionary = Game.level_info()
	var badge := LevelBadge.new()
	badge.level = lv.level
	badge.custom_minimum_size = Vector2(84, 84)
	var bar := XpBar.new()
	bar.frac = float(lv.xp) / float(lv.need)
	bar.custom_minimum_size = Vector2(0, 12)
	var rec := "%d matches  ·  %d wins  ·  %d stars" % [st.matches, st.wins, Game.total_stars()]
	var mid := UI.vbox([UI.label(String(lv.title).to_upper(), 26, Tok.GOLD_LIGHT, "display"), bar,
		UI.label("%d / %d XP to level %d  ·  %s" % [lv.xp, lv.need, lv.level + 1, rec], 15, Tok.TEXT_2, "bold")], 4)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.panel(UI.hbox([badge, mid], 14), Color(Tok.BG_DEEP, 0.62), 14, 10, Color(Tok.GOLD_DARK, 0.6))

class LevelBadge extends Control:
	var level := 1
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 40, Color(Tok.GOLD, 0.2))
		draw_arc(c, 38, 0, TAU, 48, Tok.GOLD, 4.0, true)
		draw_string(Tok.font("bold"), Vector2(0, c.y - 8), "LV", HORIZONTAL_ALIGNMENT_CENTER, size.x, UI.MIN_FONT, Tok.GOLD_LIGHT)
		draw_string(Tok.font("display"), Vector2(0, c.y + 28), str(level), HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Tok.TEXT)

class XpBar extends Control:
	var frac := 0.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), Tok.GOLD)


func _continue() -> void:
	if Game.load_match():
		Game.clear_stack()
		Game.go("match", {"resume": true}, false)
	else:
		Game.notify("The saved match could not be restored.", "error")
