extends Control
## Career hub: start a career, play the season (a Cup on this league's teams), and between seasons see the summary, sign an academy prospect and begin the next.

var f: Dictionary
var body: VBoxContainer               # the page: it can be taller than the screen, so it scrolls
var footer: VBoxContainer             # the main action and SQUAD / END CAREER stay pinned under it
var summary: Dictionary = {}

func setup(a: Dictionary) -> void:
	Game.leave_career()                  # the hub works on the saved career directly; the Cup screens enter it when needed
	summary = a.get("summary", {})
	f = Frame.build(self, "Career", true, 8)
	body = UI.vbox([], 8)
	f.body.add_child(UI.scroll(body))
	footer = UI.vbox([], 8)
	f.body.add_child(footer)
	_render()

func _render() -> void:
	for c in body.get_children():
		c.queue_free()
	for c in footer.get_children():
		c.queue_free()
	if Game.career.is_empty():
		_new_career()
	else:
		_hub()

# ------------------------------------------------------------------------------------------------ new career
var new_kind := ""
var spec := {"name": "", "role": "BAT", "hand": "R", "kind": "medium"}

func _new_career() -> void:
	if new_kind == "":
		var intro := UI.label("Two ways to build a career. Both start at a small club. Boards, fans and team-mates have expectations, and jobs are earned and lost.", 20, Tok.TEXT, "body")
		intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intro.custom_minimum_size = Vector2(300, 0)
		body.add_child(intro)
		for it in [["COACH CAREER", "Run clubs and countries, one club and one country at a time. The board sets objectives, fans and players expect results. Do well and offers arrive; do badly and you are sacked.", "captain"],
				["PLAYER CAREER", "Create your own cricketer. You decide his batting and bowling. Score runs and take wickets to get called up, then earn the captaincy. It is never given easily.", "player"]]:
			var b := GButton.make(it[0], "primary" if it[2] == "player" else "secondary", 30)
			b.custom_minimum_size = Vector2(0, 76)
			var kind: String = it[2]
			b.pressed.connect(func():
				new_kind = kind
				_render())
			body.add_child(b)
			var d := UI.label(it[1], 18, Tok.TEXT_2, "body")
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(300, 0)
			body.add_child(d)
		return
	var sel := {"team": 0}
	if new_kind == "player":
		body.add_child(UI.label("YOUR CRICKETER", 17, Tok.GOLD, "bold"))
		var ne := LineEdit.new()
		ne.placeholder_text = "Name"
		ne.text = String(spec.name)
		ne.max_length = Roster.MAX_NAME
		ne.custom_minimum_size = Vector2(0, UI.TOUCH)
		ne.add_theme_font_size_override("font_size", 26)
		ne.text_changed.connect(func(t: String): spec.name = t)
		body.add_child(ne)
		body.add_child(_choice_row("ROLE", [["BATTER", "BAT"], ["BOWLER", "BOWL"], ["ALL-ROUNDER", "AR"], ["KEEPER", "WK"]], "role"))
		body.add_child(_choice_row("BATS", [["RIGHT-HANDED", "R"], ["LEFT-HANDED", "L"]], "hand"))
		if spec.role in ["BOWL", "AR"]:
			body.add_child(_choice_row("BOWLS", [["FAST", "fast"], ["MEDIUM", "medium"], ["OFF-SPIN", "offspin"], ["LEG-SPIN", "legspin"], ["LEFT-ARM SPIN", "slow_left"]], "kind"))
	body.add_child(UI.label("CHOOSE YOUR CLUB", 17, Tok.GOLD, "bold"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	var btns: Array = []
	for i in 8:
		var d: Dictionary = Career.level_def(0, i)
		var b := GButton.make(String(d.name), "tab", 20)
		b.custom_minimum_size = Vector2(0, 76)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = i == 0
		var ii: int = i
		b.pressed.connect(func():
			sel.team = ii
			for k in btns:
				k[1].selected = k[0] == ii)
		grid.add_child(b)
		btns.append([i, b])
	var go := GButton.make("START CAREER", "primary", 32)
	go.custom_minimum_size = Vector2(0, 92)
	go.pressed.connect(func():
		Game.start_career(new_kind, int(sel.team), int(Game.profile.settings.diff), spec.duplicate())
		new_kind = ""
		_render())
	footer.add_child(go)

func _choice_row(title: String, options: Array, key: String) -> Control:
	var row := UI.hbox([UI.label(title, 16, Tok.TEXT_2, "bold")], 6)
	var btns: Array = []
	for o in options:
		var b := GButton.make(String(o[0]), "tab", 18)
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = spec[key] == o[1]
		var val: String = o[1]
		b.pressed.connect(func():
			spec[key] = val
			if key == "role" and val in ["BOWL", "AR"] and spec.kind == "":
				spec.kind = "medium"
			_render())
		row.add_child(b)
		btns.append(b)
	return row

# ------------------------------------------------------------------------------------------------ hub
func _hub() -> void:
	var c: Dictionary = Game.career
	var team: Dictionary = Career.user_team(c)
	var lv: Dictionary = Career.LEVELS[int(c.level)]
	var v := UI.vbox([], 6)
	var head := UI.hbox([Crest.make(team, 56), UI.vbox([UI.label(String(team.name).to_upper(), 30, Tok.TEXT, "display"),
		UI.label(_header_line(c, lv), 18, Tok.GOLD_LIGHT, "bold")], -2)], 12)
	v.add_child(head)
	v.add_child(_ladder(int(c.level)))
	v.add_child(UI.label("Seasons played %d  ·  Trophies %d  ·  %s (%d)" % [maxi(int(c.season) - 1, 0), int(c.trophies), Standing.rep_label(float(c.rep)), roundi(float(c.rep))], 18, Tok.TEXT_2, "body"))
	if String(c.kind) == "player":
		v.add_child(_player_line(c, team))
	body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 14, Tok.GOLD_DARK))
	if String(c.kind) == "player":
		Game.show_tip("career_captain", "Captaincy is earned: age, seasons with your team, matches played, temperament and reputation. Even then the board chooses.")
		for k in c.caps.size():
			body.add_child(_captain_card(c, k))
		var here_cap: bool = Standing.cap_index(c, String(Career.user_team(c).id)) >= 0
		if not here_cap and Standing.cap_slot_holder(c, Standing.captain_slot(int(c.level))) < 0:
			body.add_child(_captain_card(c))
	else:
		Game.show_tip("career_board", "Each season the board sets a target. Meet it and offers arrive; miss it by a lot and you are sacked. Fans want wins and runs, players want games.")
		for pc in _post_cards(c):
			body.add_child(pc)
		if String(c.phase) == "season":
			for rc in _review_cards(c):                # the first Cup of a two-Cup season has been judged already
				body.add_child(rc)
	if c.phase == "retired":
		_retired(c)
	elif c.phase == "offseason":
		_offseason(c, team)
	else:
		_season(c)
	var row := UI.hbox([], 8)
	var sq := GButton.make("SQUAD", "secondary", 22)
	sq.visible = not Standing.jobless(c)
	sq.custom_minimum_size = Vector2(0, UI.TOUCH)
	sq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sq.pressed.connect(func():
		Game.enter_career()
		Game.go("teams", {"team": int(c.user)}))
	row.add_child(sq)
	if Cal.exists(c) and String(c.phase) == "season":
		var cal_b := GButton.make("CALENDAR", "secondary", 22)
		cal_b.custom_minimum_size = Vector2(0, UI.TOUCH)
		cal_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cal_b.pressed.connect(func(): Game.go("calendar"))
		row.add_child(cal_b)
	var end := GButton.make("END CAREER", "ghost", 20)
	end.custom_minimum_size = Vector2(0, UI.TOUCH)
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	end.pressed.connect(_confirm_end)
	row.add_child(end)
	footer.add_child(row)

