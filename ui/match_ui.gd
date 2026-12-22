extends Control
## Match screen: scoreboard, ground, control panel. Reads engine state for display and sends
## inputs through the normal engine API; it never mutates match state itself.
## Control dial: full (every ball) | stance (AI plays on with your stance until it needs you) | sim.

const T = preload("res://ui/theme.gd")
const S = preload("res://ui/settings.gd")
const Sfx = preload("res://ui/sfx.gd")
const FieldView = preload("res://ui/field_view.gd")
const CaptainAI = preload("res://engine/ai/captain_ai.gd")
const Auto = preload("res://engine/ai/auto_play.gd")
const Scorecard = preload("res://engine/stats/scorecard.gd")
const Checkpoint = preload("res://engine/persistence/checkpoint.gd")

signal exit_requested
signal rematch_requested
signal input_ready(payload)
signal resume_pressed

const SAVE_PATH := "user://match_autosave.ctx"

var e                      # MatchEngine
var user := 0              # team index the player controls
var mode := "full"         # full | stance | sim
var stance := "balanced"
var ais: Array = []
var hint_ai
var difficulty := "normal"
var hint_on := false
var my_plan := {"d": "", "l": "stump", "m": "standard", "f": "balanced"}
var _plan_ai := {}         # opposition plan while the player is batting
var _busy := false
var _pause_req := false
var _waiting := ""         # intent | plan | bowler | innings | resume | ""
var _quit := false
var _intent_btns := {}
var _delivery_box: HFlowContainer
var _field_btn: Button
var _line_btns := {}
var _mode_btns := {}
var _dial_btns := {}
var _stance_btns := {}

var fv
var score_lbl: Label
var detail_lbl: Label
var chase_lbl: Label
var phase_chip: PanelContainer
var field_chip: PanelContainer
var role_chip: PanelContainer
var part_lbl: Label
var bat_lbl: Label
var bowl_lbl: Label
var bowl_sub: Label
var over_row: HBoxContainer
var comm_box: VBoxContainer
var _comm_log: Array = []
var banner: Label
var pressure_bar: ProgressBar
var hint_lbl: Label
var tip_btn: Button
var stack := {}
var _overlay: Control
var _over_chips: Array = []


func setup(engine, user_team: int, diff: String, start_mode := "full") -> void:
	e = engine
	user = user_team
	difficulty = diff
	mode = start_mode
	var seed_v: int = int(e.seed_value)
	ais = [CaptainAI.new(seed_v + 11, diff), CaptainAI.new(seed_v + 12, diff)]
	ais[user] = CaptainAI.new(seed_v + 13, "normal", stance)
	hint_ai = CaptainAI.new(seed_v + 14, "hard")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_refresh()
	_drive()


func _exit_tree() -> void:
	_quit = true
	input_ready.emit({"auto": true})
	resume_pressed.emit()


# ------------------------------------------------------------------ layout

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = T.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ins: Dictionary = T.safe_insets(get_viewport())
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 12 + int(ins[s]))
	add_child(m)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	m.add_child(root)
	root.add_child(_build_top())
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mid)
	mid.add_child(_build_field())
	var cp := T.panel(10)
	root.add_child(cp)
	cp.add_child(_build_controls())


func _build_top() -> Control:
	var p := T.panel(10)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var back := Button.new()
	back.text = "II"
	back.tooltip_text = "Pause"
	back.custom_minimum_size = Vector2(56, 56)
	T.style_button(back, T.PANEL_HI)
	back.add_theme_font_size_override("font_size", 22)
	back.pressed.connect(_show_pause)
	h.add_child(back)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", -2)
	var l1 := HBoxContainer.new()
	l1.add_theme_constant_override("separation", 16)
	score_lbl = T.label("", 38, T.TEXT, true)
	l1.add_child(score_lbl)
	detail_lbl = T.label("", 19, T.MUTED)
	detail_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l1.add_child(detail_lbl)
	sv.add_child(l1)
	chase_lbl = T.label("", 18, T.GOLD, true)
	sv.add_child(chase_lbl)
	h.add_child(sv)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	var dial := HBoxContainer.new()
	dial.add_theme_constant_override("separation", 6)
	for k in [["full", "Every ball"], ["stance", "Stance"], ["sim", "Sim"]]:
		var db := Button.new()
		db.text = k[1]
		db.custom_minimum_size = Vector2(112, 52)
		db.pressed.connect(_set_mode.bind(k[0]))
		_dial_btns[k[0]] = db
		dial.add_child(db)
	h.add_child(dial)
	role_chip = T.chip("YOU BAT", T.GOLD)
	phase_chip = T.chip("POWERPLAY", T.ACCENT)
	var sc := Button.new()
	sc.text = "Scorecard"
	sc.custom_minimum_size = Vector2(130, 56)
	T.style_button(sc, T.PANEL_HI)
	sc.pressed.connect(_show_scorecard)
	h.add_child(sc)
	return p


func _build_left() -> Control:
	var p := T.panel(10, Color(0.094, 0.137, 0.176, 0.88), 14)
	p.custom_minimum_size.x = 232
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	v.add_child(T.label("BATTING", 13, T.MUTED))
	bat_lbl = T.label("", 17, T.TEXT)
	v.add_child(bat_lbl)
	v.add_child(HSeparator.new())
	v.add_child(T.label("BOWLING", 13, T.MUTED))
	bowl_lbl = T.label("", 20, T.TEXT)
	v.add_child(bowl_lbl)
	bowl_sub = T.label("", 13, T.MUTED)
	bowl_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(bowl_sub)
	v.add_child(HSeparator.new())
	part_lbl = T.label("", 16, T.MUTED)
	v.add_child(part_lbl)
	return p


