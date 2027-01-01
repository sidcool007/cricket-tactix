class_name DevSetup
extends RefCounted
## Developer-only helpers for automated screenshots (no effect unless --devsetup is passed).

static var summary: Dictionary = {}

static func _lengthen_names() -> void:
	## Worst-case text for layout stress tests: very long team and player names.
	for t in Game.world:
		t["name"] = "Northern Territory Thunderbolts"
		for p in t.squad:
			p["name"] = "Maximilian Abercrombie-Smythe"

static func run(kind: String, args: Dictionary) -> void:
	if args.get("long", false):
		_lengthen_names()
	if kind == "team":
		Game.profile.settings["team"] = int(args.get("team", 0))
		return
	if kind == "cup":
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		Game.profile.tournament = Tournament.create(0, 1, 5)
		return
	if kind == "result":
		var m2 := Game.new_match_for(args.get("a", 0), args.get("b", 1), {"seed": args.get("seed", 12), "diff": 1})
		m2.toss(true)
		if m2.s.phase == "toss":
			m2.elect("bat")
		var guard := 0
		while m2.s.phase != "done" and guard < 700:
			guard += 1
			if m2.s.phase == "break":
				m2.continue_after_break()
				continue
			m2.ai_prepare()
			var inn2 := m2.cur()
			if inn2.bowler < 0:
				m2.set_bowler(AI.quick_bowler(m2, RandomNumberGenerator.new()))
				if inn2.field_stale: m2.set_field(AI.quick_field(m2))
			m2.step_quick()
		Game.cm = m2
		Game.cm_ctx = {"mode": "quick"}
		summary = Game.complete_match()
		return
	if kind == "career":
		Game.start_career(String(args.get("kind", "captain")), int(args.get("team", 2)), 1, {"name": "Rohit Test", "role": args.get("role", "BAT"), "hand": "R", "kind": "offspin"})
		for i in int(args.get("seasons", 0)):
			var sms := Career.sim_whole_season(Game.career)
			var sm: Dictionary = sms.back()
			if i < int(args.get("seasons", 0)) - 1:
				if Standing.jobless(Game.career):
					Standing.accept(Game.career, 0)
				Career.start_season(Game.career)
			else:
				Game.save_career()
				summary = {"summary": sm}
		var cc: Dictionary = Game.career
		if args.has("rep"):
			cc.rep = float(args.rep)
			cc["coach_seasons"] = maxi(int(cc.get("coach_seasons", 0)), 3)
			if String(cc.kind) != "player":
				Standing.make_offers(cc)
		if args.get("country", false):          # the coach has taken the national job as well
			for oi in cc.offers.size():
				if int(cc.offers[oi].level) == 3:
					Standing.accept(cc, oi)
					break
		if args.get("sacked", false):
			cc.posts.clear()
			cc.rep = 24.0
			Standing.make_offers(cc)
		if args.get("dual", false) and String(cc.kind) == "player":        # a player with a state team, a league team and a country, captain of two of them
			for lv in [1, 2, 3]:
				Cal.add_member(cc, lv)
			Cal.remove_member(cc, 0, false)
			cc.rep = 80.0
			for lv2 in [1, 3]:
				var mi := Cal.member_index(cc, lv2)
				cc.level = lv2
				cc.user = int(cc.player.mem[mi].team_i)
				Standing.offer_now(cc)
				Standing.accept_cap(cc)
			Cal.point_at_primary(cc)
			Career.start_season(cc)
			Game.career = cc
			Game.save_career()
		if args.get("capoffer", false) or args.get("captain", false):
			Standing.offer_now(cc)
			if args.get("captain", false):
				Standing.accept_cap(cc)
		if args.has("rep") or args.get("country", false) or args.get("sacked", false) or args.get("capoffer", false) or args.get("captain", false):
			Game.save_career()
		if args.get("injure", false):
			var ut: Dictionary = Career.user_team(Game.career)
			var xi_i: Array = Content.default_xi(ut)
			ut.squad[xi_i[1]]["inj"] = {"name": "hamstring strain", "m": 2}
			ut.squad[xi_i[8]]["inj"] = {"name": "back stress fracture", "m": 6}
			Career._note(Game.career, "%s: hamstring strain, out for 2 matches. The assistant coach brings in %s." % [String(ut.squad[xi_i[1]].name), String(ut.squad[Content.default_xi(ut)[10]].name)])
		if args.get("midseason", false):
			var tt: Dictionary = Game.career.t
			for k in 3:
				var f := Tournament.user_fixture(tt)
				if f.is_empty(): break
				var res := Tournament.sim_fixture(tt, f[0], f[1], "L%d" % tt.round, Game.career.levels[Game.career.level])
				Tournament.record(tt, "L", f[0], f[1], res)
				Tournament.advance(tt, Game.career.levels[Game.career.level])
			Game.save_career()
		return
	if kind == "toss":
		Game.cm = Game.new_match_for(args.get("a", 0), args.get("b", 1), {"seed": int(args.get("seed", 12)), "diff": args.get("diff", 1)})
		Game.cm_ctx = {"mode": "quick"}
		return
	if kind == "match":
		var want: String = args.get("role", "")      # "bat" or "bowl": search seeds until the user has that role first
		var m: CricketMatch = null
		for k in 60:
			var mo := {"seed": int(args.get("seed", 12)) + k, "diff": args.get("diff", 1)}
			if args.has("format"):
				mo["format"] = String(args.format)
			m = Game.new_match_for(args.get("a", 0), args.get("b", 1), mo)
			m.toss(true)
			if m.s.phase == "toss":
				m.elect(args.get("elect", "bat"))
			if want == "" or (want == "bat") == m.user_is_batting():
				break
		var n: int = args.get("balls", 0)
		var dev_rng := RandomNumberGenerator.new()
		dev_rng.seed = 4242            # fixed: the audit must see the same content every run
		for i in n:
			if m.s.phase == "break" and i < n - 1:
				m.continue_after_break()
			if m.s.phase != "play":
				break
			m.ai_prepare()
			var inn := m.cur()
			if inn.bowler < 0:
				m.set_bowler(AI.quick_bowler(m, dev_rng))
				if inn.field_stale: m.set_field(AI.quick_field(m))
			m.step_quick()
		if args.get("twoline", false) and not m.cur().log.is_empty():
			# a typical long sentence (two lines at the smallest phone width): the last-ball strip must show all of it
			m.cur().log[m.cur().log.size() - 1]["text"] = "Pearce to Kulkar, good length, a loose one. Kulkar drives through the covers for FOUR!"
		if args.has("assist"):
			m.s.meta["coach"] = true
			m.s.meta["assist"] = bool(args.assist)
		Game.cm = m
		Game.cm_ctx = {"mode": "quick"}