func _header_line(c: Dictionary, lv: Dictionary) -> String:
	## League, season and (in a season) the week of the calendar; a person with several teams sees how many.
	var base := "%s  ·  SEASON %d" % [String(lv.name).to_upper(), int(c.season)]
	if Cal.exists(c) and String(c.phase) == "season":
		base += "  ·  WEEK %d" % Cal.current_week(c)
		var n: int = Cal.members(c).size()
		if n > 1:
			base += "  ·  %d TEAMS" % n
	elif not Cal.exists(c):
		base += "  ·  T%d" % int(lv.format)
	return base

func _me(team: Dictionary) -> Dictionary:
	for p in team.squad:
		if String(p.id) == Career.ME:
			return p
	return {}

func _player_line(c: Dictionary, team: Dictionary) -> Control:
	var me := _me(team)
	if me.is_empty():
		return UI.label("", 16)
	var ss: Dictionary = c.player.get("season", Career.empty_stats())
	var line := "%s  ·  age %d  ·  rated %d  ·  potential %d" % [String(me.name), int(me.age), Pl.overall(me), int(me.pot)]
	var l1 := UI.label(line, 19, Tok.GOLD_LIGHT, "bold")
	l1.clip_text = true
	var l2 := UI.label("This season: %d matches  ·  %d runs  ·  %d wickets" % [int(ss.matches), int(ss.runs), int(ss.wkts)], 18, Tok.TEXT_2, "body")
	return UI.vbox([l1, l2], 0)