func _build_field() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.clip_contents = true
	fv = FieldView.new()
	fv.set_script(FieldView)
	fv.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(fv)
	banner = T.label("", 72, T.TEXT, true)
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.modulate.a = 0.0
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	c.add_child(banner)
	var tap := Control.new()
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	tap.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			fv.skip())
	c.add_child(tap)
	field_chip = T.chip("", T.ACCENT, 15)
	field_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lp := _build_left()
	lp.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lp.position = Vector2(8, 8)
	c.add_child(lp)
	var rp := _build_right()
	rp.anchor_left = 1.0
	rp.anchor_right = 1.0
	rp.offset_left = -240.0
	rp.offset_right = -8.0
	rp.offset_top = 8.0
	c.add_child(rp)
	return c


func _build_right() -> Control:
	var p := T.panel(10, Color(0.094, 0.137, 0.176, 0.88), 14)
	p.custom_minimum_size.x = 232
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	chips.add_child(role_chip)
	chips.add_child(phase_chip)
	chips.add_child(field_chip)
	v.add_child(chips)
	v.add_child(T.label("THIS OVER", 13, T.MUTED))
	over_row = HBoxContainer.new()
	over_row.add_theme_constant_override("separation", 6)
	v.add_child(over_row)
	v.add_child(HSeparator.new())
	v.add_child(T.label("PRESSURE", 13, T.MUTED))
	pressure_bar = ProgressBar.new()
	pressure_bar.max_value = 1.0
	pressure_bar.show_percentage = false
	pressure_bar.custom_minimum_size.y = 16
	pressure_bar.add_theme_stylebox_override("background", T.box(T.PANEL_HI, 8))
	pressure_bar.add_theme_stylebox_override("fill", T.box(T.GOLD, 8))
	v.add_child(pressure_bar)
	v.add_child(HSeparator.new())
	v.add_child(T.label("COMMENTARY", 13, T.MUTED))
	comm_box = VBoxContainer.new()
	comm_box.add_theme_constant_override("separation", 4)
	comm_box.custom_minimum_size.x = 210
	v.add_child(comm_box)
	return p


func _build_controls() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	# centre: stack of state panels
	var host := VBoxContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(host)
	hint_lbl = T.label("", 17, T.GOLD)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	host.add_child(hint_lbl)
	stack.intent = _build_intent_box()
	stack.plan = _build_plan_box()
	stack.auto = _build_auto_box()
	stack.list = VBoxContainer.new()
	stack.msg = VBoxContainer.new()
	for k in stack:
		host.add_child(stack[k])
		stack[k].visible = false
	# right: coach hint toggle
	tip_btn = Button.new()
	tip_btn.toggle_mode = true
	tip_btn.text = "Coach\nhint"
	tip_btn.custom_minimum_size = Vector2(96, 96)
	T.style_button(tip_btn, T.PANEL_HI)
	tip_btn.toggled.connect(func(on: bool) -> void:
		hint_on = on
		_update_hint())
	h.add_child(tip_btn)
	S.load_all()
	tip_btn.button_pressed = S.coach_default
	return h


func _build_intent_box() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	for i in [1, 2, 3, 4, 6]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(110, 104)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		T.style_button(b, T.INTENT_COL[i].darkened(0.55), T.TEXT, 20)
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_theme_constant_override("separation", 0)
		var num := T.label(str(i), 44, T.TEXT, true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(num)
		var ds := T.label(T.INTENT_DESC[i], 14, T.INTENT_COL[i].lightened(0.45))
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(ds)
		b.add_child(vb)
		b.pressed.connect(func() -> void: _submit({"intent": i}))
		_intent_btns[i] = b
		hb.add_child(b)
	return hb


func _build_plan_box() -> Control:
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	outer.add_child(v)
	_delivery_box = HFlowContainer.new()
	_delivery_box.add_theme_constant_override("h_separation", 8)
	_delivery_box.add_theme_constant_override("v_separation", 8)
	_delivery_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 12)
	drow.add_child(_delivery_box)
	v.add_child(drow)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	for spec in [["l", T.LINE_NAME, _line_btns], ["m", T.MODE_NAME, _mode_btns]]:
		var seg := HBoxContainer.new()
		seg.add_theme_constant_override("separation", 4)
		seg.add_child(T.label("LINE" if spec[0] == "l" else "PLAN", 12, T.MUTED))
		for key in spec[1]:
			var b := Button.new()
			b.text = spec[1][key]
			b.custom_minimum_size = Vector2(0, 52)
			b.pressed.connect(_pick_plan.bind(spec[0], key))
			spec[2][key] = b
			seg.add_child(b)
		row.add_child(seg)
	_field_btn = Button.new()
	_field_btn.custom_minimum_size = Vector2(190, 52)
	T.style_button(_field_btn, T.PANEL_HI, T.TEXT, 12)
	_field_btn.pressed.connect(_show_field_preview)
	_field_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	drow.add_child(_field_btn)
	var go := Button.new()
	go.text = "BOWL"
	go.custom_minimum_size = Vector2(140, 56)
	go.add_theme_font_size_override("font_size", 26)
	T.style_button(go, Color("1f8f6b"))
	go.custom_minimum_size = Vector2(150, 120)
	go.size_flags_vertical = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func() -> void: _submit({"plan": my_plan.duplicate()}))
	outer.add_child(go)
	return outer


