extends Control
## The season calendar: the person's next fixtures in week order, which of them clash (and who gets him), what happened in the matches he missed, and the
## teams he is with. Reads the career only; changes nothing.

func setup(_a: Dictionary) -> void:
	Game.leave_career()
	var c: Dictionary = Game.career
	var f := Frame.build(self, "Calendar", true, 8)
	var col := UI.vbox([], 8)
	f.body.add_child(UI.scroll(col))
	if c.is_empty() or not Cal.exists(c):
		col.add_child(_text("No season is under way. Start a season to see its calendar."))
		return
	col.add_child(UI.label("SEASON %d  ·  WEEK %d OF %d" % [int(c.season), Cal.current_week(c), Cal.WEEKS], 22, Tok.GOLD, "display"))
	col.add_child(_teams_card(c))
	var rows: Array = Cal.upcoming(c, 14)
	col.add_child(UI.label("NEXT FIXTURES", 16, Tok.GOLD, "bold"))
	if rows.is_empty():
		col.add_child(_text("Every competition of the season is over."))
	for r in rows:
		col.add_child(_row(r))
	var notes: Array = c.get("cal_notes", [])
	if not notes.is_empty():
		col.add_child(UI.label("WHILE YOU WERE AWAY", 16, Tok.GOLD, "bold"))
		for k in range(maxi(notes.size() - 5, 0), notes.size()):
			col.add_child(_text(String(notes[k])))

func _text(t: String) -> Control:
	var l := UI.label(t, 18, Tok.TEXT_2, "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l

func _teams_card(c: Dictionary) -> Control:
	var v := UI.vbox([UI.label("YOUR TEAMS", 16, Tok.GOLD, "bold")], 2)
	for m in Cal.members(c):
		var team: Dictionary = c.levels[int(m.level)][int(m.team_i)]
		var slot := String(Cal.slot_of_level(int(m.level))).to_upper()
		var cap := ""
		if String(c.kind) == "player" and Standing.cap_index(c, String(team.id)) >= 0:
			cap = "  ·  CAPTAIN"
		var l := UI.label("%s  ·  %s%s" % [String(team.name), slot, cap], 19, Tok.TEXT, "bold")
		l.clip_text = true
		v.add_child(l)
	v.add_child(_text("When two of your teams play in the same week, the higher duty (country, league, state, club) gets you; the other plays without you."))
	return UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD_DARK)

func _row(r: Dictionary) -> Control:
	var tag := "ON DUTY" if bool(r.on_duty) else "WITHOUT YOU"
	var col: Color = Tok.SUCCESS if bool(r.on_duty) else Tok.WARN
	var stage: String = {"L": "", "S": "  ·  SEMI-FINAL", "F": "  ·  FINAL"}[String(r.stage)]
	var l1 := UI.label("WEEK %d  ·  %s%s" % [int(r.week), String(r.name), stage], 18, Tok.TEXT, "bold")
	l1.clip_text = true
	var opp := ("  vs %s" % String(r.opp)) if String(r.opp) != "" else ""
	var l2 := UI.label("%s  ·  %s%s" % [String(Rules.LABELS[String(r.fmt)]), String(r.team), opp], 16, Tok.TEXT_2, "body")
	l2.clip_text = true
	var chip := UI.label(tag if String(r.clash) == "" else "%s  ·  %s" % [tag, String(r.clash)], 15, col, "bold")
	chip.clip_text = true
	return UI.panel(UI.vbox([l1, l2, chip], 0), Color(Tok.SURFACE, 0.96), 10, 8, Tok.DIVIDER)
