extends Control
## Career: Overview (level, key numbers, recent form), Records, Achievements.

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "Career", true, 7)
	var holder := UI.vbox([], 0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tabs := UI.hbox([], 8)
	var btns: Array = []
	var pages := [["OVERVIEW", _overview], ["RECORDS", _records], ["ACHIEVEMENTS", _achievements]]
	var show := func(i: int) -> void:
		for c in holder.get_children():
			c.queue_free()
		for k in btns.size():
			btns[k].selected = k == i
		var page: Control = pages[i][1].call()
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		holder.add_child(page)
	for i in pages.size():
		var b := GButton.make(pages[i][0], "tab", 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		var ii: int = i
		b.pressed.connect(func(): show.call(ii))
		tabs.add_child(b)
		btns.append(b)
	f.body.add_child(tabs)
	f.body.add_child(holder)
	show.call(0)

func _trail_picker(level: int) -> Control:
	var row := UI.hbox([], 6)
	var cur := String(Game.profile.get("trail", "gold"))
	for t in Trails.LIST:
		var open: bool = level >= int(t.lv)
		var b := GButton.make(String(t.name).to_upper() if open else "LV %d" % int(t.lv), "tab", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = open and cur == String(t.id)
		b.disabled = not open
		var id: String = t.id
		b.pressed.connect(func():
			Game.profile["trail"] = id
			Game.save_profile()
			Sfx.play("confirm")
			Haptics.play("select")
			Game.go("stats", {}, false))
		row.add_child(b)
	return UI.panel(UI.vbox([UI.label("BALL TRAIL  (unlock more by levelling up)", 16, Tok.GOLD, "bold"), row], 6), Color(Tok.SURFACE, 0.95), 12)

func _tile(v: String, k: String) -> Control:
	var p := UI.panel(UI.vbox([UI.label(v, 34, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER), UI.label(k, 16, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)], -2), Color(Tok.SURFACE, 0.95), 10)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

func _overview() -> Control:
	var st: Dictionary = Game.profile.stats
	var lv: Dictionary = Game.level_info()
	var col := UI.vbox([], 10)
	var bar := Bar.new()
	bar.frac = float(lv.xp) / float(lv.need)
	bar.custom_minimum_size = Vector2(0, 14)
	col.add_child(UI.panel(UI.vbox([UI.hbox([UI.label("LEVEL %d" % lv.level, 30, Tok.GOLD_LIGHT, "display"), UI.spacer(), UI.label(String(lv.title).to_upper(), 20, Tok.TEXT, "bold")], 8), bar,
		UI.label("%d / %d XP to next level" % [lv.xp, lv.need], 16, Tok.TEXT_2, "bold")], 6), Color(Tok.SURFACE, 0.95), 14, 12, Tok.GOLD_DARK))
	var tiles := GridContainer.new()
	tiles.columns = 4
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	var winp := "%d%%" % int(round(st.wins * 100.0 / maxi(st.matches, 1))) if st.matches > 0 else "-"
	for k in [["MATCHES", str(st.matches)], ["WINS", str(st.wins)], ["WIN RATE", winp], ["STARS", str(Game.total_stars())], ["RUNS", str(st.runs)], ["WICKETS", str(st.wickets)], ["FOURS", str(st.fours)], ["SIXES", str(st.sixes)]]:
		tiles.add_child(_tile(k[1], k[0]))
	col.add_child(tiles)
	col.add_child(_trail_picker(int(lv.level)))
	# recent form: last ten results as chips, newest first
	var chips := UI.hbox([], 6)
	var n := 0
	for h in Game.profile.history:
		if n >= 10:
			break
		n += 1
		var chip := Chip.new()
		chip.won = bool(h.won)
		chip.custom_minimum_size = Vector2(44, 44)
		chips.add_child(chip)
	if n == 0:
		chips.add_child(UI.label("No matches yet. Play one!", 20, Tok.TEXT_2, "body"))
	col.add_child(UI.panel(UI.vbox([UI.label("RECENT FORM  (newest first)", 16, Tok.GOLD, "bold"), chips], 6), Color(Tok.SURFACE, 0.95), 12))
	var hv := UI.vbox([], 6)
	var dn := ["Rookie", "Pro", "Veteran", "Legend"]
	for h in Game.profile.history:
		var tv := UI.vbox([UI.hbox([UI.label("%s v %s" % [h.a, h.b], 22, Tok.TEXT, "display"), UI.spacer(),
			UI.label(dn[clampi(int(h.diff), 0, 3)].to_upper() + "  ·  " + String(h.mode).to_upper(), 16, Tok.TEXT_2, "bold")], 8),
			UI.label("%s  |  %s  ·  %s" % [h.s0, h.s1, String(h.text).capitalize()], 16, Tok.TEXT_2, "body")], -2)
		hv.add_child(UI.panel(tv, Color(Tok.SURFACE, 0.95), 8, 8, Tok.SUCCESS if h.won else Tok.DANGER))
	var sc := UI.scroll(hv)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sc)
	return col

func _records() -> Control:
	var st: Dictionary = Game.profile.stats
	var d: Dictionary = Game.profile.daily
	var col := UI.vbox([], 10)
	var rows := [
		["HIGHEST SCORE", "%d" % st.best, String(st.best_name)],
		["BEST BOWLING", String(st.get("best_fig", "")) if String(st.get("best_fig", "")) != "" else "-", String(st.get("best_fig_name", ""))],
		["LONGEST DAILY STREAK", "%d days" % int(d.get("best", 0)), "Current: %d" % Game.daily_streak()],
		["DAILY CHALLENGES WON", "%d" % int(d.get("wins", 0)), ""],
		["TACTIX CUPS WON", "%d" % int(Game.profile.get("cups", 0)), ""],
		["CHALLENGE STARS", "%d" % Game.total_stars(), "of %d possible" % (Content.SCENARIOS.size() * 3)],
		["BOUNDARIES", "%d fours  ·  %d sixes" % [st.fours, st.sixes], ""],
		["CAPTAINCY LEVEL", "%d" % Game.level_info().level, String(Game.level_info().title)]]
	for r in rows:
		var l := UI.vbox([UI.label(r[0], 16, Tok.GOLD, "bold"), UI.label(r[1], 30, Tok.TEXT, "display")], 0)
		if r[2] != "":
			l.add_child(UI.label(r[2], 16, Tok.TEXT_2, "bold"))
		col.add_child(UI.panel(l, Color(Tok.SURFACE, 0.95), 12))
	return UI.scroll(col)

func _achievements() -> Control:
	var av := UI.vbox([], 8)
	av.add_child(UI.label("%d of %d unlocked" % [Game.profile.ach.size(), Game.ACHIEVEMENTS.size()], 18, Tok.TEXT_2, "bold"))
	for id in Game.ACHIEVEMENTS:
		var got: bool = Game.profile.ach.has(id)
		var a: Array = Game.ACHIEVEMENTS[id]
		var row := UI.panel(UI.vbox([UI.label(a[0].to_upper(), 20, Tok.GOLD_LIGHT if got else Tok.TEXT_2, "display"),
			UI.label(a[1] + ("   ·   EARNED" if got else "   ·   LOCKED"), 16, Tok.TEXT if got else Color(Tok.TEXT_2, 0.85), "body")], -2), Color(Tok.SURFACE, 0.95) if got else Color(Tok.SURFACE, 0.6), 10, 8, Tok.GOLD_DARK if got else Tok.DIVIDER)
		av.add_child(row)
	return UI.scroll(av)

class Bar extends Control:
	var frac := 0.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), Tok.GOLD)

class Chip extends Control:
	var won := false
	func _draw() -> void:
		var c: Color = Tok.SUCCESS if won else Tok.DANGER
		draw_circle(size * 0.5, 20, Color(c, 0.25))
		draw_arc(size * 0.5, 20, 0, TAU, 28, c, 3.0, true)
		draw_string(Tok.font("display"), Vector2(0, size.y * 0.5 + 9), "W" if won else "L", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, c)