func _build_auto_box() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.add_child(T.label("STANCE", 13, T.MUTED))
	for k in [["defend", "Defend"], ["balanced", "Balanced"], ["attack", "Attack"]]:
		var b := Button.new()
		b.text = k[1]
		b.custom_minimum_size = Vector2(120, 64)
		b.pressed.connect(_set_stance.bind(k[0]))
		_stance_btns[k[0]] = b
		hb.add_child(b)
	var pb := Button.new()
	pb.name = "PlayPause"
	pb.custom_minimum_size = Vector2(190, 64)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_font_size_override("font_size", 24)
	pb.pressed.connect(_toggle_play)
	hb.add_child(pb)
	return hb


# ------------------------------------------------------------------ helpers

func _sr(runs: int, balls: int) -> String:
	return "-" if balls == 0 else "%.0f" % (float(runs) * 100.0 / float(balls))


func _nm(id: String) -> String:
	if id == "":
		return "-"
	var n: String = e.player(id).name
	var parts := n.split(" ")
	return "%s. %s" % [parts[0].substr(0, 1), parts[parts.size() - 1]] if parts.size() > 1 else n


func _ini(id: String) -> String:
	if id == "":
		return ""
	var parts: PackedStringArray = String(e.player(id).name).split(" ")
	return (parts[0].substr(0, 1) + parts[parts.size() - 1].substr(0, 1)).to_upper() if parts.size() > 1 else parts[0].substr(0, 2).to_upper()


func _overs(balls: int) -> String:
	return "%d.%d" % [balls / 6, balls % 6]


func _user_batting() -> bool:
	return e.bat_team == user


func _show(which: String) -> void:
	for k in stack:
		stack[k].visible = (k == which)


func _set_mode(m: String) -> void:
	mode = m
	if m == "sim":
		_pause_req = false
	_waiting_release()
	_refresh()


func _waiting_release() -> void:
	if _waiting in ["intent", "plan", "bowler"] and mode != "full":
		input_ready.emit({"auto": true})
	elif _waiting == "resume":
		resume_pressed.emit()


func _set_stance(s: String) -> void:
	stance = s
	ais[user].set_stance(s)
	_refresh_dial()


func _toggle_play() -> void:
	if _waiting == "resume":
		_pause_req = false
		resume_pressed.emit()
	else:
		_pause_req = true
	_refresh_dial()


func _pick_plan(kind: String, key: String) -> void:
	my_plan[kind] = key
	_refresh_plan_buttons()


func _submit(payload: Dictionary) -> void:
	if _waiting in ["intent", "plan", "bowler"]:
		input_ready.emit(payload)


# ------------------------------------------------------------------ main loop

func _drive() -> void:
	if _busy:
		return
	_busy = true
	var guard := 0
	while not _quit and is_inside_tree():
		if e.is_complete():
			_show_result()
			break
		if e.status == "innings_ready" or e.status == "innings_break":
			if e.status == "innings_break":
				await _innings_break()
				if _quit:
					break
			e.start_innings()
			_refresh()
			continue
		if e.status == "need_bowler":
			await _choose_bowler()
			if _quit:
				break
			continue
		var v: Dictionary = e.view()
		var bowl_team: int = e.bowl_team()
		var plan: Dictionary
		var intent := 1
		var manual := mode == "full"
		if manual and bowl_team == user:
			var pl = await _await_input("plan")
			if _quit:
				break
			plan = pl.plan if pl.has("plan") else ais[user].choose_ball(v)
			intent = ais[e.bat_team].choose_intent(v, plan.f)
		elif manual and e.bat_team == user:
			_plan_ai = ais[bowl_team].choose_ball(v)
			fv.set_field(_plan_ai.f)
			field_chip.get_node("L").text = "Field: " + T.FIELD_NAME.get(_plan_ai.f, _plan_ai.f)
			plan = _plan_ai
			var it = await _await_input("intent")
			if _quit:
				break
			intent = it.intent if it.has("intent") else ais[user].choose_intent(v, plan.f)
		else:
			plan = ais[bowl_team].choose_ball(v)
			intent = ais[e.bat_team].choose_intent(v, plan.f)
		var ev: Dictionary = e.play_ball(plan.d, intent, plan.f, plan.l, plan.m)
		assert(not ev.has("error"), str(ev))
		Checkpoint.save(SAVE_PATH, _snapshot())
		_refresh()
		if mode == "sim":
			guard += 1
			if guard % 12 == 0:
				await get_tree().process_frame
			continue
		await _present(ev)
		if _quit:
			break
		if mode == "stance":
			var why: String = Auto.interrupt_reason(ev, e)
			if why != "" and why != "match_over" or _pause_req:
				_pause_req = false
				await _wait_resume(why)
	_busy = false


func _await_input(kind: String) -> Dictionary:
	_waiting = kind
	_prepare_input(kind)
	var r = await input_ready
	_waiting = ""
	return r if r is Dictionary else {"auto": true}


func _prepare_input(kind: String) -> void:
	var v: Dictionary = e.view()
	if kind == "intent":
		_show("intent")
		for i in _intent_btns:
			_intent_btns[i].disabled = false
	elif kind == "plan":
		_build_plan_options()
		_show("plan")
	_update_hint(v)
	_refresh_dial()