func _ladder(level: int) -> Control:
	var h := UI.hbox([], 6)
	for i in 4:
		var l := UI.label(String(Career.LEVELS[i].short), 16, Tok.GOLD if i == level else Tok.TEXT_2, "bold" if i == level else "body", HORIZONTAL_ALIGNMENT_CENTER)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		var p := UI.panel(l, Color(Tok.GOLD, 0.18) if i == level else Color(0, 0, 0, 0.0), 8, 6, Tok.GOLD_DARK if i == level else Tok.DIVIDER)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(p)
	return h

func _season(c: Dictionary) -> void:
	## The season in progress: the next fixture in calendar order (which competition, which team, which week), the table of that competition and PLAY.
	var ci: int = Cal.peek_item(c) if Cal.exists(c) else -1
	var it: Dictionary = c.cal.items[ci] if ci >= 0 else {}
	var t: Dictionary = it.t if ci >= 0 else c.t
	var level: int = int(it.level) if ci >= 0 else int(c.level)
	var user: int = int(it.team_i) if ci >= 0 else int(c.user)
	var started: bool = Cal.season_started(c) if Cal.exists(c) else (int(t.get("round", 0)) > 0 or t.get("stage", "league") != "league")
	var msg := "A league of eight: 7 rounds, then the top four play semi-finals and a final. The top two go up a level."
	if String(c.kind) == "player":
		msg = "A league of eight: 7 rounds, then the top four play semi-finals and a final. Your own figures decide whether you are called up."
	elif level == 2:
		msg = "The top domestic league. Win it for the trophy; the bottom two go down."
	elif level == 3:
		msg = "The country league: eight nations, closed to promotion and relegation. The board wants the play-offs at least."
	if ci >= 0:
		var cf: Dictionary = Cal.COMPS[String(it.comp)]
		msg = "%s  ·  %s  ·  week %d." % [String(it.name), String(Rules.LABELS[String(it.fmt)]), Cal.week_of(it)]
		if not bool(it.main):
			msg += " A short competition: %d rounds, then the top two play the final. Trophies count for the fans and the board." % int(cf.rounds)
		elif String(c.kind) == "player" and Cal.members(c).size() > 1:
			msg += " Your main league for this team."
		var rows: Array = Cal.upcoming(c, 3)
		for r in rows:
			if not bool(r.on_duty):
				msg += "  You are needed elsewhere in week %d (%s): %s plays without you." % [int(r.week), String(r.clash).trim_prefix("With "), String(r.team)]
				break
	var l := UI.label(msg, 19, Tok.TEXT_2, "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	body.add_child(l)
	if String(t.get("stage", "league")) != "done":
		var nxt := _next_match_card(c, t, level, user)
		if nxt != null:
			body.add_child(nxt)
	if String(c.kind) == "captain":
		body.add_child(_coach_report(c))
	body.add_child(_table_card(c, t, level, user))
	var done: bool = Cal.season_done(c) if Cal.exists(c) else String(t.get("stage", "league")) == "done"
	var play := GButton.make("FINISH THE SEASON" if done else ("CONTINUE SEASON" if started else "PLAY SEASON"), "primary", 34)
	play.custom_minimum_size = Vector2(0, 100)
	play.glyph = "play"
	play.pressed.connect(func():
		if Game.enter_career():
			Game.go("tournament"))
	footer.add_child(play)

func _table_card(c: Dictionary, t: Dictionary, level: int, user: int) -> Control:
	var v := UI.vbox([UI.label("LEAGUE TABLE", 16, Tok.GOLD, "bold")], 2)
	var teams: Array = c.levels[level]
	var rows: Array = Tournament.table(t)
	var hdr := UI.hbox([UI.label("#", 18, Tok.TEXT_2, "bold"), UI.label("TEAM", 18, Tok.TEXT_2, "bold"), UI.spacer(), UI.label("P", 18, Tok.TEXT_2, "bold"), UI.label("W", 18, Tok.TEXT_2, "bold"), UI.label("PTS", 18, Tok.TEXT_2, "bold")], 14)
	v.add_child(hdr)
	for k in rows.size():
		var r: Dictionary = rows[k]
		var me: bool = int(r.team) == user
		var col: Color = Tok.GOLD_LIGHT if me else Tok.TEXT
		var nm := UI.label(String(teams[int(r.team)].name), 20, col, "bold" if me else "body")
		nm.clip_text = true
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.hbox([UI.label(str(k + 1), 20, col, "bold"), nm, UI.label(str(r.p), 20, col, "body"), UI.label(str(r.w), 20, col, "body"), UI.label(str(r.pts), 20, col, "bold")], 14))
		if k == (3 if Tournament.has_semis(t) else 1):
			v.add_child(UI.divider())
	return UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER)

