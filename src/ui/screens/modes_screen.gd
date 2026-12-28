extends Control

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "Choose Mode", true, 6)
	var row := UI.vbox([], 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(row)
	var t: Dictionary = Game.profile.tournament
	var cup_line := "Not started"
	if not t.is_empty():
		cup_line = "Champions!" if t.stage == "done" and t.champion == t.user else ("Finished" if t.stage == "done" else
			("Round %d of 7" % (t.round + 1) if t.stage == "league" else ("Semi-finals" if t.stage == "semi" else "The Final")))
	var career_line := "Not started"
	if not Game.career.is_empty():
		career_line = "%s · season %d" % [String(Career.LEVELS[int(Game.career.level)].short).capitalize(), int(Game.career.season)]
	var cards := [
		["QUICK MATCH", "Pick any two teams, a venue and your difficulty. T20, T10 or T5.", "Play now", Tok.GOLD, func(): Game.go("setup", {"mode": "quick"}), "field"],
		["TACTIX CUP", "8 teams, 7 league rounds, then semi-finals and the final. Every table position is earned.", cup_line, Tok.GREEN_LIGHT, func(): Game.go("tournament"), "cup"],
		["CAREER", "Take a club up the ladder: Club, State, Franchise, International. Players age, retire and youngsters arrive.", career_line, Tok.WARN, func(): Game.go("career"), "ladder"],
		["CHALLENGES", "Hand-built pressure situations: last-over chases, defend the death, super overs. Earn up to 3 stars each.", "%d / %d stars" % [Game.total_stars(), Content.SCENARIOS.size() * 3], Tok.BLUE, func(): Game.go("challenges"), "target"],
	]
	for c in cards:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var acc: Color = c[3]
		b.add_theme_stylebox_override("normal", Tok.box(Color(Tok.SURFACE, 0.95), 16, Tok.DIVIDER, 2, 8, 16))
		b.add_theme_stylebox_override("hover", Tok.box(Color("22313D"), 16, acc, 3, 10, 16))
		b.add_theme_stylebox_override("pressed", Tok.box(Color("1B2831"), 16, acc, 3, 0, 16))
		var h := UI.hbox([], 14)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -16
		h.offset_top = 14
		h.offset_bottom = -14
		var art := ModeArt.new()
		art.kind = String(c[5])
		art.accent = acc
		art.custom_minimum_size = Vector2(190, 0)
		h.add_child(art)
		var v := UI.vbox([], 6)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := ColorRect.new()
		bar.color = acc
		bar.custom_minimum_size = Vector2(60, 6)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(bar)
		v.add_child(UI.label(c[0], 38, Tok.TEXT, "display"))
		var d := UI.label(c[1], 19, Tok.TEXT_2, "body")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(200, 0)
		v.add_child(d)
		v.add_child(UI.spacer())
		v.add_child(UI.label(String(c[2]).to_upper(), 22, acc, "display"))
		h.add_child(v)
		_ignore(h)
		b.add_child(h)
		var cb: Callable = c[4]
		b.pressed.connect(func():
			Sfx.play("click")
			cb.call())
		row.add_child(b)
	UI.appear(row, Vector2.ZERO, 0.2)

func _ignore(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore(c)

class ModeArt extends Control:
	var kind := "field"
	var accent := Tok.GOLD
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		match kind:
			"field":
				draw_circle(c, r, Color("2C8A4F"))
				for i in 5:
					draw_circle(c, r * (1.0 - i * 0.18), Color("257A45") if i % 2 == 0 else Color("2C8A4F"))
				draw_arc(c, r, 0, TAU, 64, Color.WHITE, 3.0, true)
				draw_arc(c, r * 0.5, 0, TAU, 48, Color(1, 1, 1, 0.5), 1.5, true)
				draw_rect(Rect2(c.x - r * 0.05, c.y - r * 0.26, r * 0.1, r * 0.52), Color("C9A96E"))
				for k in 9:
					var a := TAU * k / 9.0 + 0.3
					draw_circle(c + Vector2(cos(a), sin(a)) * r * (0.55 if k % 2 == 0 else 0.85), 5.0, accent)
			"cup":
				var g := Tok.GOLD
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.8), c + Vector2(r * 0.5, -r * 0.8), c + Vector2(r * 0.4, -r * 0.1),
					c + Vector2(r * 0.12, r * 0.2), c + Vector2(-r * 0.12, r * 0.2), c + Vector2(-r * 0.4, -r * 0.1)]), g)
				draw_arc(c + Vector2(-r * 0.5, -r * 0.5), r * 0.28, PI * 0.5, PI * 1.5, 16, g, 6.0, true)
				draw_arc(c + Vector2(r * 0.5, -r * 0.5), r * 0.28, -PI * 0.5, PI * 0.5, 16, g, 6.0, true)
				draw_rect(Rect2(c.x - r * 0.08, c.y + r * 0.2, r * 0.16, r * 0.35), Tok.GOLD_DARK)
				draw_rect(Rect2(c.x - r * 0.4, c.y + r * 0.55, r * 0.8, r * 0.18), Tok.GOLD_DARK)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.7), c + Vector2(-r * 0.1, -r * 0.7), c + Vector2(-r * 0.15, -r * 0.2), c + Vector2(-r * 0.3, -r * 0.2)]), Color(1, 1, 1, 0.25))
			"ladder":
				for i in 4:       # four steps, one for each league, the top one gold; an arrow climbs them
					var h := r * (0.5 + 0.38 * i)
					var col := Tok.GOLD if i == 3 else Color(Tok.GOLD, 0.35 + 0.15 * i)
					draw_rect(Rect2(c.x - r * 1.0 + i * r * 0.52, c.y + r * 0.9 - h, r * 0.44, h), col)
				draw_line(c + Vector2(-r * 0.9, r * 0.2), c + Vector2(r * 0.8, -r * 0.9), Color.WHITE, 4.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.95, -r * 1.0), c + Vector2(r * 0.45, -r * 0.9), c + Vector2(r * 0.78, -r * 0.5)]), Color.WHITE)
			_:
				for i in 4:
					draw_circle(c, r * (1.0 - i * 0.24), accent if i % 2 == 0 else Color("1B2831"))
				draw_line(c + Vector2(r * 1.0, -r * 0.9), c, Color.WHITE, 4.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.08, -r * 0.0), c + Vector2(r * 0.36, -r * 0.14), c + Vector2(r * 0.14, -r * 0.36)]), Color.WHITE)