func _wait_resume(reason: String) -> void:
	_waiting = "resume"
	hint_lbl.text = {"wicket": "Wicket - your call.", "over_end": "End of the over.", "powerplay_over": "Powerplay over.",
		"milestone": "Milestone!", "tight_finish": "Tight finish - take control?"}.get(reason, "Paused.")
	_show("auto")
	_refresh_dial()
	await resume_pressed
	_waiting = ""
	_refresh_dial()


func _innings_break() -> void:
	_waiting = "innings"
	var s: Dictionary = e.innings_scores[0]
	_show("msg")
	_clear(stack.msg)
	stack.msg.add_child(T.label("Innings break: %s %d/%d. Target %d." % [e.teams[s.bat_team].name, s.runs, s.wkts, e.target], 24, T.TEXT, true))
	var b := Button.new()
	b.text = "Start chase"
	b.custom_minimum_size = Vector2(240, 64)
	T.style_button(b, Color("1f8f6b"))
	stack.msg.add_child(b)
	if mode == "sim":
		await get_tree().create_timer(1.2).timeout
	else:
		await b.pressed
	_waiting = ""


func _choose_bowler() -> void:
	var bt: int = e.bowl_team()
	var v: Dictionary = e.view()
	if mode == "full" and bt == user:
		_waiting = "bowler"
		_show("list")
		_clear(stack.list)
		stack.list.add_child(T.label("Pick the bowler for the next over", 18, T.MUTED))
		var rec: String = ais[user].choose_bowler(v, e.legal_bowlers())
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 8)
		fl.add_theme_constant_override("v_separation", 8)
		stack.list.add_child(fl)
		for id in e.legal_bowlers():
			var p: Dictionary = e.player(id)
			var b := Button.new()
			var st: Dictionary = v.bowler_stats.get(id, {"balls": 0, "runs": 0, "wkts": 0})
			b.text = "%s%s\n%s  %s-%d-%d" % [_nm(id), "  ★" if (hint_on and id == rec) else "", p.bowling.style.capitalize(), _overs(int(st.balls)), st.runs, st.wkts]
			b.custom_minimum_size = Vector2(190, 72)
			T.style_button(b, T.PANEL_HI)
			b.pressed.connect(func() -> void: _submit({"bowler": id}))
			fl.add_child(b)
		_update_hint(v)
		var r = await input_ready
		_waiting = ""
		var chosen: String = r.bowler if (r is Dictionary and r.has("bowler")) else rec
		e.set_bowler(chosen)
	else:
		e.set_bowler(ais[bt].choose_bowler(v, e.legal_bowlers()))
	_refresh()


# ------------------------------------------------------------------ presentation

func _present(ev: Dictionary) -> void:
	_banner(ev)
	_comment(ev)
	S.load_all()
	if ev.wicket != null:
		Sfx.play("wicket")
		if S.haptics:
			Input.vibrate_handheld(60)
	elif ev.boundary == "6":
		Sfx.play("bat")
		Sfx.play("six")
		if S.haptics:
			Input.vibrate_handheld(40)
	elif ev.boundary != "":
		Sfx.play("bat")
		Sfx.play("four")
		if S.haptics:
			Input.vibrate_handheld(25)
	elif ev.extra == "" and int(ev.bat_runs) > 0:
		Sfx.play("bat")
	fv.play(ev, 1.15 if mode == "full" else 0.65)
	await fv.finished
	if _quit:
		return
	if mode == "full":
		await get_tree().create_timer(0.35).timeout
	else:
		await get_tree().create_timer(0.1).timeout


func _banner(ev: Dictionary) -> void:
	var txt := ""
	var col := T.TEXT
	if ev.wicket != null:
		txt = "WICKET!"
		col = T.DANGER
	elif ev.boundary == "6":
		txt = "SIX!"
		col = T.INTENT_COL[6]
	elif ev.boundary == "4":
		txt = "FOUR!"
		col = T.GOLD
	elif ev.extra == "wide":
		txt = "WIDE"
		col = T.MUTED
	elif ev.extra == "no_ball":
		txt = "NO BALL"
		col = T.DANGER
	elif ev.bat_runs == 0:
		txt = "DOT"
		col = T.MUTED
	else:
		txt = str(ev.bat_runs) + (" RUN" if ev.bat_runs == 1 else " RUNS")
		col = T.ACCENT
	banner.text = txt
	banner.add_theme_color_override("font_color", col)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(0.6, 0.6)
	banner.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "scale", Vector2(1, 1), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.45)
	tw.tween_property(banner, "modulate:a", 1.0, 0.18).set_delay(0.45)
	tw.chain().tween_interval(0.5)
	tw.chain().tween_property(banner, "modulate:a", 0.0, 0.3)