func _coach_report(c: Dictionary) -> Control:
	## The assistant coach looks after injuries, healing and replacements; this is his report to the captain.
	var team: Dictionary = Career.user_team(c)
	var hurt: Array = Career.injured_list(team)
	var rows: Array = [UI.label("ASSISTANT COACH", 16, Tok.GOLD, "bold")]
	if hurt.is_empty():
		rows.append(UI.label("The squad is fully fit. I pick the XI from the fit players and tell you who comes in.", 18, Tok.TEXT_2, "body"))
	else:
		for k in mini(hurt.size(), 4):
			var p: Dictionary = hurt[k]
			var r := UI.label("%s  ·  %s  ·  back in %d match%s" % [Pl.short_name(p), String(p.inj.name), int(p.inj.m), "" if int(p.inj.m) == 1 else "es"], 18, Tok.DANGER.lightened(0.2), "body")
			r.clip_text = true
			rows.append(r)
		if hurt.size() > 4:
			rows.append(UI.label("and %d more" % (hurt.size() - 4), 16, Tok.TEXT_2, "body"))
	var notes: Array = c.get("notes", [])
	if not notes.is_empty():
		var nl := UI.label(String(notes.back()), 17, Tok.TEXT, "body")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size = Vector2(300, 0)
		rows.append(nl)
	for r in rows:
		if r is Label and r.autowrap_mode == TextServer.AUTOWRAP_OFF and r.text.length() > 40:
			r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r.custom_minimum_size = Vector2(300, 0)
			r.clip_text = false
	return UI.panel(UI.vbox(rows, 2), Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER)

func team_role(c: Dictionary) -> String:
	for p in Career.user_team(c).squad:
		if String(p.id) == Career.ME:
			return String(p.role)
	return "BAT"

func _next_match_card(c: Dictionary, t: Dictionary, level: int, user: int) -> Control:
	## What a player wants to know before pressing play: who is next, how they are doing, what is at stake.
	var f: Array = Tournament.user_fixture(t)
	if f.is_empty():
		return null
	var teams: Array = c.levels[level]
	var opp_i: int = int(f[1]) if int(f[0]) == user else int(f[0])
	var opp: Dictionary = teams[opp_i]
	var tb: Array = Tournament.table(t)
	var pos := 0
	var pts := 0
	for k in tb.size():
		if int(tb[k].team) == opp_i:
			pos = k + 1
			pts = int(tb[k].pts)
	var stage := String(t.get("stage", "league"))
	var head := "NEXT  ·  ROUND %d OF %d" % [int(t.get("round", 0)) + 1, Tournament.rounds_total(t)]
	if stage == "semi":
		head = "NEXT  ·  SEMI-FINAL"
	elif stage == "final":
		head = "NEXT  ·  THE FINAL"
	var rate := "%d against your %d" % [roundi(Career.strength(opp)), roundi(Career.strength(teams[user]))]
	var v := UI.vbox([UI.label(head, 16, Tok.GOLD, "bold"),
		UI.label("vs %s" % String(opp.name), 26, Tok.TEXT, "display"),
		UI.label("%s in the league (%d pts)  ·  team rating %s" % [_ordinal(pos), pts, rate], 18, Tok.TEXT_2, "body")], 2)
	return UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD_DARK)