static func after(kind: String, main: Node) -> void:
	await main.get_tree().process_frame
	var scr: Node = _find(main)
	if scr == null:
		scr = main      # result/other screens: button search below walks the whole tree
	match kind:
		"startover":
			scr.m.set_field(scr.m.cur().field)
			scr._close_overlay()
			scr._next()
		"tab_scorecard", "tab_analysis", "tab_records", "tab_achievements", "tab_summary":
			for bb in _buttons(scr):
				if bb.text == kind.substr(4).to_upper():
					bb.pressed.emit()
					break
		"break":
			var mm: CricketMatch = scr.m
			while mm.s.phase == "play":
				mm.ai_prepare()
				var ii := mm.cur()
				if ii.bowler < 0:
					mm.set_bowler(AI.quick_bowler(mm, RandomNumberGenerator.new()))
					if ii.field_stale: mm.set_field(AI.quick_field(mm))
				mm.step_quick()
			scr._show_break()
		"simover":
			scr._toggle_auto()
		"moment_six", "moment_four", "moment_wicket", "moment_fifty":
			var hst: Control = scr.fv.get_parent()
			var tcol := Color(String(scr.m.s.teams[scr.m.cur().bat].c1))
			match kind:
				"moment_six": Moment.show_on(hst, "SIX!", "U. Trivedi", tcol.darkened(0.15), Tok.readable_on(tcol.darkened(0.15)), 110, 3.0, scr.fv, 0.0)
				"moment_four": Moment.show_on(hst, "FOUR!", "U. Trivedi", tcol.darkened(0.3), Tok.readable_on(tcol.darkened(0.3)), 96, 3.0, scr.fv, 0.0)
				"moment_wicket": Moment.show_on(hst, "WICKET!", "D. Ranade  ·  b Bexley", Tok.BTN_DANGER.darkened(0.1), Color.WHITE, 96, 3.0, scr.fv, 0.0)
				_: Moment.show_on(hst, "FIFTY!", "U. TRIVEDI", Tok.GOLD_DARK, Tok.ON_GOLD, 92, 3.0, scr.fv, 0.0)
			await main.get_tree().create_timer(0.5).timeout
		"playercard":
			for bb in _buttons(scr):
				if bb.get_parent() != null and bb.get_parent().get_child_count() > 6 and bb.size.y > 70 and bb.size.x > 500:
					bb.pressed.emit()
					break
		"overdemo14":
			for c in scr.over_row.get_children():
				c.queue_free()
			var kinds := [["Wd", "wide"], ["1", "run"], ["Nb1", "noball"], ["4", "four"], ["Wd", "wide"], ["Wd", "wide"], ["0", "dot"], ["Nb", "noball"], ["6", "six"], ["W", "wicket"], ["Wd", "wide"], ["2", "run"], ["B", "bye"], ["0", "dot"]]
			for d in kinds:
				var bd = scr.BallDot.new()
				bd.sym = d[0]
				bd.kind = d[1]
				scr.over_row.add_child(bd)
			scr.over_title.text = "OVER 9  6/6"
		"overdemo":
			# every ball type in one strip: dot, run, four, six, wicket, wide, no-ball, bye, leg-bye
			for c in scr.over_row.get_children():
				c.queue_free()
			for d in [["0", "dot"], ["2", "run"], ["4", "four"], ["6", "six"], ["W", "wicket"], ["Wd", "wide"], ["Nb1", "noball"], ["B", "bye"]]:
				var bd = scr.BallDot.new()
				bd.sym = d[0]
				bd.kind = d[1]
				scr.over_row.add_child(bd)
			scr.over_title.text = "OVER 4  4/6"
		"card":
			scr._open_card()
		"deadprobe":
			# audit self-test: plants a visible, enabled button that nothing is connected to; the layout audit must report it
			var db := GButton.make("PLANTED DEAD BUTTON", "primary", 24)
			db.position = Vector2(60, 600)
			db.size = Vector2(500, 84)
			(main.screen if main.get("screen") != null else scr).add_child(db)
		"cardstats":
			scr._open_card()
			for _i in 2:
				for bb in _buttons(scr):
					if bb.text == "COMMENTARY" or bb.text == "STATS":
						bb.pressed.emit()
						break
		"commentary":
			scr._open_card()
			for bb in _buttons(scr):
				if bb.text == "COMMENTARY":
					bb.pressed.emit()
					break
		"pause":
			scr._open_pause()
		"odds":
			scr._open_odds()
		"toss_call":
			for bb in _buttons(scr):
				if bb.text == "HEADS":
					bb.pressed.emit()
					break
			await main.get_tree().create_timer(0.55).timeout   # mid-flip
		"toss_done":
			for bb in _buttons(scr):
				if bb.text == "HEADS":
					bb.pressed.emit()
					break
			await main.get_tree().create_timer(2.4).timeout
		"field":
			scr._close_overlay()
			scr._open_plan(false)
		"customfield":
			scr._close_overlay()
			scr._open_plan(false)
			await main.get_tree().process_frame
			for b in _buttons(scr.overlay):
				if String(b.get("text")).begins_with("CUSTOM"):
					b.pressed.emit()
			await main.get_tree().process_frame
			var fvw: FieldView = scr.fv
			fvw.highlight = 3
			fvw.fielders[3].angle = -75.0
			fvw.fielders[3].r = 0.9
			fvw.fielders[3].pos_name = Field.name_for(-75.0, 0.9)
			fvw.edited.emit()
			fvw.queue_redraw()
		"tile6", "tile4":
			FieldView.debug_freeze = float(OS.get_environment("FREEZE") if OS.get_environment("FREEZE") != "" else "0.5")
			scr._close_overlay()
			var want := kind.substr(4)
			for t in _tiles(scr):
				if String(t.title) == want:
					t.pressed.emit()
					return
			for bb in _buttons(scr):
				if bb.text == "BOWL":
					bb.pressed.emit()
					return
	await main.get_tree().create_timer(0.4).timeout

static func _buttons(n: Node) -> Array:
	var out: Array = []
	if n is GButton:
		out.append(n)
	for c in n.get_children():
		out.append_array(_buttons(c))
	return out

static func _tiles(n: Node) -> Array:
	var out: Array = []
	if n is Tile:
		out.append(n)
	for c in n.get_children():
		out.append_array(_tiles(c))
	return out

static func _find(n: Node) -> Node:
	if n.has_method("_close_overlay"):
		return n
	for c in n.get_children():
		var r := _find(c)
		if r:
			return r
	return null
