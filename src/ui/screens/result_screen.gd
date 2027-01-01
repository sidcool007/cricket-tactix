extends Control

var m: CricketMatch
var info: Dictionary

func setup(a: Dictionary) -> void:
	m = Game.cm
	info = a
	if m == null or m.s.result.is_empty():
		Game.go("menu", {}, false)
		return
	var f := Frame.build(self, "Full Time", false, 9)
	if info.get("won", false):
		get_tree().create_timer(0.35).timeout.connect(func():
			if is_inside_tree():
				Confetti.burst(self, Vector2(360, 300), 90, true)
				Sfx.play("cheer"))
	var body: VBoxContainer = f.body
	var content := UI.vbox([], 10)
	var page := UI.scroll(content)
	body.add_child(page)
	var r: Dictionary = m.s.result
	var ctx: Dictionary = info.get("ctx", {})
	var won: bool = info.get("won", false)
	var user: int = m.s.user
	# --- hero banner
	var win_side: int = int(r.get("winner", user)) if r.type == "win" else user
	var win_col := Color(String(m.team(win_side).c1))
	var hero := UI.panel(null, Color(Tok.SURFACE, 0.94).lerp(Color(win_col, 0.94), 0.22 if won else 0.08), 18, 14, won_color(won, r))
	var hv := UI.vbox([], 6)
	hero.add_child(hv)
	var head_txt := "VICTORY" if won else ("MATCH TIED" if r.type == "tie" else ("MATCH DRAWN" if r.type == "draw" else "DEFEAT"))
	var hc := Tok.GOLD if won else (Tok.WARN if (r.type == "tie" or r.type == "draw") else Tok.DANGER)
	hv.add_child(UI.label(head_txt, 72, hc, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var rt := UI.label(String(r.text), 24, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.custom_minimum_size = Vector2(300, 0)
	hv.add_child(rt)
	var sc := UI.hbox([], 10)
	for side in 2:
		var tm: Dictionary = m.team(side)
		var nl := UI.label(String(tm.name).to_upper(), 20, Tok.TEXT, "display")
		nl.clip_text = true
		var blk := UI.hbox([Crest.make(tm, 44), UI.vbox([nl, UI.label(Game._score_text(m, side), 40, Tok.GOLD_LIGHT, "display"), UI.label(_overs_line(side), 16, Tok.TEXT_2, "bold")], -4)], 10)
		blk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blk.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(blk)
	hv.add_child(sc)
	content.add_child(hero)
	# --- XP strip + tabbed detail (Summary / Scorecard / Analysis)
	content.add_child(_xp_strip())
	var tab_row := UI.hbox([], 8)
	content.add_child(tab_row)
	var tab_holder := UI.vbox([], 0)
	content.add_child(tab_holder)
	var builders := [["SUMMARY", Callable(self, "_tab_summary")], ["SCORECARD", Callable(self, "_tab_scorecard")], ["ANALYSIS", Callable(self, "_tab_analysis")]]
	var tab_btns: Array = []
	var open_tab := func(i: int) -> void:
		for c in tab_holder.get_children():
			c.queue_free()
		for k in tab_btns.size():
			tab_btns[k].selected = k == i
		tab_holder.add_child(builders[i][1].call())
	for i in builders.size():
		var tb := GButton.make(builders[i][0], "tab", 20)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, UI.TOUCH)
		var ii: int = i
		tb.pressed.connect(func(): open_tab.call(ii))
		tab_row.add_child(tb)
		tab_btns.append(tb)
	open_tab.call(0)
	# --- actions
	var act := UI.hbox([], 10)
	body.add_child(act)
	var mode: String = ctx.get("mode", "quick")
	var main_btn: GButton
	match mode:
		"tournament":
			main_btn = GButton.make("CONTINUE", "primary", 28)
			main_btn.pressed.connect(func(): _leave("tournament"))
		"scenario":
			main_btn = GButton.make("CHALLENGES", "primary", 24)
			main_btn.pressed.connect(func(): _leave("challenges"))
			var retry := GButton.make("RETRY", "secondary", 24)
			retry.custom_minimum_size = Vector2(0, 64)
			retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			retry.pressed.connect(func():
				var sc2: Dictionary = info.get("scenario", {})
				if not sc2.is_empty():
					Game.cm = null
					Game.start_scenario(sc2))
			act.add_child(retry)
		_:
			main_btn = GButton.make("PLAY AGAIN", "primary", 26)
			main_btn.pressed.connect(func(): _leave("setup", {"mode": "quick", "rematch": true}))
	main_btn.custom_minimum_size = Vector2(0, 72)
	main_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(main_btn)
	var menu := GButton.make("MAIN MENU", "secondary", 24)
	menu.custom_minimum_size = Vector2(0, 72)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.pressed.connect(func(): _leave("menu"))
	act.add_child(menu)
	Sfx.music_stop(0.6)
	Sfx.crowd_stop()
	Sfx.play("win" if won else "lose")
	Haptics.play("win" if won else "lose")

func won_color(won: bool, r: Dictionary) -> Color:
	return Tok.GOLD_DARK if won else (Tok.WARN if (r.type == "tie" or r.type == "draw") else Tok.DIVIDER)

func _mom_line(mom: Dictionary) -> String:
	var tot_r := 0
	var tot_b := 0
	var wk := 0
	var wr := 0
	for n in m.s.inn:
		if n.so or n.synthetic:
			continue
		if n.bat == mom.side:
			tot_r += n.bc[mom.i].runs
			tot_b += n.bc[mom.i].balls
		if n.bowl == mom.side:
			wk += n.wc[mom.i].wkts
			wr += n.wc[mom.i].runs
	var parts: Array = []
	if tot_b > 0:
		parts.append("%d (%d)" % [tot_r, tot_b])
	if wk > 0 or wr > 0:
		parts.append("%d/%d" % [wk, wr])
	return "  ".join(parts)

func _leave(dst: String, args: Dictionary = {}) -> void:
	Game.clear_stack()
	Game.go(dst, args, false)

func _wrapped(t: String, size: int) -> Label:
	var l := UI.label(t, size, Tok.TEXT, "bold")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l

func _overs_line(side: int) -> String:
	var parts: Array = []
	for n in m.s.inn:
		if n.synthetic or n.so or n.bat != side:
			continue
		parts.append("%s ov" % m.over_text(n.balls))
	return " + ".join(parts)

func _highlights() -> String:
	## Derived only from the stored innings records: top scorer and best bowling figures.
	var best_bat := {}
	var best_bowl := {}
	for n in m.s.inn:
		if n.synthetic or n.so:
			continue
		for i in 11:
			var bc: Dictionary = n.bc[i]
			if bc.balls > 0 and (best_bat.is_empty() or bc.runs > best_bat.runs or (bc.runs == best_bat.runs and bc.balls < best_bat.balls)):
				best_bat = {"p": m.s.teams[n.bat].xi[i], "runs": bc.runs, "balls": bc.balls}
			var wc: Dictionary = n.wc[i]
			if wc.balls > 0 and (best_bowl.is_empty() or wc.wkts > best_bowl.w or (wc.wkts == best_bowl.w and wc.runs < best_bowl.r)):
				best_bowl = {"p": m.s.teams[n.bowl].xi[i], "w": wc.wkts, "r": wc.runs}
	var out: Array = []
	if not best_bat.is_empty():
		out.append("Top scorer: %s %d (%d)" % [Pl.short_name(best_bat.p), best_bat.runs, best_bat.balls])
	if not best_bowl.is_empty():
		out.append("Best bowling: %s %d/%d" % [Pl.short_name(best_bowl.p), best_bowl.w, best_bowl.r])
	return "\n".join(out)

# ------------------------------------------------------------------------------ tabs
func _card(child: Control, border: Color = Tok.DIVIDER) -> Control:
	return UI.panel(child, Color(Tok.SURFACE, 0.94), 14, 10, border)

func _xp_strip() -> Control:
	var xp: int = info.get("xp", 0)
	var lv: Dictionary = Game.level_info()
	var bar := MenuXp.new()
	bar.frac = float(lv.xp) / float(lv.need)
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := "+%d XP" % xp if xp > 0 else "PRACTICE  ·  NO XP"
	if info.get("level_up", false):
		head += "   ·   LEVEL UP!  LV %d" % lv.level
		var fresh := Trails.unlocked_between(int(info.get("level_before", lv.level - 1)), int(lv.level))
		if not fresh.is_empty():
			head += "   ·   NEW: %s trail" % String(fresh[0].name).to_upper()
		get_tree().create_timer(0.9).timeout.connect(func():
			if is_inside_tree():
				Sfx.play("levelup")
				Haptics.play("milestone"))
	var col := UI.vbox([UI.hbox([UI.label(head, 20, Tok.GOLD_LIGHT, "display"), UI.spacer(), UI.label("LV %d  ·  %s" % [lv.level, String(lv.title).to_upper()], 16, Tok.TEXT_2, "bold")], 8), bar], 6)
	return _card(col, Tok.GOLD_DARK if info.get("level_up", false) else Tok.DIVIDER)

class MenuXp extends Control:
	var frac := 0.0
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), Tok.GOLD)