# ------------------------------------------------------------------------------------------------ jobs: boards, fans, squads, offers, captaincy
func _post_cards(c: Dictionary) -> Array:
	## One card per post the coach holds: what the board expects this season and how the board, the fans and the squad feel about it.
	var out: Array = []
	var active := Standing.active_post(c) if String(c.phase) == "season" else -1
	if c.posts.is_empty():
		var v := UI.vbox([UI.label("NO JOB", 16, Tok.DANGER, "bold"),
			UI.label("You have no club or country. Take an offer below to carry on.", 19, Tok.TEXT, "body")], 4)
		v.get_child(1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.get_child(1).custom_minimum_size = Vector2(300, 0)
		out.append(UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DANGER))
		return out
	for i in c.posts.size():
		var p: Dictionary = c.posts[i]
		var ref := Standing.team_ref(c, String(p.team))
		if ref.is_empty():
			continue
		var tm: Dictionary = c.levels[int(ref[0])][int(ref[1])]
		var slot_t := "COUNTRY" if Standing.slot_of(int(ref[0])) == Standing.NATIONAL else "CLUB"
		var head := "%s JOB  ·  %s" % [slot_t, String(Career.LEVELS[int(ref[0])].name).to_upper()]
		if i == active and c.windows.size() > 1:
			head += "  ·  PLAYING NOW"
		var obj_t := String(p.obj.get("text", ""))
		var rows: Array = [UI.label(head, 16, Tok.GOLD, "bold"), UI.label(String(tm.name), 24, Tok.TEXT, "display"),
			UI.label("Board expects: %s" % obj_t, 18, Tok.TEXT_2, "body")]
		rows.append(Meter.make("Board", float(p.conf)))
		rows.append(Meter.make("Fans", float(p.fans)))
		rows.append(Meter.make("Squad", float(p.spirit)))
		var form := " ".join(p.get("form", []))
		if form != "":
			rows.append(UI.label("Form: %s  ·  %d season%s in the job" % [form, int(p.seasons), "" if int(p.seasons) == 1 else "s"], 17, Tok.TEXT_2, "body"))
		for r in rows:
			if r is Label and r.text.length() > 34:
				r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				r.custom_minimum_size = Vector2(300, 0)
		if String(c.phase) == "season":
			rows.append(_actions_block(c, String(p.team), true))
		out.append(UI.panel(UI.vbox(rows, 2), Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD_DARK if i == active else Tok.DIVIDER))
	return out

