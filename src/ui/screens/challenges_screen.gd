extends Control

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "Challenges", true, 8)
	f.head.add_child(UI.label("%d / %d STARS" % [Game.total_stars(), Content.SCENARIOS.size() * 3], 28, Tok.GOLD, "display"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := UI.scroll(grid)
	f.body.add_child(sc)
	var dn := ["ROOKIE", "PRO", "VETERAN", "LEGEND"]
	var idx := 0
	for s in Content.SCENARIOS:
		idx += 1
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.custom_minimum_size = Vector2(0, 340)
		p.add_theme_stylebox_override("panel", Tok.box(Color(Tok.SURFACE, 0.95), 14, Tok.DIVIDER, 1, 6, 14))
		var v := UI.vbox([], 6)
		p.add_child(v)
		var stars: int = int(Game.profile.stars.get(s.id, 0))
		v.add_child(UI.hbox([Frame.chip("YOU BAT" if s.user == "bat" else "YOU BOWL", Tok.BLUE if s.user == "bat" else Tok.DANGER),
			UI.spacer(), Frame.chip(dn[s.diff], Tok.GOLD)], 6))
		var t := UI.label("%02d  %s" % [idx, String(s.title).to_upper()], 26, Tok.TEXT, "display")
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
		var d := UI.label(s.desc, 17, Tok.TEXT_2, "body")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(d)
		var crit := UI.label(Game.star_criteria(s), 17, Tok.GOLD_LIGHT, "body")
		crit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(crit)
		v.add_child(Stars.make(stars, 3, 30.0))
		var b := GButton.make("PLAY" if stars == 0 else "REPLAY", "primary", 24)
		b.custom_minimum_size = Vector2(0, 50)
		var sd: Dictionary = s
		b.pressed.connect(func(): Game.start_scenario(sd))
		v.add_child(b)
		grid.add_child(p)
	UI.appear(grid, Vector2.ZERO, 0.2)