func _comment(ev: Dictionary) -> void:
	var why := _why(ev)
	_comm_log.push_front({"t": _comment_text(ev), "y": why, "w": ev.wicket != null, "b": ev.boundary != ""})
	while _comm_log.size() > 3:
		_comm_log.pop_back()
	_clear(comm_box)
	for i in _comm_log.size():
		var it: Dictionary = _comm_log[i]
		var col: Color = T.TEXT if i == 0 else T.MUTED
		if i == 0 and it.w:
			col = T.DANGER
		elif i == 0 and it.b:
			col = T.GOLD
		var l := T.label(it.t, 15 if i == 0 else 13, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 210
		comm_box.add_child(l)
		if i == 0 and it.y != "":
			var y := T.label(it.y, 12, T.GOLD)
			y.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			y.custom_minimum_size.x = 210
			comm_box.add_child(y)


## One factual reason line from fields the engine already recorded. Descriptive only.
func _why(ev: Dictionary) -> String:
	var ex: String = ev.execution
	var it: int = ev.intent
	if ev.extra == "wide" or ev.extra == "no_ball":
		return "Why: bowler lost control of the delivery."
	if ev.wicket != null:
		if ex == "good":
			return "Why: well-executed delivery beat the batter."
		if it >= 4:
			return "Why: going for %d raised the risk." % it
		return "Why: a mistake from the batter."
	if ev.boundary != "":
		if ex == "poor":
			return "Why: loose delivery, punished."
		if it >= 4:
			return "Why: the %d intent came off." % it
		return "Why: well timed into a gap."
	if ev.bat_runs == 0 and ev.extra == "":
		if ex == "good":
			return "Why: tight delivery, hard to score off."
		if it >= 4:
			return "Why: the %d intent did not connect." % it
	return ""


func _comment_text(ev: Dictionary) -> String:
	var b := _nm(ev.bowler)
	var s := _nm(ev.striker)
	var d: String = {"yorker": "yorker", "good_length": "good-length ball", "full": "full ball", "short": "short ball",
		"bouncer": "bouncer", "slower_ball": "slower ball", "stock": "stock ball", "topspinner": "top-spinner",
		"googly": "googly", "flipper": "flipper", "slider": "slider", "arm_ball": "arm ball"}.get(ev.delivery, "ball")
	var txt := ""
	if ev.wicket != null:
		var k: String = ev.wicket.kind.replace("_", " ")
		txt = "OUT! %s, %s, off a %s from %s." % [s, k, d, b]
	elif ev.extra == "wide":
		txt = "%s strays wide. Extra run." % b
	elif ev.extra == "no_ball":
		txt = "No ball from %s. Free hit next." % b
	elif ev.boundary == "6":
		txt = "%s sends the %s from %s into the stands." % [s, d, b]
	elif ev.boundary == "4":
		txt = "%s finds the gap. Four off a %s." % [s, d]
	elif ev.bat_runs == 0:
		txt = "%s to %s, %s. No run." % [b, s, d]
	else:
		txt = "%s works the %s for %d." % [s, d, ev.bat_runs]
	if ev.dropped_catch != "":
		txt += " Dropped!"
	return txt


# ------------------------------------------------------------------ refresh

func _refresh() -> void:
	if e == null or fv == null:
		return
	var v: Dictionary = e.view()
	var team: String = e.teams[e.bat_team].name if e.innings >= 0 else ""
	score_lbl.text = "%s %d/%d" % [team.to_upper().substr(0, 3), v.runs, v.wkts] if e.innings >= 0 else ""
	var crr: float = float(v.runs) * 6.0 / maxf(1.0, float(v.legal_balls))
	detail_lbl.text = "%s ov   CRR %.2f" % [_overs(int(v.legal_balls)), crr] if e.innings >= 0 else ""
	if e.innings == 1 and e.status != "complete":
		chase_lbl.text = "Target %d  |  Need %d from %d balls  |  RRR %.2f" % [e.target, maxi(0, e.target - e.runs), v.balls_left, v.required_rate]
	elif e.innings == 0:
		chase_lbl.text = "1st innings"
	else:
		chase_lbl.text = ""
	var ph: String = v.phase
	var col: Color = {"powerplay": T.ACCENT, "middle": T.INTENT_COL[1], "death": T.DANGER}.get(ph, T.MUTED)
	phase_chip.add_theme_stylebox_override("panel", T.box(col.darkened(0.55), 99, col, 1, 8))
	phase_chip.get_node("L").text = ph.to_upper()
	phase_chip.get_node("L").add_theme_color_override("font_color", col.lightened(0.35))
	if v.striker != "":
		var bs: Dictionary = e.batter_state.get(v.striker, {"runs": 0, "balls": 0})
		var ns: Dictionary = e.batter_state.get(v.non_striker, {"runs": 0, "balls": 0})
		bat_lbl.text = "%s*\n%d (%d)  SR %s\n%s\n%d (%d)  SR %s" % [_nm(v.striker), bs.runs, bs.balls, _sr(bs.runs, bs.balls), _nm(v.non_striker), ns.runs, ns.balls, _sr(ns.runs, ns.balls)]
	if v.bowler != "":
		var st: Dictionary = v.bowler_stats.get(v.bowler, {"balls": 0, "runs": 0, "wkts": 0})
		bowl_lbl.text = "%s\n%s-%d-%d" % [_nm(v.bowler), _overs(int(st.balls)), st.runs, st.wkts]
		var p: Dictionary = e.player(v.bowler)
		bowl_sub.text = "%s · %s" % [p.bowling.style.capitalize(), ", ".join(p.bowling.repertoire.map(func(x): return T.DELIVERY_NAME.get(x, x)))]
	else:
		bowl_lbl.text = "-"
		bowl_sub.text = ""
	var fl: Array = []
	var kp := ""
	for id in v.xi_bowl:
		if id == v.bowler:
			continue
		if e.player(id).keeper and kp == "":
			kp = id
			continue
		fl.append(_ini(id))
	fv.set_people({"fielders": fl, "keeper": _ini(kp), "bowler": _ini(v.bowler), "striker": _ini(v.striker), "non": _ini(v.non_striker)})
	field_chip.visible = field_chip.get_node("L").text != "" and e.status == "in_play"
	pressure_bar.value = float(v.pressure)
	var yb: bool = e.innings >= 0 and e.bat_team == user
	role_chip.get_node("L").text = "YOU BAT" if yb else "YOU BOWL"
	var pr := 0
	var pb := 0
	for i in range(e.events.size() - 1, -1, -1):
		var pe: Dictionary = e.events[i]
		if pe.innings != e.innings or pe.wicket != null:
			break
		pr += int(pe.total_runs)
		pb += 1 if pe.legal else 0
	part_lbl.text = "Partnership  %d off %d" % [pr, pb]
	_refresh_over_row()
	_refresh_dial()


func _refresh_over_row() -> void:
	for c in over_row.get_children():
		c.queue_free()
	var evs: Array = []
	if e.innings >= 0 and e.legal_balls >= 0:
		var cur_over: int = e.over_index()
		for ev in e.events:
			if ev.innings == e.innings and ev.over == cur_over:
				evs.append(ev)
	for ev in evs:
		var t := "W" if ev.wicket != null else (str(ev.total_runs) if ev.extra == "" else ("Wd" if ev.extra == "wide" else "Nb"))
		var col: Color = T.DANGER if ev.wicket != null else (T.GOLD if ev.boundary != "" else (T.MUTED if ev.total_runs == 0 else T.ACCENT))
		var c := T.chip(t if t != "0" else "•", col, 16)
		over_row.add_child(c)


func _refresh_dial() -> void:
	for k in _dial_btns:
		T.style_button(_dial_btns[k], T.ACCENT.darkened(0.3) if k == mode else T.PANEL_HI)
	for k in _stance_btns:
		T.style_button(_stance_btns[k], T.GOLD.darkened(0.45) if k == stance else T.PANEL_HI)
	var pp: Button = stack.auto.get_node_or_null("PlayPause")
	if pp:
		if mode == "sim":
			pp.text = "Simulating…"
			pp.disabled = true
		else:
			pp.disabled = false
			if _waiting == "resume":
				pp.text = "Play on ▶"
				T.style_button(pp, Color("1f8f6b"))
			else:
				pp.text = "Pause ❚❚"
				T.style_button(pp, T.PANEL_HI)
	if mode == "full" and _waiting == "":
		pass
	if mode != "full" and _waiting == "" and e.status != "complete":
		_show("auto")
		hint_lbl.text = "Stance: %s. Play continues until a wicket, over end, milestone or tight finish." % stance if mode == "stance" else "Simulating the match…"
	T.style_button(tip_btn, T.GOLD.darkened(0.5) if hint_on else T.PANEL_HI)
	tip_btn.set_pressed_no_signal(hint_on)


func _build_plan_options() -> void:
	var v: Dictionary = e.view()
	for c in _delivery_box.get_children():
		c.queue_free()
	var legal: Array = e.legal_deliveries(e.bowler)
	if not (my_plan.d in legal):
		my_plan.d = legal[0]
	for d in legal:
		var b := Button.new()
		b.text = T.DELIVERY_NAME.get(d, d)
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_pick_plan.bind("d", d))
		b.set_meta("d", d)
		_delivery_box.add_child(b)
	var fields: Array = e.legal_field_presets()
	if not (my_plan.f in fields):
		my_plan.f = "balanced" if "balanced" in fields else fields[0]
	fv.set_field(my_plan.f)
	field_chip.get_node("L").text = "Field: " + T.FIELD_NAME.get(my_plan.f, my_plan.f)
	_field_btn.text = "Field: %s  ›" % T.FIELD_NAME.get(my_plan.f, my_plan.f)
	_refresh_plan_buttons()


