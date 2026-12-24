extends Control
## Live match. Presents the authoritative engine; it only ever *asks* the engine to play a ball and then animates the
## event it gets back. Nothing in here can change an outcome.

const INTENTS := [
	[1, "ROTATE", Color("4C8DDB")], [2, "PUSH", Color("37B7A5")], [3, "FIND GAP", Color("E9B44C")],
	[4, "BOUNDARY", Color("F28B3C")], [6, "GO BIG", Color("E0524F")]]
const LINES := [["off", "OFF"], ["stumps", "STUMPS"], ["leg", "LEG"]]
const TACTICS := [["control", "CONTROL"], ["none", "NORMAL"], ["attack", "ATTACK"]]
const SPEEDS := [0.0, 1.0, 2.4]
const SPEED_NAMES := ["SKIP", "1x", "2x"]

var m: CricketMatch
var fv: FieldView
var busy := false
var dead := false
var auto_until := -1          # over index at which "Sim Over" stops
var sel_dv := {"type": "", "line": "stumps", "tactic": "none"}
var last_dv := {}
var overlay: Control = null
var pending := false
var _hc_i := {"key": -1}
var _hc_d := {"key": -1}

# HUD nodes
var top_team: Label
var top_score: Label
var top_over: Label
var top_l1: Label
var top_l2: Label
var top_crest_holder: Control
var top_panel: PanelContainer
var tension: Control
var pp_badge: Label
var bat_lbls: Array = []
var bowl_lbl: Label
var bowl_sub: Label
var part_lbl: Label
var over_row: HBoxContainer
var over_title: Label
var comm_box: VBoxContainer
var coach_lbl: Label
var coach_panel: Control
var action_holder: PanelContainer
var banner: Label
var fh_badge: Label
var btn_tactics: GButton
var btn_auto: GButton
var btn_speed: GButton
var _tiles: Array = []
var _bowl_btn: GButton
var _tip_lbl: Label
var _line_btns: Array = []
var _tac_btns: Array = []

func setup(_a: Dictionary) -> void:
	m = Game.cm
	if m == null:
		Game.go("menu", {}, false)
		return
	_build()
	_resume.call_deferred()

func _exit_tree() -> void:
	dead = true

