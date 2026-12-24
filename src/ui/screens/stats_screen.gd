extends Control

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "Career", true, 7)
	var st: Dictionary = Game.profile.stats
	var tiles := GridContainer.new()
	tiles.columns = 4
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	var winp := "%d%%" % int(round(st.wins * 100.0 / maxi(st.matches, 1))) if st.matches > 0 else "-"
	for k in [["MATCHES", str(st.matches)], ["WINS", str(st.wins)], ["WIN RATE", winp], ["RUNS", str(st.runs)], ["WICKETS", str(st.wickets)],
			["SIXES", str(st.sixes)], ["BEST SCORE", str(st.best)], ["STARS", "%d" % Game.total_stars()]]:
		var p := UI.panel(UI.vbox([UI.label(k[1], 34, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER),
			UI.label(k[0], 16, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)], -2), Color(Tok.SURFACE, 0.95), 10)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tiles.add_child(p)
	f.body.add_child(tiles)
	var cols := UI.vbox([], 10)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(cols)
	# history
	var hv := UI.vbox([], 6)
	var hsc := UI.scroll(hv)
	var hw := UI.vbox([UI.label("RECENT MATCHES", 15, Tok.GOLD, "bold"), hsc], 6)
	hw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hw.size_flags_stretch_ratio = 0.55
	cols.add_child(hw)
	if Game.profile.history.is_empty():
		hv.add_child(UI.label("No matches yet. Play one!", 22, Tok.TEXT_2, "body"))
	var dn := ["Rookie", "Pro", "Veteran", "Legend"]
	for h in Game.profile.history:
		var col: Color = Tok.SUCCESS if h.won else Tok.DANGER
		var bar := ColorRect.new()
		bar.color = col
		bar.custom_minimum_size = Vector2(5, 0)
		var tv := UI.vbox([UI.hbox([UI.label("%s v %s" % [h.a, h.b], 22, Tok.TEXT, "display"), UI.spacer(),
			UI.label(dn[clampi(int(h.diff), 0, 3)].to_upper() + "  ·  " + String(h.mode).to_upper(), 16, Tok.TEXT_2, "bold")], 8),
			UI.label("%s  |  %s  ·  %s" % [h.s0, h.s1, String(h.text).capitalize()], 16, Tok.TEXT_2, "body")], -2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := UI.hbox([bar, tv], 10)
		hv.add_child(UI.panel(line, Color(Tok.SURFACE, 0.95), 8, 8))
	# achievements
	var av := UI.vbox([], 6)
	var asc := UI.scroll(av)
	var aw := UI.vbox([UI.label("ACHIEVEMENTS  %d / %d" % [Game.profile.ach.size(), Game.ACHIEVEMENTS.size()], 15, Tok.GOLD, "bold"), asc], 6)
	aw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	aw.size_flags_stretch_ratio = 1.45
	cols.add_child(aw)
	for id in Game.ACHIEVEMENTS:
		var got: bool = Game.profile.ach.has(id)
		var a: Array = Game.ACHIEVEMENTS[id]
		var row := UI.panel(UI.vbox([UI.label(a[0].to_upper(), 20, Tok.GOLD_LIGHT if got else Tok.TEXT_2, "display"),
			UI.label(a[1] + ("   ·   EARNED" if got else "   ·   LOCKED"), 16, Tok.TEXT if got else Color(Tok.TEXT_2, 0.85), "body")], -2), Color(Tok.SURFACE, 0.95) if got else Color(Tok.SURFACE, 0.6), 8, 8, Tok.GOLD_DARK if got else Tok.DIVIDER)
		av.add_child(row)