func _refresh_plan_buttons() -> void:
	for b in _delivery_box.get_children():
		T.style_button(b, T.ACCENT.darkened(0.3) if b.get_meta("d") == my_plan.d else T.PANEL_HI, T.TEXT, 12)
	for k in _line_btns:
		T.style_button(_line_btns[k], T.ACCENT.darkened(0.3) if k == my_plan.l else T.PANEL_HI, T.TEXT, 12)
	for k in _mode_btns:
		T.style_button(_mode_btns[k], T.ACCENT.darkened(0.3) if k == my_plan.m else T.PANEL_HI, T.TEXT, 12)
	_update_hint()


func _update_hint(v := {}) -> void:
	for i in _intent_btns:
		T.style_button(_intent_btns[i], T.INTENT_COL[i].darkened(0.55), T.TEXT, 20)
	if not hint_on or e == null or e.status != "in_play" and _waiting == "":
		hint_lbl.text = hint_lbl.text if _waiting == "resume" or mode != "full" else ""
		return
	var vv: Dictionary = v if not v.is_empty() else e.view()
	var line := ""
	if vv.innings == 1:
		line = "Need %d off %d balls (%.1f an over), %d wickets in hand. " % [maxi(0, e.target - e.runs), vv.balls_left, vv.required_rate, 10 - vv.wkts]
	else:
		line = "%s overs, %d down. " % [vv.phase.capitalize(), vv.wkts]
	if _waiting == "intent":
		var rec: int = hint_ai.recommend_intent(vv, _plan_ai.f if not _plan_ai.is_empty() else "balanced")
		T.style_button(_intent_btns[rec], T.INTENT_COL[rec].darkened(0.1), Color.BLACK, 20)
		hint_lbl.text = line + "Coach leans towards %d against this field." % rec
	elif _waiting == "plan":
		var p: Dictionary = hint_ai.choose_ball(vv)
		hint_lbl.text = line + "Coach suggests: %s, %s line, %s, %s field." % [T.DELIVERY_NAME.get(p.d, p.d), T.LINE_NAME[p.l].to_lower(), T.MODE_NAME[p.m].to_lower(), T.FIELD_NAME.get(p.f, p.f).to_lower()]
	else:
		hint_lbl.text = line