# ------------------------------------------------------------------------------------------------ layout
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Tok.BG_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := UI.vbox([], 8)
	var rm := UI.margin(root, 12, 8, 12, 8)
	rm.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rm)
	root.add_child(_build_top())
	var fwrap := Control.new()
	fwrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fwrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fwrap.custom_minimum_size = Vector2(0, 300)
	fwrap.clip_contents = true
	root.add_child(fwrap)
	fv = FieldView.new()
	fv.set_anchors_preset(Control.PRESET_FULL_RECT)
	fwrap.add_child(fv)
	fv.gui_input.connect(func(e): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and busy: fv.skip())
	banner = UI.label("", 76, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.offset_top = 30
	banner.offset_bottom = 130
	banner.add_theme_constant_override("outline_size", 10)
	banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	banner.modulate.a = 0.0
	fwrap.add_child(banner)
	fh_badge = UI.label("FREE HIT", 24, Color("10161C"), "display", HORIZONTAL_ALIGNMENT_CENTER)
	fh_badge.add_theme_stylebox_override("normal", Tok.box(Tok.WARN, 6, Color(0, 0, 0, 0), 0, 0, 6))
	fh_badge.position = Vector2(8, 8)
	fh_badge.visible = false
	fwrap.add_child(fh_badge)
	root.add_child(_build_info())
	action_holder = PanelContainer.new()
	action_holder.add_theme_stylebox_override("panel", Tok.box(Color(Tok.SURFACE, 0.96), 12, Tok.DIVIDER, 1, 0, 10))
	action_holder.custom_minimum_size = Vector2(0, 160)
	root.add_child(action_holder)
	root.add_child(_build_bottom())
	var mm := root.get_child(0)
	mm.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func _build_top() -> Control:
	var p := PanelContainer.new()
	top_panel = p
	p.add_theme_stylebox_override("panel", Tok.box(Tok.SURFACE, 12, Tok.DIVIDER, 1, 0, 8))
	var v := UI.vbox([], 2)
	p.add_child(v)
	var h := UI.hbox([], 10)
	v.add_child(h)
	top_crest_holder = Control.new()
	top_crest_holder.custom_minimum_size = Vector2(46, 50)
	h.add_child(top_crest_holder)
	top_team = UI.label("", 22, Tok.TEXT, "display")
	top_team.clip_text = true
	top_team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_score = UI.label("", 52, Tok.GOLD, "display")
	top_over = UI.label("", 22, Tok.TEXT_2, "bold")
	top_over.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(top_team)
	h.add_child(top_score)
	h.add_child(top_over)
	var h2 := UI.hbox([], 10)
	v.add_child(h2)
	pp_badge = UI.label("", 15, Color("10161C"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	pp_badge.add_theme_stylebox_override("normal", Tok.box(Tok.SUCCESS, 6, Color(0, 0, 0, 0), 0, 0, 4))
	h2.add_child(pp_badge)
	top_l1 = UI.label("", 22, Tok.TEXT, "display")
	top_l2 = UI.label("", 18, Tok.TEXT_2, "bold")
	top_l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_l2.clip_text = true
	h2.add_child(top_l1)
	h2.add_child(top_l2)
	tension = Tension.new()
	v.add_child(tension)
	return p

func _card(title: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tok.box(Color(Tok.SURFACE, 0.93), 12, Tok.DIVIDER, 1, 0, 10))
	var v := UI.vbox([UI.label(title, 15, Tok.GOLD, "bold")], 4)
	p.add_child(v)
	return [p, v]

func _build_info() -> Control:
	var col := UI.vbox([], 6)
	var row := UI.hbox([], 6)
	col.add_child(row)
	var c1 := _card("AT THE CREASE")
	c1[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c1[0].size_flags_stretch_ratio = 1.15
	for i in 2:
		var l := UI.label("", 19, Tok.TEXT, "bold")
		l.clip_text = true
		var s := UI.label("", 14, Tok.TEXT_2, "body")
		s.clip_text = true
		c1[1].add_child(l)
		c1[1].add_child(s)
		bat_lbls.append([l, s])
	part_lbl = UI.label("", 14, Tok.TEXT_2, "body")
	c1[1].add_child(part_lbl)
	row.add_child(c1[0])
	var c2 := _card("BOWLING")
	c2[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bowl_lbl = UI.label("", 19, Tok.TEXT, "bold")
	bowl_lbl.clip_text = true
	bowl_sub = UI.label("", 14, Tok.TEXT_2, "body")
	bowl_sub.clip_text = true
	c2[1].add_child(bowl_lbl)
	c2[1].add_child(bowl_sub)
	row.add_child(c2[0])
	var c3 := _card("THIS OVER")
	over_title = c3[1].get_child(0)
	over_row = UI.hbox([], 4)
	over_row.custom_minimum_size = Vector2(0, 36)
	c3[1].add_child(over_row)
	comm_box = UI.vbox([], 2)
	comm_box.clip_contents = true
	c3[1].add_child(comm_box)
	col.add_child(c3[0])
	var c4 := _card("COACH")
	coach_lbl = UI.label("", 16, Tok.TEXT, "body")
	coach_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach_lbl.custom_minimum_size = Vector2(300, 0)
	coach_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c4[1].add_child(coach_lbl)
	coach_panel = c4[0]
	col.add_child(c4[0])
	return col

func _build_bottom() -> Control:
	var h := UI.hbox([], 6)
	var mk := func(t: String, cb: Callable) -> GButton:
		var b := GButton.make(t, "secondary", 15)
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(cb)
		h.add_child(b)
		return b
	var gl := ["pause", "field", "card", "sim", "speed"]
	mk.call("PAUSE", _open_pause).glyph = gl[0]
	btn_tactics = mk.call("FIELD", func(): _open_plan(false))
	btn_tactics.glyph = gl[1]
	mk.call("CARD", _open_card).glyph = gl[2]
	btn_auto = mk.call("SIM OVER", _toggle_auto)
	btn_auto.glyph = gl[3]
	btn_speed = mk.call("", _cycle_speed)
	btn_speed.glyph = gl[4]
	_update_speed_btn()
	return h

# ------------------------------------------------------------------------------------------------ flow
func _resume() -> void:
	if dead:
		return
	_next()

func _speed() -> float:
	return SPEEDS[clampi(int(Game.setting("anim")), 0, 2)]

func _cycle_speed() -> void:
	Game.set_setting("anim", (int(Game.setting("anim")) + 1) % 3)
	_update_speed_btn()

func _update_speed_btn() -> void:
	btn_speed.text = SPEED_NAMES[clampi(int(Game.setting("anim")), 0, 2)]

func _next() -> void:
	if dead:
		return
	if overlay != null and is_instance_valid(overlay) and overlay.get_meta("keep", false):
		pending = true
		return
	busy = false
	_close_overlay()
	var ph: String = m.s.phase
	if ph == "done":
		_to_result()
		return
	if ph == "toss":
		_show_toss()
		return
	if ph == "break":
		_hud()
		_show_break()
		return
	m.ai_prepare()
	var inn := m.cur()
	fv.refresh(m)
	_hud()
	if m.user_is_bowling() and inn.bowler < 0:
		if auto_until >= 0:
			_auto_plan()
		else:
			_open_plan(true)
			_clear_action()
			return
	if auto_until >= 0 and inn.balls / 6 >= auto_until:
		_stop_auto()
	if auto_until >= 0:
		_auto_ball()
		return
	_build_action()

func _auto_plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m.s.ball_counter) * 17 + 3
	m.set_bowler(AI.quick_bowler(m, rng))
	m.set_field(AI.quick_field(m))
	fv.refresh(m)

func _auto_ball() -> void:
	## "Sim Over": an average captain plays your decisions (the quick heuristics, not the coach oracle),
	## so it is a convenience, not a way around the difficulty level.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(m.s.ball_counter) * 31 + 5
	if m.user_is_batting():
		_play_bat(AI.quick_intent(m, rng))
	else:
		_play_bowl(AI.quick_delivery(m, rng))

func _toggle_auto() -> void:
	if auto_until >= 0:
		_stop_auto()
		return
	if busy or m.s.phase != "play":
		return
	auto_until = m.cur().balls / 6 + 1
	btn_auto.text = "STOP"
	btn_auto.selected = true
	if not busy:
		_next()

func _stop_auto() -> void:
	auto_until = -1
	btn_auto.text = "SIM OVER"
	btn_auto.selected = false

func _play_bat(intent: int) -> void:
	if busy or m.s.phase != "play":
		return
	busy = true
	_clear_action()
	var ev := m.step_user_bat(intent)
	_present(ev)

func _play_bowl(dv: Dictionary) -> void:
	if busy or m.s.phase != "play":
		return
	busy = true
	last_dv = dv.duplicate()
	_clear_action()
	var ev := m.step_user_bowl(dv)
	_present(ev)

func _present(ev: Dictionary) -> void:
	Game.save_match()                       # the ball is fully resolved: checkpoint before any visuals
	_warm_hints()
	var sp := _speed()
	Sfx.play("whoosh", 0.5)
	fv.play(ev, sp)
	get_tree().create_timer(0.55 / maxf(sp, 1.0)).timeout.connect(func(): if not dead: _sfx(ev))
	await fv.anim_done
	if dead:
		return
	_after(ev)

func _sfx(ev: Dictionary) -> void:
	if not ev.wicket.is_empty():
		Sfx.play("wicket")
		Sfx.crowd_swell(0.6)
		_buzz(60)
	elif ev.boundary == 6:
		Sfx.play("six")
		Sfx.crowd_swell(1.0)
		_buzz(40)
	elif ev.boundary == 4:
		Sfx.play("four")
		Sfx.crowd_swell(0.6)
		_buzz(25)
	elif ev.extra != "":
		Sfx.play("tick", 0.6)
	elif ev.runs > 0 or ev.bat_runs > 0:
		Sfx.play("bat")
	else:
		Sfx.play("tick", 0.7)

func _buzz(ms: int) -> void:
	if Game.setting("vibrate"):
		Input.vibrate_handheld(ms)

func _after(ev: Dictionary) -> void:
	_hud()
	_add_comment(ev)
	var delay := 0.12
	if not ev.wicket.is_empty():
		_show_banner("WICKET!", Tok.DANGER)
		delay = 1.05
		_stop_auto()
	elif ev.milestone != "":
		_show_banner(("CENTURY! " if ev.milestone == "100" else "FIFTY! ") + Pl.short_name(_batter_of(ev)).to_upper(), Tok.GOLD_LIGHT)
		Sfx.play("cheer")
		delay = 1.0
	elif ev.boundary == 6:
		_show_banner("SIX!", Tok.GOLD_LIGHT)
		Confetti.burst(fv.get_parent(), fv.get_parent().size * 0.5, 40)
		delay = 0.7
	elif ev.boundary == 4:
		_show_banner("FOUR!", Tok.GOLD)
		delay = 0.5
	elif ev.extra == "wide":
		_show_banner("WIDE", Tok.WARN, 56)
		delay = 0.3
	elif ev.extra == "noball":
		_show_banner("NO BALL · FREE HIT", Tok.WARN, 56)
		delay = 0.6
	if ev.over_end and ev.innings_end == "":
		delay = maxf(delay, 0.55)
	if _speed() <= 0.0:
		delay *= 0.3
	elif _speed() > 1.5:
		delay *= 0.6
	if auto_until >= 0:
		delay *= 0.6
	if ev.innings_end != "":
		delay = maxf(delay, 0.9)
	await get_tree().create_timer(delay).timeout
	if dead:
		return
	_next()

func _batter_of(ev: Dictionary) -> Dictionary:
	var inn: Dictionary = m.s.inn[ev.inn] if ev.has("inn") else m.cur()
	return m.s.teams[inn.bat].xi[ev.batter_i]

func _show_banner(t: String, col: Color, size: int = 84) -> void:
	banner.text = t
	banner.add_theme_font_size_override("font_size", size)
	banner.add_theme_color_override("font_color", col)
	banner.pivot_offset = Vector2(banner.size.x * 0.5, 40)
	banner.scale = Vector2(0.6, 0.6)
	banner.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(banner, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(banner, "modulate:a", 0.0, 0.25)

# ------------------------------------------------------------------------------------------------ HUD
func _hud() -> void:
	var inn := m.cur()
	var info := m.info()
	var bt: Dictionary = m.s.teams[inn.bat]
	for c in top_crest_holder.get_children():
		c.queue_free()
	var cr := Crest.make(bt, 44)
	cr.position = Vector2(0, 0)
	top_crest_holder.add_child(cr)
	var sb := Tok.box(Tok.SURFACE.lerp(Color(bt.c1), 0.06), 12, Color(bt.c1).darkened(0.1), 2, 6, 8)
	top_panel.add_theme_stylebox_override("panel", sb)
	top_team.text = String(bt.name).to_upper()
	top_score.text = "%d/%d" % [inn.runs, inn.wkts]
	top_over.text = "(%s / %d)" % [m.over_text(inn.balls), inn.rules.overs]
	if inn.target > 0:
		top_l1.text = "TARGET %d" % inn.target
		top_l2.text = "NEED %d OFF %d  ·  RRR %.2f" % [info.need, info.left, info.rrr]
	else:
		var proj := int(round(info.crr * inn.rules.overs)) if inn.balls > 0 else 0
		top_l1.text = ("SUPER OVER" if inn.so else "1ST INNINGS")
		top_l2.text = "CRR %.2f%s" % [info.crr, ("  ·  PROJ %d" % proj) if inn.balls >= 12 else ""]
	if inn.target > 0:
		var ratio := clampf(float(inn.runs) / float(maxi(inn.target, 1)), 0.0, 1.0)
		# Pressure: required rate against the rate the innings has been scoring, plus wickets lost.
		var pr: float = clampf((float(info.rrr) - 7.5) / 6.0 + float(inn.wkts) * 0.04, 0.0, 1.0)
		tension.set_state(ratio, pr)
	else:
		tension.set_state(float(inn.balls) / float(maxi(inn.rules.overs * 6, 1)), -1.0)
	pp_badge.visible = info.powerplay and not inn.so
	pp_badge.text = "POWERPLAY"
	fh_badge.visible = inn.free_hit and m.s.phase == "play"
	# batters
	var xi: Array = bt.xi
	for k in 2:
		var idx: int = inn.striker if k == 0 else inn.non
		var bc: Dictionary = inn.bc[idx]
		var p: Dictionary = xi[idx]
		bat_lbls[k][0].text = "%s%s  %d (%d)" % ["› " if k == 0 else "   ", Pl.short_name(p), bc.runs, bc.balls]
		bat_lbls[k][0].add_theme_color_override("font_color", Tok.GOLD_LIGHT if k == 0 else Tok.TEXT)
		bat_lbls[k][1].text = "%s · %d×4 %d×6 · SR %s" % [String(Pl.bat_style(p)).replace(" bat", ""), bc.fours, bc.sixes, UI.sr(bc.runs, bc.balls)]
	part_lbl.text = "Partnership %d (%d)" % [inn.part.runs, inn.part.balls]
	# bowler
	var wt: Dictionary = m.s.teams[inn.bowl]
	if inn.bowler >= 0:
		var bp: Dictionary = wt.xi[inn.bowler]
		var wc: Dictionary = inn.wc[inn.bowler]
		bowl_lbl.text = "%s %s-%d-%d-%d" % [Pl.short_name(bp), UI.overs_text(wc.balls), wc.maidens, wc.runs, wc.wkts]
		bowl_sub.text = String(Pl.KIND_LABEL.get(String(bp.kind), ""))
	else:
		bowl_lbl.text = "Next over…"
		bowl_sub.text = "Bowler to be chosen"
	_hud_over()
	btn_tactics.disabled = not m.user_is_bowling() or m.s.phase != "play"

func _hud_over() -> void:
	var inn := m.cur()
	for c in over_row.get_children():
		c.queue_free()
	var ov: Array = inn.overs.back()
	var title := "OVER %d" % (inn.overs.size())
	if ov.is_empty() and inn.overs.size() >= 2:
		ov = inn.overs[inn.overs.size() - 2]
		title = "OVER %d (DONE)" % (inn.overs.size() - 1)
	over_title.text = title
	for b in ov:
		var d := BallDot.new()
		d.sym = b.sym
		d.kind = b.kind
		over_row.add_child(d)

## Thin progress strip: chase progress (or innings progress), tinted by pressure on the batting side.
class Tension extends Control:
	var v := 0.0
	var pressure := -1.0
	func _init() -> void:
		custom_minimum_size = Vector2(0, 8)
	func set_state(val: float, pr: float) -> void:
		v = val
		pressure = pr
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.08), true)
		var col := Tok.GOLD_DARK
		if pressure >= 0.0:
			col = Tok.SUCCESS.lerp(Tok.WARN, clampf(pressure * 2.0, 0.0, 1.0)).lerp(Tok.DANGER, clampf(pressure * 2.0 - 1.0, 0.0, 1.0))
		draw_rect(Rect2(0, 0, size.x * clampf(v, 0.0, 1.0), size.y), col, true)

class BallDot extends Control:
	var sym := ""
	var kind := "dot"
	func _init() -> void:
		custom_minimum_size = Vector2(34, 34)
	func _draw() -> void:
		var c := size * 0.5
		var fill := Tok.ELEVATED
		var tc := Tok.TEXT
		var ring := Tok.DIVIDER
		match kind:
			"four":
				fill = Tok.GOLD; tc = Color("10161C"); ring = Tok.GOLD_LIGHT
			"six":
				fill = Tok.SUCCESS; tc = Color("07210F"); ring = Tok.GREEN_LIGHT
			"wicket":
				fill = Tok.DANGER; tc = Color.WHITE; ring = Color("F28B8B")
			"wide", "noball":
				fill = Color(Tok.WARN, 0.18); tc = Tok.WARN; ring = Tok.WARN
			"bye":
				tc = Tok.TEXT_2
			"run":
				fill = Color("2A4B6B"); ring = Tok.BLUE
		draw_circle(c, 16.0, ring)
		draw_circle(c, 14.5, fill)
		var s := "•" if sym == "0" else sym
		var f := Tok.font("display")
		var fs := 21 if s.length() <= 1 else (15 if s.length() == 2 else 12)
		draw_string(f, Vector2(0, c.y + fs * 0.34), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, tc)

func _add_comment(ev: Dictionary) -> void:
	var l := UI.label("%s  %s" % [ev.label, ev.text], 16, Tok.TEXT, "body")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	if not ev.wicket.is_empty():
		l.add_theme_color_override("font_color", Tok.DANGER.lightened(0.3))
	elif ev.boundary > 0:
		l.add_theme_color_override("font_color", Tok.GOLD_LIGHT)
	for c in comm_box.get_children():
		c.modulate.a = 0.7
	comm_box.add_child(l)
	comm_box.move_child(l, 0)
	while comm_box.get_child_count() > 2:
		var old := comm_box.get_child(comm_box.get_child_count() - 1)
		comm_box.remove_child(old)
		old.queue_free()
	l.modulate.a = 0.0
	create_tween().tween_property(l, "modulate:a", 1.0, 0.25)

# ------------------------------------------------------------------------------------------------ actions
func _clear_action() -> void:
	for c in action_holder.get_children():
		c.queue_free()
	_tiles.clear()

func _hint_intent() -> Dictionary:
	if _hc_i.key != m.s.ball_counter:
		_hc_i = {"key": m.s.ball_counter, "v": AI.hint_intent(m)}
	return _hc_i.v

func _hint_delivery() -> Dictionary:
	if _hc_d.key != m.s.ball_counter:
		_hc_d = {"key": m.s.ball_counter, "v": AI.hint_delivery(m)}
	return _hc_d.v

func _warm_hints() -> void:
	## Hints are computed while the last ball is still animating so the next decision never waits on the AI.
	await get_tree().create_timer(0.25).timeout
	if dead or m.s.phase != "play" or not _hints_on() or m.cur().bowler < 0:
		return
	if m.user_is_batting():
		_hint_intent()
	else:
		await get_tree().process_frame
		if not dead and m.s.phase == "play" and m.cur().bowler >= 0:
			_hint_delivery()

func _hints_on() -> bool:
	return bool(Game.setting("hints")) and Difficulty.get_level(m.s.diff).hints

func _build_action() -> void:
	_clear_action()
	if m.user_is_batting():
		_build_bat_action()
	else:
		_build_bowl_action()

func _build_bat_action() -> void:
	var inn := m.cur()
	var h := UI.hbox([], 8)
	action_holder.add_child(h)
	var rec := -1
	var why := ""
	if _hints_on():
		var hi := _hint_intent()
		rec = int(hi.intent)
		why = hi.why
	for it in INTENTS:
		var t := Tile.make(str(it[0]), it[1], it[2])
		t.title_size = 62
		t.custom_minimum_size = Vector2(0, 130)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if it[0] == rec:
			t.tag = "COACH"
		var iv: int = it[0]
		t.pressed.connect(func(): _play_bat(iv))
		h.add_child(t)
	if inn.free_hit:
		coach_lbl.text = "FREE HIT: you cannot be dismissed except by a run-out. " + why
	else:
		coach_lbl.text = why if why != "" else "Pick how aggressively to play this ball. Each is an intent, not a guarantee."
	coach_panel.visible = true
	UI.appear(h, Vector2.ZERO, 0.18)

func _build_bowl_action() -> void:
	var inn := m.cur()
	var dls := m.deliveries(inn.bowler)
	var v := UI.vbox([], 6)
	action_holder.add_child(v)
	var rec := {}
	if _hints_on():
		rec = _hint_delivery()
	# initial selection: previous delivery if still valid, else coach pick, else first valid
	var pick := ""
	for cand in [String(last_dv.get("type", "")), String(rec.get("type", ""))]:
		for d in dls:
			if d.type == cand and d.ok and pick == "":
				pick = cand
	if pick == "":
		for d in dls:
			if d.ok:
				pick = d.type
				break
	sel_dv = {"type": pick, "line": String(last_dv.get("line", rec.get("line", "stumps"))), "tactic": String(last_dv.get("tactic", rec.get("tactic", "none")))}
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	_tiles.clear()
	for d in dls:
		var t := Tile.make(String(d.label).to_upper(), d.reason if not d.ok else "", Tok.GOLD)
		t.title_size = 24
		t.custom_minimum_size = Vector2(0, 68)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.disabled = not d.ok
		if d.type == rec.get("type", ""):
			t.tag = "COACH"
		t.selected = d.type == sel_dv.type
		var ty: String = d.type
		t.pressed.connect(func(): _sel_delivery(ty))
		row.add_child(t)
		_tiles.append([ty, t])
	var row2 := UI.hbox([], 4)
	v.add_child(row2)
	row2.add_child(UI.label("LINE", 14, Tok.TEXT_2, "bold"))
	_line_btns.clear()
	for ln in LINES:
		var b := GButton.make(ln[1], "tab", 15)
		b.custom_minimum_size = Vector2(0, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = ln[0] == sel_dv.line
		var key: String = ln[0]
		b.pressed.connect(func(): _sel_line(key))
		row2.add_child(b)
		_line_btns.append([key, b])
	row2.add_child(UI.spacer(false, 6))
	row2.add_child(UI.label("PLAN", 14, Tok.TEXT_2, "bold"))
	_tac_btns.clear()
	for tc in TACTICS:
		var b2 := GButton.make(tc[1], "tab", 15)
		b2.custom_minimum_size = Vector2(0, 46)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.selected = tc[0] == sel_dv.tactic
		var key2: String = tc[0]
		b2.pressed.connect(func(): _sel_tactic(key2))
		row2.add_child(b2)
		_tac_btns.append([key2, b2])
	var row3 := UI.hbox([], 10)
	v.add_child(row3)
	_tip_lbl = UI.label("", 15, Tok.TEXT_2, "body")
	_tip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.custom_minimum_size = Vector2(120, 0)
	_tip_lbl.max_lines_visible = 2
	_tip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row3.add_child(_tip_lbl)
	_bowl_btn = GButton.make("BOWL", "primary", 32)
	_bowl_btn.custom_minimum_size = Vector2(230, 56)
	_bowl_btn.pressed.connect(func(): _play_bowl(sel_dv.duplicate()))
	row3.add_child(_bowl_btn)
	_update_tip()
	coach_lbl.text = String(rec.get("why", "Choose a delivery, a line and your plan. They shift the odds, never guarantee the outcome.")) if _hints_on() else \
		"Choose a delivery, a line and your plan. They shift the odds, never guarantee the outcome."
	if inn.free_hit:
		coach_lbl.text = "FREE HIT: only a run-out can dismiss the batter. " + coach_lbl.text
	coach_panel.visible = true

func _update_tip() -> void:
	if _tip_lbl:
		_tip_lbl.text = String(Pl.DELIVERY_TIP.get(sel_dv.type, ""))

func _sel_delivery(t: String) -> void:
	sel_dv.type = t
	for p in _tiles:
		p[1].selected = p[0] == t
	_update_tip()

func _sel_line(k: String) -> void:
	sel_dv.line = k
	for p in _line_btns:
		p[1].selected = p[0] == k

func _sel_tactic(k: String) -> void:
	sel_dv.tactic = k
	for p in _tac_btns:
		p[1].selected = p[0] == k

# ------------------------------------------------------------------------------------------------ overlays
func _close_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null

func _modal(content: Control, w: float, dim: float = 0.62, align_right: bool = false, keep: bool = false) -> Control:
	## Portrait: panels are at most 696 wide. `align_right` now means "bottom sheet" (the field stays visible above it).
	_close_overlay()
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var d := ColorRect.new()
	d.color = Color(0.02, 0.04, 0.06, dim)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(d)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tok.box(Tok.SURFACE, 16, Tok.GOLD_DARK, 2, 24, 16))
	panel.custom_minimum_size = Vector2(minf(w, 696.0), 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(content)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 12)
	mc.add_theme_constant_override("margin_right", 12)
	mc.add_theme_constant_override("margin_top", 24)
	mc.add_theme_constant_override("margin_bottom", 16)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if align_right:
		vb.add_child(UI.spacer())
		vb.add_child(panel)
	else:
		vb.add_child(UI.spacer())
		vb.add_child(panel)
		vb.add_child(UI.spacer())
	mc.add_child(vb)
	layer.add_child(mc)
	add_child(layer)
	layer.set_meta("keep", keep)
	overlay = layer
	panel.modulate.a = 0.0
	create_tween().tween_property(panel, "modulate:a", 1.0, 0.14)
	return layer

# ---- toss
func _show_toss() -> void:
	_clear_action()
	coach_panel.visible = false
	var t0: Dictionary = m.team(0)
	var t1: Dictionary = m.team(1)
	var v := UI.vbox([], 14)
	var head := UI.hbox([UI.spacer(), Crest.make(t0, 70), UI.label("VS", 34, Tok.GOLD, "display"), Crest.make(t1, 70), UI.spacer()], 18)
	v.add_child(head)
	v.add_child(UI.label("%s  v  %s" % [t0.name, t1.name], 28, Tok.TEXT, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var ven: Dictionary = m.s.venue
	v.add_child(UI.label("%s, %s  ·  %s  ·  %s %d°C" % [ven.name, ven.city, ven.pitch_name, ven.weather, ven.temp], 19, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.divider())
	var body := UI.vbox([], 12)
	v.add_child(body)
	var coin := UI.label("", 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	if m.s.toss.is_empty() or String(m.s.toss.get("call", "")) == "":
		body.add_child(UI.label("CALL THE TOSS", 30, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
		var hb := UI.hbox([], 14)
		for c in [["HEADS", true], ["TAILS", false]]:
			var b := GButton.make(c[0], "primary", 32)
			b.custom_minimum_size = Vector2(0, 76)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var heads: bool = c[1]
			b.pressed.connect(func(): _do_toss(heads, body))
			hb.add_child(b)
		body.add_child(hb)
	else:
		_toss_result(body)
	_modal(v, 560)

func _do_toss(heads: bool, body: VBoxContainer) -> void:
	if m.s.phase != "toss" or not m.s.toss.is_empty() or not is_instance_valid(body):
		return   # double tap: the toss is already decided
	Sfx.play("coin")
	m.toss(heads)
	Game.save_match()
	for c in body.get_children():
		c.queue_free()
	var l := UI.label("The coin spins…", 30, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2(1.15, 1.15), 0.3)
	tw.tween_interval(0.5)
	await tw.finished
	if dead or not is_instance_valid(body):
		return
	for c in body.get_children():
		c.queue_free()
	_toss_result(body)

func _toss_result(body: VBoxContainer) -> void:
	var tz: Dictionary = m.s.toss
	var won_user: bool = tz.winner == m.s.user
	body.add_child(UI.label("It's %s. You called %s." % [String(tz.coin).to_upper(), String(tz.call).to_lower()], 20, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	if won_user and tz.elected == "":
		body.add_child(UI.label("YOU WON THE TOSS", 34, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
		var ven: Dictionary = m.s.venue
		var tip := "Pitch: %s." % ven.pitch_name
		if ven.dew: tip += " Dew is expected, so chasing is easier."
		elif ven.pitch == "dusty" or ven.pitch == "slow": tip += " It may turn and slow down, so batting first is attractive."
		elif ven.pitch == "green": tip += " There is seam movement early, so bowling first can pay off."
		body.add_child(UI.label(tip, 18, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER))
		var hb := UI.hbox([], 14)
		for c in [["BAT FIRST", "bat"], ["BOWL FIRST", "bowl"]]:
			var b := GButton.make(c[0], "primary" if c[1] == "bat" else "secondary", 28)
			b.custom_minimum_size = Vector2(0, 72)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ch: String = c[1]
			b.pressed.connect(func(): _elect(ch))
			hb.add_child(b)
		body.add_child(hb)
	else:
		var t: Dictionary = m.team(tz.winner)
		body.add_child(UI.label("%s WON THE TOSS" % String(t.name).to_upper(), 32, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
		body.add_child(UI.label("and chose to %s first." % ("bat" if tz.elected == "bat" else "bowl"), 24, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		var go := GButton.make("PLAY BALL", "primary", 34)
		go.custom_minimum_size = Vector2(0, 76)
		go.pressed.connect(func(): _begin())
		body.add_child(go)

func _elect(choice: String) -> void:
	if m.s.phase != "toss" or String(m.s.toss.get("elected", "")) != "":
		return
	m.elect(choice)
	_begin()

func _begin() -> void:
	Game.save_match()
	Sfx.crowd_start()
	_next()

# ---- innings break
func _show_break() -> void:
	_clear_action()
	coach_panel.visible = false
	var idx: int = m.s.cur
	var n: Dictionary = m.s.inn[idx]
	var v := UI.vbox([], 12)
	var so: bool = m.s.get("pending_super", false)
	v.add_child(UI.label("SUPER OVER NEXT" if so else "INNINGS BREAK", 40, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var bt: Dictionary = m.team(n.bat)
	v.add_child(UI.hbox([UI.spacer(), Crest.make(bt, 56), UI.label("%s  %d/%d" % [String(bt.name).to_upper(), n.runs, n.wkts], 44, Tok.TEXT, "display"),
		UI.label("(%s ov)" % m.over_text(n.balls), 22, Tok.TEXT_2, "bold"), UI.spacer()], 12))
	var best_b := 0
	var best_w := 0
	for i in 11:
		if n.bc[i].runs > n.bc[best_b].runs: best_b = i
		if n.wc[i].wkts * 100 - n.wc[i].runs > n.wc[best_w].wkts * 100 - n.wc[best_w].runs and n.wc[i].balls > 0: best_w = i
	v.add_child(UI.label("Top scorer: %s %d (%d)" % [Pl.short_name(m.team(n.bat).xi[best_b]), n.bc[best_b].runs, n.bc[best_b].balls], 21, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var wc: Dictionary = n.wc[best_w]
	if wc.balls > 0:
		v.add_child(UI.label("Best bowling: %s %d/%d" % [Pl.short_name(m.team(n.bowl).xi[best_w]), wc.wkts, wc.runs], 21, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.divider())
	if so:
		v.add_child(UI.label("Scores are level! One over each and two wickets in hand.", 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var other: Dictionary = m.team(n.bowl)
		var left: int = n.rules.overs * 6
		var tgt: int = n.runs + 1
		v.add_child(UI.label("%s need %d to win from %d balls (%.2f an over)." % [other.name, tgt, left, tgt * 6.0 / left], 24, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		var you_chase: bool = n.bowl == m.s.user
		v.add_child(UI.label("You are chasing this target." if you_chase else "You are defending this total. Take early wickets.", 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER))
	var hb := UI.hbox([], 12)
	var card := GButton.make("SCORECARD", "secondary", 24)
	card.custom_minimum_size = Vector2(0, 68)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(_open_card)
	hb.add_child(card)
	var go := GButton.make("START SUPER OVER" if so else "START INNINGS %d" % (idx + 2), "primary", 28)
	go.custom_minimum_size = Vector2(0, 68)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		if m.s.phase != "break":
			return   # double tap on START INNINGS
		m.continue_after_break()
		Game.save_match()
		Sfx.play("whoosh")
		_next())
	hb.add_child(go)
	v.add_child(hb)
	_modal(v, 640)

# ---- over plan (bowler + field)
func _open_plan(new_over: bool) -> void:
	if m.s.phase != "play" or not m.user_is_bowling() or (busy and not new_over):
		return
	if auto_until >= 0:
		_stop_auto()
	var inn := m.cur()
	var pick_bowler: bool = new_over and inn.bowler < 0
	var st := {"field": String(inn.field)}
	var v := UI.vbox([], 10)
	v.add_child(UI.label(("SET THE FIELD" if not pick_bowler else "OVER %d  ·  YOUR CALL" % (inn.balls / 6 + 1)), 32, Tok.GOLD, "display"))
	var coach_b := AI.choose_bowler(m) if pick_bowler and _hints_on() else -1
	var blist := UI.vbox([], 6)
	if pick_bowler:
		v.add_child(UI.label("BOWLER", 15, Tok.TEXT_2, "bold"))
		var first_ok := -1
		for b in m.available_bowlers():
			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.disabled = not b.ok
			btn.custom_minimum_size = Vector2(0, 48)
			var wc: Dictionary = b.card
			var left: int = b.left / 6
			var txt := "%s   %s   ·   %s-%d-%d-%d   ·   %d ov left" % [Pl.short_name(b.p), Pl.KIND_LABEL.get(String(b.p.kind), ""), UI.overs_text(wc.balls), wc.maidens, wc.runs, wc.wkts, maxi(left, 0)]
			if not b.ok:
				txt = "%s   (%s)" % [Pl.short_name(b.p), b.reason]
			if b.i == coach_b:
				txt += "   (COACH PICK)"
			btn.text = txt
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.add_theme_font_size_override("font_size", 16)
			btn.clip_text = true
			var bi: int = b.i
			blist.add_child(btn)
			btn.set_meta("i", bi)
			if b.ok and first_ok < 0:
				first_ok = bi
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, 200)
		blist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(blist)
		v.add_child(sc)
		var pre: int = coach_b if coach_b >= 0 else first_ok
		var style_sel := Tok.box(Color("2D4252"), 8, Tok.GOLD, 2, 0, 8)
		var style_n := Tok.box(Tok.ELEVATED, 8, Tok.DIVIDER, 1, 0, 8)
		var apply_sel := func(i: int) -> void:
			for c in blist.get_children():
				c.add_theme_stylebox_override("normal", style_sel if c.get_meta("i") == i else style_n)
				c.add_theme_stylebox_override("hover", style_sel if c.get_meta("i") == i else style_n)
		for c in blist.get_children():
			c.add_theme_stylebox_override("disabled", Tok.box(Color("151E26"), 8, Color("232E37"), 1, 0, 8))
			c.pressed.connect(func():
				Sfx.play("click")
				var i: int = c.get_meta("i")
				m.set_bowler(i)
				apply_sel.call(i)
				fv.preview_field(m, st.field))
		if pre >= 0:
			m.set_bowler(pre)
			apply_sel.call(pre)
		else:
			v.add_child(UI.label("No bowler is available.", 20, Tok.DANGER))
		st.field = Field.suggest_for(m.bowler_p(maxi(inn.bowler, 0)), inn.balls / 6, inn.rules) if inn.field_stale else String(inn.field)
	v.add_child(UI.label("FIELD", 15, Tok.TEXT_2, "bold"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var fbtns := {}
	var desc := UI.label("", 17, Tok.TEXT_2, "body")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 46)
	var show_desc := func() -> void:
		var pr: Dictionary = Field.PRESETS[st.field]
		var t: String = pr.desc + "  [" + ", ".join(pr.tags) + "]"
		if Field.was_adjusted(st.field, inn.balls / 6 < inn.rules.powerplay_overs, inn.rules):
			t += "\nPowerplay: restricted to %d outside the circle, extra fielders are brought in." % inn.rules.pp_outside
		desc.text = t
	var rec_f := Field.suggest_for(m.bowler_p(maxi(inn.bowler, 0)), inn.balls / 6, inn.rules) if inn.bowler >= 0 or pick_bowler else ""
	for id in Field.IDS:
		var b := GButton.make(String(Field.PRESETS[id].name).to_upper() + (" *" if id == rec_f and _hints_on() else ""), "tab", 15)
		b.custom_minimum_size = Vector2(120, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = id == st.field
		fbtns[id] = b
		var fid: String = id
		b.pressed.connect(func():
			st.field = fid
			for k in fbtns:
				fbtns[k].selected = k == fid
			fv.preview_field(m, fid)
			show_desc.call())
		grid.add_child(b)
	v.add_child(grid)
	v.add_child(desc)
	show_desc.call()
	fv.preview_field(m, st.field)
	var hb := UI.hbox([], 10)
	if not pick_bowler:
		var cancel := GButton.make("CANCEL", "secondary", 22)
		cancel.custom_minimum_size = Vector2(0, 60)
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel.pressed.connect(func():
			fv.refresh(m)
			_close_overlay())
		hb.add_child(cancel)
	var ok := GButton.make("START OVER" if pick_bowler else "APPLY FIELD", "primary", 28)
	ok.custom_minimum_size = Vector2(0, 60)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(func():
		if m.cur().bowler < 0:
			Game.notify("Choose a bowler first.", "error")
			return
		m.set_field(st.field)
		Game.save_match()
		_close_overlay()
		if pick_bowler:
			_next()
		else:
			fv.refresh(m)
			_hud())
	hb.add_child(ok)
	v.add_child(hb)
	_modal(v, 600, 0.35, true)

# ---- scorecard
func _open_card() -> void:
	if m.s.cur < 0 or m.s.inn.is_empty():
		return   # no innings yet (toss pending)
	var was_play := overlay != null
	var v := UI.vbox([], 8)
	var tabs := UI.hbox([], 8)
	var holder := UI.vbox([], 0)
	var sc := UI.scroll(holder)
	sc.custom_minimum_size = Vector2(0, 760)
	var show := func(i: int) -> void:
		for c in holder.get_children():
			c.queue_free()
		holder.add_child(ScorecardView.build(m, i))
	var btns: Array = []
	for i in m.s.inn.size():
		if m.s.inn[i].synthetic:
			continue
		var b := GButton.make(String(m.team(m.s.inn[i].bat).abbr) + (" · SO" if m.s.inn[i].so else ""), "tab", 20)
		b.custom_minimum_size = Vector2(110, 46)
		var ii: int = i
		b.pressed.connect(func():
			for x in btns: x[1].selected = x[0] == ii
			show.call(ii))
		tabs.add_child(b)
		btns.append([i, b])
	tabs.add_child(UI.spacer())
	var close := GButton.make("CLOSE", "primary", 22)
	close.custom_minimum_size = Vector2(130, 46)
	close.pressed.connect(func(): _restore_phase_ui())
	tabs.add_child(close)
	v.add_child(tabs)
	v.add_child(sc)
	var cur_i: int = m.s.cur
	if m.s.inn[cur_i].synthetic:
		cur_i = maxi(cur_i - 1, 0)
	for x in btns: x[1].selected = x[0] == cur_i
	show.call(cur_i)
	_modal(v, 760, 0.7, false, true)

# ---- pause
func on_back() -> void:
	if overlay != null and is_instance_valid(overlay) and overlay.get_meta("pause", false):
		_restore_phase_ui()
	else:
		_open_pause()

func _restore_phase_ui() -> void:
	_close_overlay()
	match String(m.s.phase):
		"toss": _show_toss()
		"break": _show_break()
		"done": _to_result()
		_:
			if pending or not busy:
				pending = false
				_next()

func on_app_pause() -> void:
	if (overlay == null or not is_instance_valid(overlay)) and m.s.phase == "play":
		_open_pause()

func _open_pause() -> void:
	if m.s.phase == "done":
		return
	var v := UI.vbox([], 12)
	v.add_child(UI.label("PAUSED", 44, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var ctx: Dictionary = Game.cm_ctx
	var res := GButton.make("RESUME", "primary", 30)
	res.custom_minimum_size = Vector2(0, 68)
	res.pressed.connect(func(): _restore_phase_ui())
	v.add_child(res)
	var card := GButton.make("SCORECARD", "secondary", 24)
	card.pressed.connect(_open_card)
	v.add_child(card)
	var opts := UI.hbox([], 10)
	var snd := GButton.make("SOUND: " + ("OFF" if Game.setting("mute") else "ON"), "secondary", 20)
	snd.pressed.connect(func():
		Game.set_setting("mute", not Game.setting("mute"))
		Sfx.apply(Game.profile.settings)
		snd.text = "SOUND: " + ("OFF" if Game.setting("mute") else "ON"))
	snd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts.add_child(snd)
	var hint := GButton.make("HINTS: " + ("ON" if Game.setting("hints") else "OFF"), "secondary", 20)
	hint.pressed.connect(func():
		Game.set_setting("hints", not Game.setting("hints"))
		hint.text = "HINTS: " + ("ON" if Game.setting("hints") else "OFF"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts.add_child(hint)
	v.add_child(opts)
	v.add_child(UI.divider())
	var save_exit := GButton.make("SAVE & EXIT TO MENU", "secondary", 22)
	save_exit.pressed.connect(func():
		Game.save_match()
		Sfx.crowd_stop()
		Game.clear_stack()
		Game.go("menu", {}, false))
	v.add_child(save_exit)
	if ctx.get("mode", "") != "tournament":
		var again := GButton.make("RESTART MATCH", "ghost", 20)
		again.pressed.connect(func(): _confirm("Restart this match from the toss?", "RESTART", _restart))
		v.add_child(again)
	var ab := GButton.make("ABANDON MATCH" if ctx.get("mode", "") != "tournament" else "FORFEIT MATCH", "danger", 20)
	ab.pressed.connect(func(): _confirm("Abandon this match? It will not count towards your record." if ctx.get("mode", "") != "tournament" else
		"Forfeit this tournament match? It counts as a loss.", "CONFIRM", _abandon))
	v.add_child(ab)
	var pl := _modal(v, 460, 0.72, false, true)
	pl.set_meta("pause", true)

func _confirm(text: String, ok_text: String, action: Callable) -> void:
	var v := UI.vbox([], 14)
	v.add_child(UI.label(text, 26, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var hb := UI.hbox([], 10)
	var no := GButton.make("BACK", "secondary", 24)
	no.custom_minimum_size = Vector2(0, 60)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(_open_pause)
	var yes := GButton.make(ok_text, "danger", 24)
	yes.custom_minimum_size = Vector2(0, 60)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(action)
	hb.add_child(no)
	hb.add_child(yes)
	v.add_child(hb)
	var lbl: Label = v.get_child(0)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(440, 0)
	_modal(v, 440, 0.8)

func _restart() -> void:
	var ctx: Dictionary = Game.cm_ctx
	var sc_id: String = m.s.scenario
	Game.discard_match()
	if sc_id != "":
		for sc in Content.SCENARIOS:
			if sc.id == sc_id:
				Game.start_scenario(sc)
				return
	Game.go("setup", {"mode": ctx.get("mode", "quick")}, false)

func _abandon() -> void:
	var ctx: Dictionary = Game.cm_ctx
	Sfx.crowd_stop()
	if ctx.get("mode", "") == "tournament":
		Game.forfeit_tournament_match()
	Game.discard_match()
	Game.clear_stack()
	Game.go("menu", {}, false)

# ------------------------------------------------------------------------------------------------ end of match
func _to_result() -> void:
	if dead:
		return
	Sfx.crowd_stop()
	var summary := Game.complete_match()
	Game.go("result", summary, false)