func _actions_block(c: Dictionary, team_id: String, coach: bool) -> Control:
	## How to lift the fans, the squad and the board: each action costs morale points, which the job earns a little at a time. Moves the meters only.
	var h := Standing.holder_of(c, team_id)
	var v := UI.vbox([UI.label("LIFT THE MOOD  ·  %d MORALE POINTS" % int(Standing.mp_of(h)), 15, Tok.GOLD, "bold")], 4)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for id in Standing.actions_for(coach):
		var a: Dictionary = Standing.ACTIONS[id]
		var why := Standing.can_act(c, team_id, id)
		var b := GButton.make("%s  (%d)" % [String(a.name).to_upper(), int(a.cost)], "secondary", 17)
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = why != ""
		var aid: String = id
		b.pressed.connect(func():
			var res := Standing.do_action(c, team_id, aid)
			Game.save_career()
			Game.notify(String(res.text), "info" if bool(res.ok) else "error")
			_render())
		grid.add_child(b)
	v.add_child(grid)
	var note := UI.label("Moves the fans, the squad and the board. It never changes the odds of a ball.", 15, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	v.add_child(note)
	return v

func _review_cards(c: Dictionary) -> Array:
	## How the board judged the season just finished (one card per Cup played). Kept in the save, so it survives a restart.
	var out: Array = []
	for r in c.get("review", []):
		var b: Dictionary = r.get("board", {})
		if b.is_empty():
			continue
		var verdict: String = {"exceeded": "Better than the board hoped.", "met": "The board is pleased.", "missed": "Short of the target.", "failed": "A bad season."}.get(String(b.verdict), "")
		var rows: Array = [UI.label("SEASON REVIEW  ·  %s" % String(r.team).to_upper(), 16, Tok.GOLD, "bold"),
			UI.label(verdict, 24, Tok.TEXT, "display"),
			UI.label("Target: %s. Finished %s%s." % [String(b.objective), _ordinal(int(b.rank)), " and won the league" if bool(r.champion) else ""], 18, Tok.TEXT_2, "body"),
			UI.label("Board %d → %d  ·  Reputation %+d" % [int(b.conf_before), int(b.conf), int(b.rep_delta)], 18, Tok.TEXT_2, "body")]
		if bool(b.sacked):
			rows.append(UI.label("The board has sacked you.", 22, Tok.DANGER, "bold"))
		if not r.get("left", []).is_empty():
			rows.append(UI.label("%s asked to leave after too long out of the side." % ", ".join(r.left), 18, Tok.WARN, "body"))
		for x in rows:
			if x is Label and x.text.length() > 34:
				x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				x.custom_minimum_size = Vector2(300, 0)
		out.append(UI.panel(UI.vbox(rows, 2), Color(Tok.SURFACE, 0.96), 14, 12, Tok.DANGER if bool(b.sacked) else Tok.DIVIDER))
	return out

func _offers_cards(c: Dictionary) -> Array:
	var out: Array = []
	if c.offers.is_empty():
		return out
	out.append(UI.label("JOB OFFERS  ·  %s" % ("PICK ONE TO CARRY ON" if c.posts.is_empty() else "OPTIONAL"), 16, Tok.GOLD, "bold"))
	for i in c.offers.size():
		var o: Dictionary = c.offers[i]
		var slot_t := "COUNTRY" if String(o.slot) == Standing.NATIONAL else "CLUB"
		var replaces := ""
		var cur := Standing.post_index(c, String(o.slot))
		if cur >= 0:
			var cref := Standing.team_ref(c, String(c.posts[cur].team))
			replaces = "  Replaces %s." % String(c.levels[int(cref[0])][int(cref[1])].name) if not cref.is_empty() else ""
		var info := UI.vbox([UI.label("%s  ·  %s" % [String(o.name), slot_t], 21, Tok.TEXT, "bold"),
			UI.label("%s  ·  squad rated %d  ·  %s board" % [Standing.level_name(int(o.level)), int(o.strength), String(o.amb)], 18, Tok.GOLD_LIGHT, "body"),
			UI.label("Expects: %s.%s" % [String(o.obj), replaces], 18, Tok.TEXT_2, "body")], 0)
		for r in info.get_children():
			r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r.custom_minimum_size = Vector2(250, 0)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var acc := GButton.make("ACCEPT", "secondary", 22)
		acc.custom_minimum_size = Vector2(140, UI.TOUCH)
		var oi: int = i
		acc.pressed.connect(func():
			var r := Standing.accept(Game.career, oi)
			if not r.is_empty():
				Game.save_career()
				Game.notify("You are now %s of %s." % ["head coach" if String(r.slot) == Standing.DOMESTIC else "national coach", r.team], "info")
			_render())
		out.append(UI.panel(UI.hbox([info, acc], 8), Color(Tok.SURFACE, 0.96), 12, 10, Tok.DIVIDER))
	return out

func _captain_card(c: Dictionary, ci: int = -1) -> Control:
	## A captaincy he holds (one card for each: state, club or league, country), or his route to the next one: what the board expects of him and what he
	## still has to earn.
	var rows: Array = []
	if ci >= 0:
		var cp: Dictionary = c.caps[ci]
		rows = [UI.label("YOU ARE THE CAPTAIN", 16, Tok.GOLD, "bold"), UI.label("%s  ·  %s" % [String(cp.name), "/".join(cp.fmts)], 22, Tok.TEXT, "display"),
			UI.label("You choose the bowler and the field when the team bowls. Board expects: %s." % String(cp.obj), 18, Tok.TEXT_2, "body"),
			Meter.make("Board", float(cp.conf)), Meter.make("Fans", float(cp.fans)), Meter.make("Team", float(cp.spirit))]
		if String(c.phase) == "season":
			rows.append(_actions_block(c, String(cp.team), false))
		var form := " ".join(cp.get("form", []))
		if form != "":
			rows.append(UI.label("Form: %s" % form, 17, Tok.TEXT_2, "body"))
	else:
		rows = [UI.label("CAPTAINCY", 16, Tok.GOLD, "bold"),
			UI.label("The board gives the captaincy to players who have earned it. You are a candidate when every line below is met.", 18, Tok.TEXT_2, "body")]
		for r in Standing.cap_requirements(c):
			var tick: String = "✓ " if bool(r.ok) else "· "
			var line := UI.label("%s%s  %s / %s" % [tick, String(r.text), str(r.have), str(r.need)], 18, Tok.SUCCESS if bool(r.ok) else Tok.TEXT_2, "body")
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.custom_minimum_size = Vector2(300, 0)
			rows.append(line)
	for x in rows:
		if x is Label and x.text.length() > 34:
			x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			x.custom_minimum_size = Vector2(300, 0)
	return UI.panel(UI.vbox(rows, 2), Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD_DARK if ci >= 0 else Tok.DIVIDER)

func _captain_offer_card(c: Dictionary) -> Control:
	var o: Dictionary = c.get("cap_offer", {})
	if o.is_empty():
		return null
	var info := UI.vbox([UI.label("THE BOARD OFFERS YOU THE CAPTAINCY", 16, Tok.GOLD, "bold"),
		UI.label("%s  ·  %s" % [String(o.name), "/".join(o.fmts)], 22, Tok.TEXT, "display"),
		UI.label("You would choose the bowler and the field. Board expects: %s. Lose the board's faith and you lose the armband." % String(o.obj), 18, Tok.TEXT_2, "body")], 2)
	for r in info.get_children():
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size = Vector2(300, 0)
	var yes := GButton.make("ACCEPT", "primary", 24)
	yes.custom_minimum_size = Vector2(0, UI.TOUCH)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func():
		if Standing.accept_cap(Game.career):
			Game.save_career()
			Game.notify("You are the captain.", "info")
		_render())
	var no := GButton.make("NOT NOW", "ghost", 22)
	no.custom_minimum_size = Vector2(0, UI.TOUCH)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(func():
		Standing.decline_cap(Game.career)
		Game.save_career()
		_render())
	return UI.panel(UI.vbox([info, UI.hbox([yes, no], 8)], 8), Color(Tok.SURFACE, 0.96), 14, 12, Tok.GOLD)