class Worm extends Control:
	## Runs after each over for both innings: the shape of the match at a glance (drawn from the stored ball record only).
	var series: Array = []      # [{"pts": [cumulative runs after each over], "col": Color, "label": String}]
	var max_overs := 20
	func _draw() -> void:
		var f := Tok.font("bold")
		var left := 6.0
		var bottom := size.y - 30.0
		var top := 24.0
		var hi := 10.0
		for sr in series:
			for v in sr.pts:
				hi = maxf(hi, float(v))
		hi = ceilf(hi / 20.0) * 20.0
		for g in 4:
			var y: float = bottom - (bottom - top) * g / 3.0
			draw_line(Vector2(left, y), Vector2(size.x - 6.0, y), Color(1, 1, 1, 0.10 if g > 0 else 0.25), 1.0)
		draw_string(f, Vector2(left, size.y - 6.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT, Tok.TEXT_2)
		draw_string(f, Vector2(size.x - 120.0, size.y - 6.0), "%d overs" % max_overs, HORIZONTAL_ALIGNMENT_RIGHT, 114.0, UI.MIN_FONT, Tok.TEXT_2)
		draw_string(f, Vector2(left + 6.0, top - 4.0), "%d" % int(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, UI.MIN_FONT, Tok.TEXT_2)
		for sr in series:
			var pl := PackedVector2Array([Vector2(left, bottom)])
			for i in sr.pts.size():
				pl.append(Vector2(left + (size.x - 12.0) * float(i + 1) / float(max_overs), bottom - (bottom - top) * float(sr.pts[i]) / hi))
			if pl.size() >= 2:
				draw_polyline(pl, sr.col, 4.0, true)
				draw_circle(pl[pl.size() - 1], 6.0, sr.col)

func _worm_card() -> Control:
	var w := Worm.new()
	w.custom_minimum_size = Vector2(0, 230)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.max_overs = maxi(int(m.s.inn[0].rules.overs), 1)
	var legend := UI.hbox([], 16)
	for inn in m.s.inn:
		if inn.synthetic or inn.so or inn.overs.is_empty():
			continue
		var pts: Array = []
		var run := 0
		for ov in inn.overs:
			if ov.is_empty():
				continue
			for b in ov:
				run += int(b.runs)
			pts.append(run)
		var tm: Dictionary = m.team(inn.bat)
		var col := Color(tm.c1).lightened(0.25)
		w.series.append({"pts": pts, "col": col})
		w.max_overs = maxi(w.max_overs, pts.size())          # a Test innings is not limited to a set number of overs
		legend.add_child(UI.label("%s %d/%d" % [tm.abbr, inn.runs, inn.wkts], 20, col, "bold"))
	if w.series.is_empty():
		return null
	return _card(UI.vbox([UI.label("RUNS OVER THE MATCH", 16, Tok.GOLD, "bold"), legend, w], 4))

func _tab_summary() -> Control:
	var r: Dictionary = m.s.result
	var ctx: Dictionary = info.get("ctx", {})
	var left := UI.vbox([], 10)
	var mom: Dictionary = r.get("mom", {})
	if not mom.is_empty():
		var p: Dictionary = m.team(mom.side).xi[mom.i]
		var mom_av := Avatar.make(p, m.team(mom.side), 104.0, "bare" if String(p.get("role", "BAT")) == "BOWL" else "cap")
		mom_av.ring = Tok.GOLD
		var mom_txt := UI.vbox([UI.label("PLAYER OF THE MATCH", 16, Tok.GOLD, "bold"), UI.label(String(p.name).to_upper(), 30, Tok.TEXT, "display"),
			UI.label("%s  ·  %s" % [m.team(mom.side).name, _mom_line(mom)], 18, Tok.TEXT_2, "bold")], 2)
		mom_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_child(_card(UI.hbox([mom_av, mom_txt], 14)))
	var hl := _highlights()
	if hl != "":
		left.add_child(_card(UI.vbox([UI.label("MATCH HIGHLIGHTS", 16, Tok.GOLD, "bold"), _wrapped(hl, 19)], 2)))
	var worm := _worm_card()
	if worm != null:
		left.add_child(worm)
	if ctx.get("mode", "") == "scenario":
		var st: int = info.get("stars", 0)
		left.add_child(_card(UI.vbox([UI.label("CHALLENGE", 16, Tok.GOLD, "bold"),
			UI.label(String(info.get("scenario", {}).get("title", "")).to_upper(), 28, Tok.TEXT, "display"),
			Stars.make(st, 3, 40.0), UI.label("Challenge complete!" if st > 0 else "Not quite. Try again.", 19, Tok.TEXT_2, "bold")], 4)))
	var newly: Array = info.get("newly", [])
	if not newly.is_empty():
		var av := UI.vbox([UI.label("ACHIEVEMENTS UNLOCKED", 16, Tok.GOLD, "bold")], 4)
		for id in newly:
			var al := UI.label(Game.ACHIEVEMENTS[id][0] + "  -  " + Game.ACHIEVEMENTS[id][1], 17, Tok.TEXT, "bold")
			al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			al.custom_minimum_size = Vector2(300, 0)
			av.add_child(al)
		left.add_child(_card(av, Tok.GOLD))
		Sfx.play("coin")
	return left

func _tab_scorecard() -> Control:
	var right := UI.vbox([], 6)
	var holder := UI.vbox([], 0)
	var tabs := UI.hbox([], 8)
	var btns: Array = []
	var st := {"i": 0, "comm": false}
	var show := func(i: int) -> void:
		st.i = i
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(CommentaryView.build(m, i) if st.comm else ScorecardView.build(m, i))
	for i in m.s.inn.size():
		if m.s.inn[i].synthetic:
			continue
		var b := GButton.make(String(m.team(m.s.inn[i].bat).abbr) + (" · SUPER OVER" if m.s.inn[i].so else ""), "tab", 19)
		b.custom_minimum_size = Vector2(130, UI.TOUCH)
		var ii: int = i
		b.pressed.connect(func():
			for x in btns: x[1].selected = x[0] == ii
			show.call(ii))
		tabs.add_child(b)
		btns.append([i, b])
	var mode := GButton.make("COMMENTARY", "secondary", 19)
	mode.custom_minimum_size = Vector2(190, UI.TOUCH)
	mode.pressed.connect(func():
		st.comm = not st.comm
		mode.text = "SCORECARD" if st.comm else "COMMENTARY"
		show.call(st.i))
	tabs.add_child(UI.spacer())
	tabs.add_child(mode)
	right.add_child(tabs)
	right.add_child(UI.panel(holder, Color(Tok.SURFACE, 0.94), 12))
	if not btns.is_empty():
		btns[0][1].selected = true
		show.call(btns[0][0])
	return right

## Analysis is derived only from stored records (innings cards, over lists, per-intent counters); it never feeds back into the engine.
func _tab_analysis() -> Control:
	var out := UI.vbox([], 10)
	var user: int = m.s.user
	# most productive intent (batting)
	var ist: Dictionary = m.s.hist.get("ist", {})
	var best_k := ""
	var best_rpb := -1.0
	var rows := UI.vbox([], 4)
	for k in ["1", "2", "3", "4", "6"]:
		if not ist.has(k):
			continue
		var row: Array = ist[k]
		if row[0] <= 0:
			continue
		var rpb := float(row[1]) / float(row[0])
		if row[0] >= 3 and rpb > best_rpb:
			best_rpb = rpb
			best_k = k
		rows.add_child(UI.label("%s   ·   %d balls   ·   %d runs   ·   %.2f per ball   ·   %d out" % [k, row[0], row[1], rpb, row[2]], 17, Tok.TEXT, "bold"))
	if best_k != "":
		out.add_child(_card(UI.vbox([UI.label("MOST PRODUCTIVE INTENT", 16, Tok.GOLD, "bold"),
			UI.label("%s  ·  %.2f runs a ball" % [best_k, best_rpb], 30, Tok.TEXT, "display"), rows], 4), Tok.GOLD_DARK))
	else:
		out.add_child(_card(UI.label("No batting record for this match.", 18, Tok.TEXT_2, "body")))
	# turning point: the most expensive over of the match, from the side that gained from it
	var tp := {"runs": -1, "txt": ""}
	for n in m.s.inn:
		if n.synthetic or n.so:
			continue
		for oi in n.overs.size():
			var tot := 0
			for bl in n.overs[oi]:
				tot += int(bl.runs)
			if tot > tp.runs:
				tp = {"runs": tot, "txt": "Over %d of %s innings went for %d runs." % [oi + 1, Pl.poss(String(m.team(n.bat).name)), tot], "bat": n.bat}
	if tp.runs >= 10:
		var good: bool = tp.bat == user
		out.add_child(_card(UI.vbox([UI.label("TURNING POINT", 16, Tok.GOLD, "bold"), _wrapped(tp.txt + (" The momentum was yours." if good else " That over swung it against you."), 20)], 4)))
	# best batting / bowling for the user's side
	var bb := {}
	var bw := {}
	for n in m.s.inn:
		if n.synthetic or n.so:
			continue
		for i in 11:
			if n.bat == user and n.bc[i].balls > 0 and (bb.is_empty() or n.bc[i].runs > bb.runs):
				bb = {"p": m.s.teams[user].xi[i], "runs": n.bc[i].runs, "balls": n.bc[i].balls, "f": n.bc[i].fours, "s": n.bc[i].sixes}
			if n.bowl == user and n.wc[i].balls > 0 and (bw.is_empty() or n.wc[i].wkts > bw.w or (n.wc[i].wkts == bw.w and n.wc[i].runs < bw.r)):
				bw = {"p": m.s.teams[user].xi[i], "w": n.wc[i].wkts, "r": n.wc[i].runs, "balls": n.wc[i].balls}
	var pair := UI.hbox([], 10)
	if not bb.is_empty():
		var c1 := _card(UI.vbox([UI.label("BEST BATTING", 16, Tok.GOLD, "bold"), UI.label(Pl.short_name(bb.p).to_upper(), 22, Tok.TEXT, "display"),
			UI.label("%d (%d)  ·  %d x4  %d x6" % [bb.runs, bb.balls, bb.f, bb.s], 18, Tok.TEXT_2, "bold")], 2))
		c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(c1)
	if not bw.is_empty():
		var c2 := _card(UI.vbox([UI.label("BEST BOWLING", 16, Tok.GOLD, "bold"), UI.label(Pl.short_name(bw.p).to_upper(), 22, Tok.TEXT, "display"),
			UI.label("%d/%d  ·  %s ov" % [bw.w, bw.r, UI.overs_text(bw.balls)], 18, Tok.TEXT_2, "bold")], 2))
		c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(c2)
	out.add_child(pair)
	out.add_child(AnalysisView.build(m, Callable(self, "_card")))
	return out
