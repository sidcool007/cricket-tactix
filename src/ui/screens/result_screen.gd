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
				Confetti.burst(self, Vector2(360, 330), 120)
				Sfx.play("cheer"))
	var body: VBoxContainer = f.body
	var r: Dictionary = m.s.result
	var ctx: Dictionary = info.get("ctx", {})
	var won: bool = info.get("won", false)
	var user: int = m.s.user
	# --- hero banner
	var hero := UI.panel(null, Color(Tok.SURFACE, 0.94), 18, 14, won_color(won, r))
	var hv := UI.vbox([], 6)
	hero.add_child(hv)
	var head_txt := "VICTORY" if won else ("MATCH TIED" if r.type == "tie" else "DEFEAT")
	var hc := Tok.GOLD if won else (Tok.WARN if r.type == "tie" else Tok.DANGER)
	hv.add_child(UI.label(head_txt, 60, hc, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var rt := UI.label(String(r.text), 24, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.custom_minimum_size = Vector2(300, 0)
	hv.add_child(rt)
	var sc := UI.hbox([], 10)
	for side in 2:
		var tm: Dictionary = m.team(side)
		var nl := UI.label(String(tm.name).to_upper(), 20, Tok.TEXT, "display")
		nl.clip_text = true
		var blk := UI.hbox([Crest.make(tm, 44), UI.vbox([nl, UI.label(Game._score_text(m, side), 28, Tok.GOLD_LIGHT, "display")], -4)], 10)
		blk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		blk.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(blk)
	hv.add_child(sc)
	body.add_child(hero)
	# --- middle: MoM + highlights
	var mid := UI.vbox([], 10)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(mid)
	var left := UI.vbox([], 10)
	mid.add_child(left)
	var mom: Dictionary = r.get("mom", {})
	if not mom.is_empty():
		var p: Dictionary = m.team(mom.side).xi[mom.i]
		left.add_child(UI.panel(UI.vbox([UI.label("PLAYER OF THE MATCH", 15, Tok.GOLD, "bold"), UI.label(String(p.name).to_upper(), 30, Tok.TEXT, "display"),
			UI.label("%s  ·  %s" % [m.team(mom.side).name, _mom_line(mom)], 18, Tok.TEXT_2, "bold")], 2), Color(Tok.SURFACE, 0.94), 14))
	if ctx.get("mode", "") == "scenario":
		var st: int = info.get("stars", 0)
		left.add_child(UI.panel(UI.vbox([UI.label("CHALLENGE", 15, Tok.GOLD, "bold"),
			UI.label(String(info.get("scenario", {}).get("title", "")).to_upper(), 28, Tok.TEXT, "display"),
			Stars.make(st, 3, 40.0), UI.label("Challenge complete!" if st > 0 else "Not quite. Try again.", 19, Tok.TEXT_2, "bold")], 4), Color(Tok.SURFACE, 0.94), 14))
	var newly: Array = info.get("newly", [])
	if not newly.is_empty():
		var av := UI.vbox([UI.label("ACHIEVEMENTS UNLOCKED", 15, Tok.GOLD, "bold")], 4)
		for id in newly:
			var al := UI.label(Game.ACHIEVEMENTS[id][0] + "  -  " + Game.ACHIEVEMENTS[id][1], 17, Tok.TEXT, "bold")
			al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			al.custom_minimum_size = Vector2(300, 0)
			av.add_child(al)
		left.add_child(UI.panel(av, Color(Tok.SURFACE, 0.94), 14, 10, Tok.GOLD))
		Sfx.play("coin")
	var right := UI.vbox([], 6)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder := UI.vbox([], 0)
	var scr := UI.scroll(holder)
	var tabs := UI.hbox([], 8)
	var btns: Array = []
	var show := func(i: int) -> void:
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(ScorecardView.build(m, i))
	for i in m.s.inn.size():
		if m.s.inn[i].synthetic:
			continue
		var b := GButton.make(String(m.team(m.s.inn[i].bat).abbr) + (" · SUPER OVER" if m.s.inn[i].so else ""), "tab", 19)
		b.custom_minimum_size = Vector2(110, 48)
		var ii: int = i
		b.pressed.connect(func():
			for x in btns: x[1].selected = x[0] == ii
			show.call(ii))
		tabs.add_child(b)
		btns.append([i, b])
	right.add_child(tabs)
	var spn := UI.panel(scr, Color(Tok.SURFACE, 0.94), 12)
	spn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spn)
	scr.custom_minimum_size = Vector2(0, 260)
	mid.add_child(right)
	if not btns.is_empty():
		btns[0][1].selected = true
		show.call(btns[0][0])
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
	Sfx.play("win" if won else "groan")
	if won:
		_confetti()

func won_color(won: bool, r: Dictionary) -> Color:
	return Tok.GOLD_DARK if won else (Tok.WARN if r.type == "tie" else Tok.DIVIDER)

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

func _confetti() -> void:
	var cp := CPUParticles2D.new()
	cp.emitting = true
	cp.one_shot = true
	cp.amount = 90
	cp.lifetime = 2.6
	cp.explosiveness = 0.8
	cp.position = Vector2(360, -10)
	cp.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cp.emission_rect_extents = Vector2(340, 4)
	cp.direction = Vector2(0, 1)
	cp.spread = 20.0
	cp.gravity = Vector2(0, 420)
	cp.initial_velocity_min = 80.0
	cp.initial_velocity_max = 220.0
	cp.scale_amount_min = 4.0
	cp.scale_amount_max = 8.0
	cp.color_ramp = null
	cp.color = Tok.GOLD
	cp.angular_velocity_min = -180.0
	cp.angular_velocity_max = 180.0
	add_child(cp)