func _offseason(c: Dictionary, team: Dictionary) -> void:
	if String(c.kind) != "player":
		for rc in _review_cards(c):
			body.add_child(rc)
		for oc in _offers_cards(c):
			body.add_child(oc)
		if c.posts.size() == 2:
			var vr := UI.hbox([UI.label("VIEW", 16, Tok.TEXT_2, "bold")], 6)
			for sl in [[Standing.DOMESTIC, "CLUB"], [Standing.NATIONAL, "COUNTRY"]]:
				var vb := GButton.make(String(sl[1]), "tab", 18)
				vb.custom_minimum_size = Vector2(0, UI.TOUCH)
				vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				vb.selected = Standing.slot_of(int(c.level)) == sl[0]
				var slot_id: String = sl[0]
				vb.pressed.connect(func():
					Standing.focus(Game.career, slot_id)
					Game.save_career()
					_render())
				vr.add_child(vb)
			body.add_child(vr)
	else:
		var oc2 := _captain_offer_card(c)
		if oc2 != null:
			body.add_child(oc2)
	var h: Dictionary = c.history.back() if not c.history.is_empty() else {}
	if not h.is_empty() and String(c.kind) == "player":
		var verdict := "Champions!" if h.champion else "Finished %s" % _ordinal(int(h.rank))
		var fate := " Called up." if h.promoted else (" Dropped." if h.relegated else "")
		var v := UI.vbox([UI.label("SEASON %d  ·  %s" % [int(h.season), String(Career.LEVELS[int(h.level)].name).to_upper()], 16, Tok.GOLD, "bold"),
			UI.label(verdict + fate, 28, Tok.TEXT, "display")], 2)
		if String(c.kind) == "player" and not summary.is_empty() and summary.has("player"):
			var pr: Dictionary = summary.player
			var pv := "Called up to the %s." % String(Career.LEVELS[int(c.level)].name) if pr.called_up else ("Dropped down to the %s." % String(Career.LEVELS[int(c.level)].name) if pr.dropped else "You stay at this level.")
			var pl := UI.label("%s  Your season: %d runs, %d wickets, %.0f match points on average." % [pv, int(pr.stats.runs), int(pr.stats.wkts), float(pr.avg)], 19, Tok.TEXT, "body")
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.custom_minimum_size = Vector2(300, 0)
			v.add_child(pl)
		if not summary.is_empty() and not summary.get("retired", []).is_empty():
			var rl := UI.label("Retired from your squad: " + ", ".join(summary.retired), 18, Tok.TEXT_2, "body")
			rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rl.custom_minimum_size = Vector2(300, 0)
			v.add_child(rl)
		body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 14, 12, Tok.DIVIDER))
	if String(c.kind) == "player":
		body.add_child(UI.label("TRAINING FOCUS THIS OFF-SEASON", 16, Tok.GOLD, "bold"))
		var fr := UI.hbox([], 6)
		var fbtns: Array = []
		var cur_focus: String = String(c.player.get("focus", ""))
		if cur_focus == "":           # a sensible default for the role, so doing nothing is still training
			cur_focus = {"BOWL": "BOWLING", "AR": "POWER"}.get(String(team_role(c)), "TECHNIQUE")
			Game.career.player["focus"] = cur_focus
			Game.save_career()
		var fdesc := {"POWER": "Power and timing: more boundaries.", "TECHNIQUE": "Technique, placement and handling pace, spin, short balls and yorkers: fewer dismissals.",
			"BOWLING": "Pace or spin, accuracy, control, variation and swing: more wickets, fewer runs.", "FITNESS": "Stamina, running, agility, throwing, catching: a better all-round game and fielding.",
			"MENTAL": "Temperament: calmer under pressure."}
		var fl := UI.label("", 18, Tok.TEXT_2, "body")
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.custom_minimum_size = Vector2(300, 0)
		for f_name in Career.FOCI:
			var fb := GButton.make(String(f_name), "tab", 18)
			fb.custom_minimum_size = Vector2(0, UI.TOUCH)
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fb.selected = f_name == cur_focus
			var fname: String = f_name
			fb.pressed.connect(func():
				Game.career.player["focus"] = fname
				Game.save_career()
				fl.text = "+2 points. " + String(fdesc[fname])
				for k in fbtns:
					k[1].selected = k[0] == fname)
			fr.add_child(fb)
			fbtns.append([f_name, fb])
		body.add_child(fr)
		fl.text = "+2 points. " + String(fdesc[cur_focus])
		body.add_child(fl)
	if not c.prospects.is_empty() and String(c.kind) != "player" and not Standing.jobless(c):
		body.add_child(UI.label("ACADEMY PROSPECTS  ·  SIGN ONE", 16, Tok.GOLD, "bold"))
		for i in c.prospects.size():
			var p: Dictionary = c.prospects[i]
			var tg: Array = Pl.tags(p)
			var slot := Career.replaceable(team, String(p.role))
			var out_name := String(team.squad[slot].name) if slot >= 0 else ""
			var info := UI.vbox([UI.label("%s  ·  %s" % [String(p.name), Pl.role_name(p)], 21, Tok.TEXT, "bold"),
				UI.label("age %d  ·  rated %d  ·  potential %d%s" % [int(p.age), Pl.overall(p), int(p.pot), ("  ·  " + tg[0]) if not tg.is_empty() else ""], 18, Tok.GOLD_LIGHT, "body"),
				UI.label("replaces %s" % out_name, 18, Tok.TEXT_2, "body")], 0)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sign := GButton.make("SIGN", "secondary", 22)
			sign.custom_minimum_size = Vector2(120, UI.TOUCH)
			var pi: int = i
			sign.pressed.connect(func():
				var r := Career.sign(Game.career, pi)
				if not r.is_empty():
					Game.save_career()
					Game.notify("%s signed, %s released." % [r["in"], r["out"]], "info")
				_render())
			body.add_child(UI.panel(UI.hbox([info, sign], 8), Color(Tok.SURFACE, 0.96), 12, 10, Tok.DIVIDER))
	var jobless: bool = Standing.jobless(c)
	var go := GButton.make("ACCEPT AN OFFER TO CARRY ON" if jobless else "START SEASON %d" % int(c.season), "primary", 30 if not jobless else 24)
	go.custom_minimum_size = Vector2(0, 92)
	go.disabled = jobless
	go.pressed.connect(func():
		if Career.start_season(Game.career):
			Game.save_career()
		_render())
	footer.add_child(go)