func _clear(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()


# ------------------------------------------------------------------ persistence

func _snapshot() -> Dictionary:
	var s: Dictionary = e.to_dict()
	s["ui_meta"] = {"user": user, "difficulty": difficulty, "mode": mode, "stance": stance}
	return s


# ------------------------------------------------------------------ result / scorecard

func _show_result() -> void:
	Checkpoint.delete(SAVE_PATH)
	_refresh()
	var r: Dictionary = e.result
	var txt := ""
	if r.winner == -1:
		txt = "Match tied"
	else:
		var wn: String = e.teams[r.winner].name
		txt = "%s won by %d %s" % [wn, r.margin, "runs" if r.kind == "runs" else ("wicket" if r.margin == 1 else "wickets")]
	var you_won: bool = r.winner == user
	_clear(stack.msg)
	_show("msg")
	var title := T.label("YOU WON!" if you_won else ("TIED" if r.winner == -1 else "DEFEAT"), 40, T.ACCENT if you_won else T.DANGER, true)
	stack.msg.add_child(title)
	stack.msg.add_child(T.label(txt, 24, T.TEXT))
	var hl := _highlights()
	if hl != "":
		var hlb := T.label(hl, 16, T.MUTED)
		hlb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.msg.add_child(hlb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	stack.msg.add_child(hb)
	for spec in [["Scorecard", _show_scorecard], ["Rematch", func() -> void: rematch_requested.emit()], ["Menu", func() -> void: exit_requested.emit()]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(170, 60)
		T.style_button(b, T.PANEL_HI if spec[0] != "Rematch" else Color("1f8f6b"))
		b.pressed.connect(spec[1])
		hb.add_child(b)
	if you_won:
		Sfx.play("win")
	banner.text = "YOU WON!" if you_won else ("TIED" if r.winner == -1 else "DEFEAT")
	banner.add_theme_color_override("font_color", T.ACCENT if you_won else T.DANGER)
	banner.modulate.a = 1.0
	banner.scale = Vector2.ONE
	hint_lbl.text = ""
	var fade := create_tween()
	fade.tween_interval(2.2)
	fade.tween_property(banner, "modulate:a", 0.0, 0.6)


func _highlights() -> String:
	var best_bat := {"id": "", "runs": -1, "balls": 0}
	var best_bowl := {"id": "", "w": -1, "r": 0}
	for inn in range(e.innings_played() if e.has_method("innings_played") else 2):
		var sc: Dictionary = Scorecard.build(e.events, inn)
		for id in sc.batters:
			var b: Dictionary = sc.batters[id]
			if b.runs > best_bat.runs:
				best_bat = {"id": id, "runs": b.runs, "balls": b.balls}
		for id in sc.bowlers:
			var w: Dictionary = sc.bowlers[id]
			if w.wkts > best_bowl.w or (w.wkts == best_bowl.w and w.runs < best_bowl.r):
				best_bowl = {"id": id, "w": w.wkts, "r": w.runs}
	if best_bat.id == "":
		return ""
	return "Top batter: %s %d (%d)\nTop bowler: %s %d/%d" % [_nm(best_bat.id), best_bat.runs, best_bat.balls, _nm(best_bowl.id), best_bowl.w, best_bowl.r]


func _open_overlay(margin := 40, dismiss := true) -> VBoxContainer:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ins: Dictionary = T.safe_insets(get_viewport())
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, margin + int(ins[s]))
	_overlay.add_child(m)
	var p := T.panel(18, T.PANEL_HI)
	m.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v


func _close_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _btn(text: String, col: Color, cb: Callable, size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 60)
	b.add_theme_font_size_override("font_size", size)
	T.style_button(b, col)
	b.pressed.connect(cb)
	return b


func _show_pause() -> void:
	_pause_req = true
	var v := _open_overlay(160)
	var t := T.label("PAUSED", 34, T.GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(_btn("Resume", T.ACCENT.darkened(0.35), func() -> void:
		_pause_req = false
		_close_overlay(), 24))
	v.add_child(_btn("Scorecard & commentary", T.PANEL, _show_scorecard))
	v.add_child(_btn("Restart match", T.PANEL, func() -> void: _confirm("Restart match?", "The current match will be lost and a new one starts with the same teams.", "Restart", func() -> void: rematch_requested.emit())))
	v.add_child(_btn("Exit to menu", T.PANEL, func() -> void: _confirm("Exit to menu?", "Your match is saved after every ball. You can continue it from the main menu.", "Exit", func() -> void: exit_requested.emit())))


func _confirm(title: String, body: String, ok_text: String, ok: Callable) -> void:
	var v := _open_overlay(200)
	v.add_child(T.label(title, 30, T.GOLD, true))
	var b := T.label(body, 20, T.TEXT)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(b)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var c := _btn("Cancel", T.PANEL, _show_pause)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c)
	var o := _btn(ok_text, T.DANGER.darkened(0.3), func() -> void:
		_close_overlay()
		ok.call())
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(o)
	v.add_child(row)


func _show_field_preview() -> void:
	var fields: Array = e.legal_field_presets()
	var pick: Array = [my_plan.f]
	var v := _open_overlay(30)
	v.add_child(T.label("FIELD PLACEMENT", 24, T.GOLD, true))
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.custom_minimum_size.x = 230
	h.add_child(list)
	var prev := Control.new()
	prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev.clip_contents = true
	var pv = FieldView.new()
	pv.set_script(FieldView)
	pv.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv.set_field(my_plan.f)
	prev.add_child(pv)
	h.add_child(prev)
	var btns := {}
	for f in fields:
		var b := Button.new()
		b.text = T.FIELD_NAME.get(f, f)
		b.custom_minimum_size = Vector2(0, 52)
		btns[f] = b
		b.pressed.connect(func() -> void:
			pick[0] = f
			pv.set_field(f)
			for k in btns:
				T.style_button(btns[k], T.ACCENT.darkened(0.3) if k == f else T.PANEL, T.TEXT, 12))
		list.add_child(b)
	for k in btns:
		T.style_button(btns[k], T.ACCENT.darkened(0.3) if k == pick[0] else T.PANEL, T.TEXT, 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var c := _btn("Cancel", T.PANEL, _close_overlay)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(c)
	var a := _btn("Apply", T.ACCENT.darkened(0.3), func() -> void:
		my_plan.f = pick[0]
		fv.set_field(my_plan.f)
		field_chip.get_node("L").text = "Field: " + T.FIELD_NAME.get(my_plan.f, my_plan.f)
		_field_btn.text = "Field: %s  ›" % T.FIELD_NAME.get(my_plan.f, my_plan.f)
		_close_overlay(), 22)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	v.add_child(row)


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 6)
	return g


func _cell(g: GridContainer, text: String, col := T.TEXT, right := true, size := 18) -> void:
	var l := T.label(text, size, col)
	if right:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	g.add_child(l)


func _show_scorecard() -> void:
	var v := _open_overlay(30)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	T.style_tabs(tabs)
	v.add_child(tabs)
	var live: bool = e.status == "in_play" or e.status == "need_bowler"
	for inn in range(e.innings_scores.size() + (1 if live else 0)):
		var sc: Dictionary = Scorecard.build(e.events, inn)
		var bt: int = e.innings_scores[inn].bat_team if inn < e.innings_scores.size() else e.bat_team
		var page := ScrollContainer.new()
		page.name = "%s %d-%d" % [e.teams[bt].name, sc.total, sc.wkts]
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 10)
		page.add_child(col)
		var g := _grid(7)
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for hd in ["BATTER", "", "R", "B", "4s", "6s", "SR"]:
			_cell(g, hd, T.MUTED, hd != "" and hd != "BATTER", 14)
		for id in sc.order:
			var b: Dictionary = sc.batters[id]
			_cell(g, _nm(id), T.TEXT, false)
			_cell(g, "not out" if b.out == "" else b.out.replace("_", " "), T.MUTED, false, 15)
			_cell(g, str(b.runs), T.TEXT)
			_cell(g, str(b.balls), T.MUTED)
			_cell(g, str(b.fours), T.MUTED)
			_cell(g, str(b.sixes), T.MUTED)
			_cell(g, _sr(b.runs, b.balls), T.MUTED)
		col.add_child(g)
		col.add_child(T.label("Extras %d   Total %d/%d (%s ov)" % [sc.extras_total, sc.total, sc.wkts, _overs(sc.legal_balls)], 18, T.GOLD))
		if sc.fow.size() > 0:
			var f := T.label("Fall of wickets: " + ", ".join(sc.fow.map(func(x): return "%d-%d (%s, %s ov)" % [x.wkt, x.runs, _nm(x.batter), _overs(int(x.balls))])), 15, T.MUTED)
			f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(f)
		var bg := _grid(5)
		bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for hd in ["BOWLER", "O", "R", "W", "ECON"]:
			_cell(bg, hd, T.MUTED, hd != "BOWLER", 14)
		for id in sc.bowlers:
			var w: Dictionary = sc.bowlers[id]
			_cell(bg, _nm(id), T.TEXT, false)
			_cell(bg, _overs(w.balls), T.TEXT)
			_cell(bg, str(w.runs), T.TEXT)
			_cell(bg, str(w.wkts), T.TEXT)
			_cell(bg, "-" if w.balls == 0 else "%.2f" % (float(w.runs) * 6.0 / float(w.balls)), T.MUTED)
		col.add_child(bg)
		tabs.add_child(page)
	# commentary: newest first, built from the engine event log only
	var cp := ScrollContainer.new()
	cp.name = "Commentary"
	var cc := VBoxContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.add_theme_constant_override("separation", 6)
	cp.add_child(cc)
	var counts := {}
	var lines: Array = []
	for ev in e.events:
		counts[ev.innings] = int(counts.get(ev.innings, 0)) + (1 if ev.legal else 0)
		var tag := "%d.%s" % [ev.innings + 1, _overs(int(counts[ev.innings]))]
		lines.append([tag, ev])
	lines.reverse()
	for ln in lines.slice(0, 120):
		var ev: Dictionary = ln[1]
		var cl := T.label("%s   %s" % [ln[0], _comment_text(ev)], 17, T.DANGER if ev.wicket != null else T.TEXT)
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cc.add_child(cl)
	tabs.add_child(cp)
	v.add_child(_btn("Close", T.PANEL, _close_overlay))