static func _ordinal(n: int) -> String:
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suf]

func _retired(c: Dictionary) -> void:
	var me := _me(Career.user_team(c))
	var cs: Dictionary = c.player.get("career", Career.empty_stats())
	var v := UI.vbox([UI.label("RETIRED", 40, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label("%s hangs up the bat at %d." % [String(me.get("name", "Your cricketer")), int(me.get("age", 40))], 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label("%d seasons  ·  %d matches  ·  %d runs  ·  %d wickets  ·  %d trophies" % [c.history.size(), int(cs.matches), int(cs.runs), int(cs.wkts), int(c.trophies)], 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)], 8)
	body.add_child(UI.panel(v, Color(Tok.SURFACE, 0.96), 16, 16, Tok.GOLD_DARK))

func _confirm_end() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.06, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var q := UI.label("End this career?", 28, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	var sub := UI.label("The leagues, squads and history are deleted. Your match stats stay.", 20, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(440, 0)
	var hb := UI.hbox([], 10)
	var no := GButton.make("KEEP PLAYING", "secondary", 22)
	no.custom_minimum_size = Vector2(210, UI.TOUCH)
	no.pressed.connect(func(): layer.queue_free())
	var yes := GButton.make("END CAREER", "danger", 22)
	yes.custom_minimum_size = Vector2(210, UI.TOUCH)
	yes.pressed.connect(func():
		Game.end_career()
		layer.queue_free()
		_render())
	hb.add_child(no)
	hb.add_child(yes)
	var p := UI.panel(UI.vbox([q, sub, hb], 14), Tok.SURFACE, 16, 20, Tok.DANGER)
	cc.add_child(p)
	add_child(layer)
