extends Control
## Live match. Presents the authoritative engine; it only ever *asks* the engine to play a ball and then animates the
## event it gets back. Nothing in here can change an outcome.

const INTENTS := [
	[1, "ROTATE", Tok.INTENT_1], [2, "PUSH", Tok.INTENT_2], [3, "FIND GAP", Tok.INTENT_3],
	[4, "BOUNDARY", Tok.INTENT_4], [6, "GO BIG", Tok.INTENT_6]]
const RISK := {1: 1, 2: 2, 3: 3, 4: 4, 6: 5}
const INTENT_HINT := {1: "ROTATE: low risk, keep the strike moving.", 2: "PUSH: build pressure with quick runs.",
	3: "FIND GAP: place it between fielders.", 4: "BOUNDARY: high reward, more risk.", 6: "GO BIG: maximum risk, maximum reward."}
const LINES := [["off", "OFF"], ["stumps", "STUMPS"], ["leg", "LEG"]]
const TACTICS := [["control", "CONTROL"], ["none", "NORMAL"], ["attack", "ATTACK"]]
const SPEEDS := [0.0, 1.0, 2.0, 3.0]    # the labels below say exactly this
const SPEED_NAMES := ["SKIP", "1x", "2x", "3x"]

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
var bat_av_holder: Control
var bowl_av_holder: Control
var bowl_sub: Label
var bowl_title: Label
var part_lbl: Label
var over_row: Container
var over_title: Label
var last_head: Label
var last_text: Label
var coach_lbl: Label
var coach_panel: Control
var action_holder: PanelContainer
var banner: Label
var fh_badge: Label
var btn_tactics: GButton
var btn_assist: GButton
var btn_declare: GButton
var _assist_token := 0
var _focus_auto := false      # true while the balls of other players are being played for you (player career)
var btn_auto: GButton
var btn_speed: GButton
var _tiles: Array = []
var _bowl_btn: GButton
var _tip_lbl: Label
var _sum_lbl: Label
var _hint_extra := ""
var _line_btns: Array = []
var _tac_btns: Array = []

func setup(_a: Dictionary) -> void:
	m = Game.cm
	if m == null:
		Game.go("menu", {}, false)
		return
	UI.bpo = Rules.bpo(m.s.rules)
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
	fwrap.custom_minimum_size = Vector2(0, 250)
	fwrap.clip_contents = true
	root.add_child(fwrap)
	fv = FieldView.new()
	fv.edited.connect(_on_field_edited)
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
	fh_badge = UI.label("FREE HIT", 24, Tok.INK, "display", HORIZONTAL_ALIGNMENT_CENTER)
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

func _set_avatar(holder: Control, p: Dictionary, team: Dictionary, gear: String) -> void:
	## A portrait of whoever is at the crease or bowling; rebuilt only when the person (or the side) changes.
	var key := String(p.get("id", "")) + "|" + String(team.get("id", ""))
	if holder.has_meta("av") and String(holder.get_meta("av")) == key:
		return
	holder.set_meta("av", key)
	for c in holder.get_children():
		c.queue_free()
	var av := Avatar.make(p, team, 80.0, gear)
	av.ring = Color(team.c2) if gear == "helmet" else Color(1, 1, 1, 0.0)
	holder.add_child(av)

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
	pp_badge = UI.label("", 15, Tok.INK, "bold", HORIZONTAL_ALIGNMENT_CENTER)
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
	c1[0].size_flags_stretch_ratio = 1.2
	for i in 2:
		var l := UI.label("", 20, Tok.TEXT, "bold")
		l.clip_text = true
		var sl := UI.label("", 16, Tok.TEXT_2, "body")
		sl.clip_text = true
		c1[1].add_child(l)
		c1[1].add_child(sl)
		bat_lbls.append([l, sl])
	part_lbl = c1[1].get_child(0)   # the card title carries the partnership: one row less
	part_lbl.clip_text = true
	bat_av_holder = Control.new()
	bat_av_holder.custom_minimum_size = Vector2(80, 80)
	bat_av_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c1[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c1[0].remove_child(c1[1])
	c1[0].add_child(UI.hbox([bat_av_holder, c1[1]], 10))
	row.add_child(c1[0])
	var c2 := _card("BOWLING")
	c2[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bowl_title = c2[1].get_child(0)
	bowl_title.clip_text = true
	bowl_lbl = UI.label("", 20, Tok.TEXT, "bold")
	bowl_lbl.clip_text = true
	bowl_sub = UI.label("", 16, Tok.TEXT_2, "body")
	bowl_sub.clip_text = true
	c2[1].add_child(bowl_lbl)
	c2[1].add_child(bowl_sub)   # style and overs used share this row
	bowl_av_holder = Control.new()
	bowl_av_holder.custom_minimum_size = Vector2(80, 80)
	bowl_av_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c2[1].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c2[0].remove_child(c2[1])
	c2[0].add_child(UI.hbox([bowl_av_holder, c2[1]], 10))
	row.add_child(c2[0])
	# One strip: this over's balls, then the last resolved ball (kept until the next ball resolves).
	var c3 := PanelContainer.new()
	c3.add_theme_stylebox_override("panel", Tok.box(Color(Tok.SURFACE, 0.93), 12, Tok.DIVIDER, 1, 0, 10))
	var cv := UI.vbox([], 6)
	c3.add_child(cv)
	var top := UI.hbox([], 8)
	over_title = UI.label("OVER 1", 16, Tok.GOLD, "bold")
	over_title.custom_minimum_size = Vector2(150, 0)
	over_row = HFlowContainer.new()          # an over with many extras wraps to a second line instead of running off the card
	over_row.add_theme_constant_override("h_separation", 4)
	over_row.add_theme_constant_override("v_separation", 4)
	over_row.custom_minimum_size = Vector2(0, 44)
	over_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(over_title)
	top.add_child(over_row)
	cv.add_child(top)
	cv.add_child(UI.divider())
	var bot := UI.hbox([], 12)
	last_head = UI.label("", 32, Tok.TEXT_2, "display")
	last_head.custom_minimum_size = Vector2(200, 0)
	last_head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	last_text = UI.label("", 17, Tok.TEXT, "body")
	last_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# room for the two lines it is allowed to show (a one-line box made every two-line sentence end in an ellipsis)
	var lt_line: float = last_text.get_theme_font("font").get_height(last_text.get_theme_font_size("font_size")) + last_text.get_theme_constant("line_spacing")
	last_text.custom_minimum_size = Vector2(200, ceilf(lt_line * 2.0) + 2.0)
	last_text.max_lines_visible = 2
	last_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # an unusually long sentence ends in an ellipsis; the full text is in the commentary feed
	last_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot.add_child(last_head)
	bot.add_child(last_text)
	cv.add_child(bot)
	col.add_child(c3)
	# Coach: a single quiet line (no card, no title) so the field keeps the room.
	coach_lbl = UI.label("", 20, Tok.GOLD_LIGHT, "bold")
	coach_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coach_lbl.custom_minimum_size = Vector2(300, 0)
	coach_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coach_lbl.max_lines_visible = 2
	coach_panel = UI.margin(coach_lbl, 10, 2, 10, 2)
	col.add_child(coach_panel)
	return col

func _build_bottom() -> Control:
	var h := UI.hbox([], 6)
	var mk := func(t: String, cb: Callable) -> GButton:
		var b := GButton.make(t, "ghost", 18)      # utilities are quieter than the decision dock above them
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(cb)
		h.add_child(b)
		return b
	mk.call("PAUSE", _open_pause).glyph = "pause"
	btn_tactics = mk.call("FIELD", func(): _open_tactics_or_odds())
	btn_tactics.visible = false          # shown only while the player is bowling in a live match (see _hud)
	btn_tactics.glyph = "field"
	mk.call("CARD", _open_card).glyph = "card"
	h.add_child(UI.spacer(false, 10))        # utilities left, auto-play and speed right: SIM OVER is never beside the decision
	btn_auto = mk.call("SIM OVER", _toggle_auto)
	btn_auto.glyph = "sim"
	btn_assist = mk.call("COACH", _toggle_assist)
	btn_assist.glyph = "sim"
	btn_assist.visible = false
	btn_declare = mk.call("DECLARE", _open_declare)
	btn_declare.visible = false          # a Test captain only, while his side bats
	btn_speed = mk.call("", _cycle_speed)
	btn_speed.glyph = "speed"
	_update_speed_btn()
	return h

# ------------------------------------------------------------------------------------------------ flow
func _resume() -> void:
	if dead:
		return
	_next()

func _speed() -> float:
	return SPEEDS[clampi(int(Game.setting("anim")), 0, 3)]

func _cycle_speed() -> void:
	var cur_sp := clampi(int(Game.setting("anim")), 0, 3)
	Game.set_setting("anim", {1: 2, 2: 3, 3: 0, 0: 1}[cur_sp])        # 1x, 2x, 3x, SKIP and round again
	_update_speed_btn()

func _update_speed_btn() -> void:
	btn_speed.text = SPEED_NAMES[clampi(int(Game.setting("anim")), 0, 3)]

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
	if auto_until >= 0 and SimOver.decide(m, auto_until) == "stop":
		_stop_auto()          # hand control back at the end of the over, before any decision for the next one
	if m.user_is_bowling() and inn.bowler < 0:
		_open_plan(true)
		_clear_action()
		return
	if auto_until >= 0:
		_auto_ball()
		return
	if m.focus_mode() and not m.user_acts_now():
		_focus_auto = true                 # not your ball: the team plays it, instantly, until your player is next involved
		_clear_action()
		_auto_ball()
		return
	_focus_auto = false
	if _assist_on() and m.s.phase == "play":
		_build_assist_action()
		_schedule_assist_ball()
		return
	_build_action()

# ------------------------------------------------------------------------------------------------ assistant coach
func _coach_available() -> bool:
	return bool(m.s.meta.get("coach", false)) and not m.focus_mode()

func _assist_on() -> bool:
	return _coach_available() and bool(m.s.meta.get("assist", false))

func _plan_state() -> Dictionary:
	var p: Dictionary = m.s.meta.get("plan", {})
	for k in ["stance", "plan", "line", "type"]:
		if not p.has(k):
			p[k] = "auto"
	return p

func _set_plan(k: String, v: String) -> void:
	var p := _plan_state()
	p[k] = v
	m.s.meta["plan"] = p
	Game.save_match()

func _toggle_assist() -> void:
	if not _coach_available() or m.s.phase != "play":
		return
	m.s.meta["assist"] = not _assist_on()
	Game.save_match()
	_assist_token += 1
	if not busy and overlay == null:
		_next()

func _schedule_assist_ball() -> void:
	_assist_token += 1
	var tok := _assist_token
	var sp := _speed()
	await get_tree().create_timer(0.8 / maxf(sp, 1.0)).timeout
	_assist_try(tok)

func _assist_try(tok: int) -> void:
	if dead or tok != _assist_token or not _assist_on() or busy or m.s.phase != "play":
		return
	if overlay != null and is_instance_valid(overlay):          # the captain is looking at something: wait until it is closed
		get_tree().create_timer(0.4).timeout.connect(func(): _assist_try(tok))
		return
	var inn := m.cur()
	if m.user_is_bowling() and inn.bowler < 0:
		return
	var pl := _plan_state()
	if m.user_is_batting():
		_play_bat(Coach.bat_intent(m, String(pl.stance)))
	else:
		_play_bowl(Coach.bowl_delivery(m, pl))

func _chip_row(label: String, key: String, options: Array) -> Control:
	## One row of exclusive choices written into the plan (value ids are the engine's; labels are for people).
	var row := UI.hbox([], 5)
	var lb := UI.label(label, 15, Tok.TEXT_2, "bold")
	lb.custom_minimum_size = Vector2(72, 0)
	row.add_child(lb)
	var btns: Array = []
	var cur := String(_plan_state()[key])
	for o in options:
		var b := GButton.make(String(o[1]), "tab", 16)
		b.custom_minimum_size = Vector2(0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = String(o[0]) == cur
		var ov: String = o[0]
		b.pressed.connect(func():
			_set_plan(key, ov)
			for q in btns:
				q[1].selected = q[0] == ov
			if key == "stance" and _stance_desc != null and is_instance_valid(_stance_desc):
				_stance_desc.text = String(_stance_words.get(ov, ""))
			_assist_note())
		row.add_child(b)
		btns.append([ov, b])
	return row

func _assist_note() -> void:
	## The coach's line for the captain: what it is doing and, when the field no longer suits, what it advises (the captain decides).
	var adv := Coach.advice(m, m.user_is_batting())
	coach_lbl.text = "COACH  ·  " + String(adv.text)
	coach_panel.visible = true
	if _advice_btn != null and is_instance_valid(_advice_btn):
		_advice_btn.visible = String(adv.field) != ""
		if String(adv.field) != "":
			_advice_btn.text = "APPLY " + String(Field.PRESETS[adv.field].name).to_upper()
			_advice_field = String(adv.field)

var _advice_btn: GButton
var _field_desc_cb := Callable()
var _field_ok_btn: GButton
var _stance_desc: Label
var _stance_words := {}
var _advice_field := ""

func _build_assist_action() -> void:
	_clear_action()
	var inn := m.cur()
	var v := UI.vbox([], 6)
	action_holder.add_child(v)
	if m.user_is_batting():
		v.add_child(_chip_row("BATTING", "stance", [["auto", "AUTO"], ["defend", "DEFEND"], ["balanced", "BALANCED"], ["attack", "ATTACK"]]))
		var sd := UI.label("", 17, Tok.TEXT_2, "body")
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sd.custom_minimum_size = Vector2(300, 0)
		var words := {"auto": "AUTO reads the game: it chases when the rate climbs and protects wickets when you are ahead.",
			"defend": "DEFEND: wickets matter most. Mostly ones and twos; big shots only when the chase demands them.",
			"balanced": "BALANCED: a steady mix of runs and safety.", "attack": "ATTACK: runs first. More boundaries, more risk of getting out."}
		sd.text = String(words[String(_plan_state().stance)])
		_stance_desc = sd
		_stance_words = words
		v.add_child(sd)
		Game.show_tip("assist_bat", "The assistant coach picks each shot from the situation and the odds. Choose DEFEND or ATTACK to change how it plays. COACH OFF gives you the shots.")
	else:
		v.add_child(_chip_row("PLAN", "plan", [["auto", "AUTO"], ["control", "CONTROL"], ["none", "NORMAL"], ["attack", "ATTACK"]]))
		v.add_child(_chip_row("LINE", "line", [["auto", "AUTO"], ["off", "OFF"], ["stumps", "STUMPS"], ["leg", "LEG"]]))
		var types: Array = [["auto", "AUTO"]]
		for d in m.deliveries(inn.bowler):
			if d.ok:
				types.append([String(d.type), String(d.label).to_upper()])
		v.add_child(_chip_row("BALL", "type", types))
		Game.show_tip("assist_bowl", "You choose the bowler and the field each over. The coach bowls each ball inside your plan. Change the plan, line or ball type any time; FIELD changes the field.")
	_advice_btn = GButton.make("", "secondary", 18)
	_advice_btn.custom_minimum_size = Vector2(0, 50)
	_advice_btn.visible = false
	_advice_btn.pressed.connect(func():
		if _advice_field != "" and m.user_is_bowling() and m.cur().bowler >= 0:
			m.set_field(_advice_field)
			Game.save_match()
			fv.refresh(m)
			_assist_note())
	v.add_child(_advice_btn)
	_assist_note()
	UI.appear(v, Vector2.ZERO, 0.18)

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
	if busy or not SimOver.can_start(m):
		return
	auto_until = SimOver.target_over(m)
	Game.notify("SIM OVER plays the rest of this over with a standard captain and stops at the over's end or a wicket. Tap STOP to take over.")
	btn_auto.text = "STOP"
	btn_auto.selected = true
	if not busy:
		_next()

func _open_declare() -> void:
	if m.s.phase != "play" or not m.can_declare() or m.cur().bat != m.s.user or busy:
		return
	var inn := m.cur()
	var lead: int = m.test_lead()
	var v := UI.vbox([], 12)
	v.add_child(UI.label("DECLARE?", 40, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER))
	var sit := "%d/%d, a lead of %d" % [inn.runs, inn.wkts, lead] if lead > 0 else ("%d/%d, still %d behind" % [inn.runs, inn.wkts, -lead])
	var l1 := UI.label("Close the innings at %s. About %d overs of the match are left." % [sit, m.balls_left(inn) / Rules.bpo(inn.rules)], 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l1.custom_minimum_size = Vector2(300, 0)
	v.add_child(l1)
	if lead <= 0:
		var l2 := UI.label("You have not passed their total yet. Declaring now hands them the match unless you can still bowl them out twice.", 18, Tok.WARN, "body", HORIZONTAL_ALIGNMENT_CENTER)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l2.custom_minimum_size = Vector2(300, 0)
		v.add_child(l2)
	var hb := UI.hbox([], 12)
	var keep := GButton.make("KEEP BATTING", "secondary", 24)
	keep.custom_minimum_size = Vector2(0, 68)
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep.pressed.connect(_close_overlay)
	hb.add_child(keep)
	var go := GButton.make("DECLARE", "primary", 26)
	go.custom_minimum_size = Vector2(0, 68)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		if m.declare():
			Game.save_match()
			Sfx.play("whoosh")
			_close_overlay()
			_next())
	hb.add_child(go)
	v.add_child(hb)
	_modal(v, 620)

func _stop_auto() -> void:
	auto_until = -1
	btn_auto.text = "SIM OVER"
	btn_auto.selected = false

func _play_bat(intent: int) -> void:
	if busy or m.s.phase != "play":
		return
	busy = true
	_lock_action(str(intent))
	var ev := m.step_user_bat(intent)
	if ev.is_empty():
		busy = false
		_build_action()
		return
	_present(ev)

func _play_bowl(dv: Dictionary) -> void:
	if busy or m.s.phase != "play":
		return
	busy = true
	last_dv = dv.duplicate()
	_lock_action(String(dv.get("type", "")))
	var ev := m.step_user_bowl(dv)
	if ev.is_empty():                       # the engine refused (stale or illegal choice): nothing was bowled, let the player choose again
		busy = false
		Game.notify("That delivery is not available right now.", "error")
		_build_action()
		return
	_present(ev)

func _present(ev: Dictionary) -> void:
	Game.save_match()                       # the ball is fully resolved: checkpoint before any visuals
	_warm_hints()
	var sp := 0.0 if _focus_auto else _speed()
	Sfx.play("whoosh", 0.5)
	fv.play(ev, sp)
	get_tree().create_timer(0.55 / maxf(sp, 1.0)).timeout.connect(func(): if not dead: _sfx(ev))
	await fv.anim_done
	if dead:
		return
	_after(ev)

func _music_level(inn: Dictionary, info: Dictionary) -> void:
	## Presentation only: the score follows the situation (phase, chase pressure, wickets); it never feeds back into the engine.
	var x := 0.18
	if info.powerplay:
		x = 0.3
	var left: int = inn.rules.overs * Rules.bpo(inn.rules) - inn.balls
	if left <= maxi(Rules.death_overs(inn.rules), 1) * Rules.bpo(inn.rules):
		x += 0.25
	if inn.target > 0:
		var pr: float = clampf((float(info.rrr) - Rules.par_rate(inn.rules)) / (Rules.par_rate(inn.rules) * 0.8) + float(inn.wkts) * 0.04, 0.0, 1.0)
		x = maxf(x, 0.2 + pr * 0.8)
		if left <= 12:
			x += 0.2
	Sfx.music_intensity(x)

func _sfx(ev: Dictionary) -> void:
	var intent := int(ev.get("intent", 2))
	if not ev.wicket.is_empty():
		Sfx.play("wicket")
		Sfx.duck(4.0, 2.2)
		Sfx.crowd_swell(0.6)
		Haptics.play("wicket")
	elif ev.boundary == 6:
		Sfx.play("six")
		Sfx.duck(5.0, 2.8)
		Sfx.crowd_swell(1.0)
		Haptics.play("six")
	elif ev.boundary == 4:
		Sfx.play("four")
		Sfx.duck(3.0, 1.8)
		Sfx.crowd_swell(0.6)
		Haptics.play("four")
	elif ev.extra == "wide":
		Sfx.play("wide")
	elif ev.extra == "noball":
		Sfx.play("noball")
		Haptics.play("error")
	elif ev.runs > 0 or ev.bat_runs > 0:
		Sfx.play_hit(intent)
		Haptics.play("run")
	else:
		Sfx.play("dot", 0.9)
		Haptics.play("dot")

func _after(ev: Dictionary) -> void:
	_hud()
	var host: Control = fv.get_parent()
	var inn_ev: Dictionary = m.s.inn[ev.inn] if ev.has("inn") else m.cur()
	var team_col := Color(String(m.s.teams[inn_ev.bat].c1))
	var who := Pl.short_name(_batter_of(ev))
	if not ev.wicket.is_empty():
		var how := String(ev.wicket.get("how", ""))
		Moment.show_on(host, "WICKET!", ("%s  ·  %s" % [String(ev.wicket.get("out_name", who)), how]) if how != "" else String(ev.wicket.get("out_name", who)), Tok.BTN_DANGER.darkened(0.1), Color.WHITE, 96, 0.85, fv, 9.0)
		_stop_auto()
	elif ev.milestone != "":
		Moment.show_on(host, "CENTURY!" if ev.milestone == "100" else "FIFTY!", who.to_upper(), Tok.GOLD_DARK, Tok.ON_GOLD, 92, 0.9, fv, 4.0)
		Sfx.play("cheer")
		Haptics.play("milestone")
	elif ev.boundary == 6:
		Moment.show_on(host, "SIX!", who, team_col.darkened(0.15), Tok.readable_on(team_col.darkened(0.15)), 110, 0.75, fv, 7.0)
		Confetti.burst(host, host.size * 0.5, 40)
	elif ev.boundary == 4:
		Moment.show_on(host, "FOUR!", who, team_col.darkened(0.3), Tok.readable_on(team_col.darkened(0.3)), 96, 0.55, fv, 3.0)
	elif ev.extra == "wide":
		Moment.show_on(host, "WIDE", "", Tok.WARN_DARK, Tok.WARN, 64, 0.3)
	elif ev.extra == "noball":
		Moment.show_on(host, "NO BALL", "FREE HIT NEXT", Tok.WARN_DARK, Tok.WARN, 70, 0.45)
	var delay := Pacing.after_delay(ev, 0.0 if _focus_auto else _speed(), auto_until >= 0 or _focus_auto)    # presentation timing, shared with tests/experience.gd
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
	tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(banner, "modulate:a", 0.0, 0.25)

# ------------------------------------------------------------------------------------------------ HUD
func _hud() -> void:
	if m.s.inn.is_empty():     # toss phase: no innings yet (the pause-menu hint toggle can call this)
		return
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
	if Rules.is_test(inn.rules):
		top_over.text = "(%s ov)" % m.over_text(inn.balls)
		var lead: int = int(info.lead)
		top_l1.text = "INNINGS %d  ·  DAY %d" % [int(inn.idx) + 1, int(info.day)]
		if inn.target > 0:
			top_l2.text = "NEED %d  ·  %d OV LEFT" % [info.need, int(info.left) / Rules.bpo(inn.rules)]
		else:
			top_l2.text = ("LEAD BY %d" % lead) if lead > 0 else (("TRAIL BY %d" % -lead) if lead < 0 else "SCORES LEVEL")
	elif inn.target > 0:
		top_l1.text = "TARGET %d" % inn.target
		top_l2.text = "NEED %d OFF %d  ·  RRR %.2f" % [info.need, info.left, info.rrr]
	else:
		var proj := int(round(info.crr * inn.rules.overs)) if inn.balls > 0 else 0
		top_l1.text = ("SUPER OVER" if inn.so else "1ST INNINGS")
		top_l2.text = "CRR %.2f%s" % [info.crr, ("  ·  PROJ %d" % proj) if inn.balls >= 12 else ""]
	if inn.target > 0:
		var ratio := clampf(float(inn.runs) / float(maxi(inn.target, 1)), 0.0, 1.0)
		# Pressure: required rate against the rate the innings has been scoring, plus wickets lost.
		var pr: float = clampf((float(info.rrr) - Rules.par_rate(inn.rules)) / (Rules.par_rate(inn.rules) * 0.8) + float(inn.wkts) * 0.04, 0.0, 1.0)
		tension.set_state(ratio, pr)
	elif Rules.is_test(inn.rules):
		tension.set_state(clampf(1.0 - float(info.left) / float(Rules.test_total_balls(inn.rules)), 0.0, 1.0), -1.0)
	else:
		tension.set_state(float(inn.balls) / float(maxi(inn.rules.overs * Rules.bpo(inn.rules), 1)), -1.0)
	_music_level(inn, info)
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
		bat_lbls[k][1].text = ("%s · %d×4 %d×6 · SR %s" % ["RHB" if String(p.hand) == "R" else "LHB", bc.fours, bc.sixes, UI.sr(bc.runs, bc.balls)]) if bc.balls > 0 else ("%s · yet to face" % ("RHB" if String(p.hand) == "R" else "LHB"))
	part_lbl.text = "BATTING  ·  STAND %d (%d)" % [inn.part.runs, inn.part.balls]
	_set_avatar(bat_av_holder, xi[inn.striker], bt, "helmet")
	# bowler
	var wt: Dictionary = m.s.teams[inn.bowl]
	if inn.bowler >= 0:
		var bp: Dictionary = wt.xi[inn.bowler]
		var wc: Dictionary = inn.wc[inn.bowler]
		var bfont: Font = bowl_lbl.get_theme_font("font")
		bowl_lbl.text = UI.fit(Pl.short_name(bp), bfont, bowl_lbl.get_theme_font_size("font_size"), 200.0)
		var fig := "%s-%d-%d-%d" % [UI.overs_text(wc.balls), wc.maidens, wc.runs, wc.wkts]
		_set_avatar(bowl_av_holder, bp, wt, "cap")
		var quota: int = int(inn.rules.max_bowler_overs)
		bowl_sub.text = UI.fit(fig + "  ·  " + String(Pl.KIND_LABEL.get(String(bp.kind), "")), bowl_sub.get_theme_font("font"), bowl_sub.get_theme_font_size("font_size"), 200.0)
		bowl_title.text = "BOWLING  ·  %d OF %d OV" % [(wc.balls + Rules.bpo(inn.rules) - 1) / Rules.bpo(inn.rules), quota]
		if Rules.is_test(inn.rules):
			bowl_title.text = "BOWLING  ·  %d OV" % ((wc.balls + Rules.bpo(inn.rules) - 1) / Rules.bpo(inn.rules))       # a Test bowler has no quota
	else:
		bowl_title.text = "BOWLING"
		bowl_lbl.text = "Next over…"
		bowl_sub.text = "You choose the bowler" if m.user_is_bowling() else "Opposition captain choosing"
	_hud_over()
	_update_last()
	var can_field: bool = m.user_is_bowling() and m.s.phase == "play"
	btn_tactics.visible = m.s.phase == "play" and (not m.focus_mode() or (m.user_is_batting() and m.user_acts_now()))     # while bowling: FIELD (set the field); while batting: ODDS (the exact chances), never a dead control; in a player career the captain sets the field
	btn_tactics.disabled = m.s.phase != "play" or (m.user_is_bowling() and not can_field)
	btn_tactics.text = "FIELD" if m.user_is_bowling() else "ODDS"
	btn_tactics.glyph = "field" if m.user_is_bowling() else "odds"
	coach_panel.visible = coach_panel.visible and m.user_is_batting()
	btn_declare.visible = m.s.phase == "play" and m.can_declare() and m.cur().bat == m.s.user and not _focus_auto
	btn_assist.visible = _coach_available() and m.s.phase == "play"
	btn_assist.text = "COACH ON" if _assist_on() else "COACH OFF"
	btn_assist.selected = _assist_on()
	btn_auto.visible = not m.focus_mode() and not _coach_available()           # SIM OVER is for running a whole side; a player career already plays the other balls for you

func _update_last() -> void:
	## Last-ball panel: derived only from the engine's innings log, so it is identical after a resume.
	var inn := m.cur()
	if inn.log.is_empty():
		last_head.text = "NEW INNINGS" if inn.target <= 0 else "THE CHASE"
		last_head.add_theme_color_override("font_color", Tok.TEXT_2)
		if inn.target > 0:
			var info := m.info()
			last_text.text = "%d to win from %d balls." % [info.need, info.left]
		else:
			last_text.text = "First ball of the innings. Make your call."
		return
	var e: Dictionary = inn.log.back()
	var k: String = e.kind
	var sym: String = e.sym
	var head := ""
	var col: Color = Tok.TEXT
	if e.w:
		head = "WICKET"; col = Tok.DANGER.lightened(0.25)
	elif k == "six":
		head = "SIX"; col = Tok.GOLD_LIGHT
	elif k == "four":
		head = "FOUR"; col = Tok.GOLD
	elif k == "wide":
		head = "WIDE" if e.runs <= 1 else "WIDE +%d" % (e.runs - 1); col = Tok.WARN
	elif k == "noball":
		head = "NO BALL"; col = Tok.WARN
	elif k == "bye":
		head = "LEG BYE" if sym.begins_with("Lb") else "BYE"; col = Tok.TEXT_2
	elif int(e.runs) == 0:
		head = "DOT BALL"; col = Tok.TEXT_2
	else:
		head = "%d RUN%s" % [e.runs, "" if int(e.runs) == 1 else "S"]
	last_head.text = head
	last_head.add_theme_color_override("font_color", col)
	last_text.text = "%s  %s" % [e.label, String(e.text)]

func _hud_over() -> void:
	var inn := m.cur()
	for c in over_row.get_children():
		over_row.remove_child(c)    # out of the layout immediately: queue_free alone leaves the old chips visible until the frame ends
		c.queue_free()
	var ov: Array = inn.overs.back()
	var title := "OVER %d" % (inn.overs.size())
	if ov.is_empty() and inn.overs.size() >= 2:
		ov = inn.overs[inn.overs.size() - 2]
		title = "OVER %d (DONE)" % (inn.overs.size() - 1)
	var legal_n := 0
	for b in ov:
		if bool(b.get("legal", true)):
			legal_n += 1
	over_title.text = "%s  %d/6" % [title, legal_n] if not title.ends_with("(DONE)") else title
	for b in ov:
		var d := BallDot.new()
		d.sym = b.sym
		d.kind = b.kind
		d.legal = bool(b.get("legal", true))
		over_row.add_child(d)

## Thin progress strip: chase progress (or innings progress), tinted by pressure on the batting side.
class Tension extends Control:
	var v := 0.0
	var pressure := -1.0
	func _init() -> void:
		custom_minimum_size = Vector2(0, 12)
	func set_state(val: float, pr: float) -> void:
		v = val
		pressure = pr
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.08), true)
		var w := size.x * clampf(v, 0.0, 1.0)
		if w <= 0.0:
			return
		if pressure < 0.0:
			draw_rect(Rect2(0, 0, w, size.y), Tok.GOLD_DARK, true)
			return
		# gradient from calm green at the start of the bar to the current pressure colour at its tip
		var tip := _ramp(pressure)
		var n := maxi(int(w / 6.0), 1)
		for i in n:
			var k := float(i) / float(maxi(n - 1, 1))
			var x0 := w * float(i) / n
			draw_rect(Rect2(x0, 0, w / n + 1.0, size.y), _ramp(pressure * k), true)
		draw_rect(Rect2(w - 3.0, 0, 3.0, size.y), tip.lightened(0.35), true)
	static func _ramp(p: float) -> Color:
		return Tok.SUCCESS.lerp(Tok.WARN, clampf(p * 2.0, 0.0, 1.0)).lerp(Tok.DANGER, clampf(p * 2.0 - 1.0, 0.0, 1.0))

class BallDot extends Control:
	var sym := ""
	var kind := "dot"
	var legal := true        # false for wides and no-balls, whatever else happened on the ball (a no-ball run-out is still a diamond)
	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)
	func _draw() -> void:
		var c := size * 0.5
		var fill := Tok.ELEVATED
		var tc := Tok.TEXT
		var ring := Tok.DIVIDER
		match kind:
			"four":
				fill = Tok.GOLD; tc = Tok.INK; ring = Tok.GOLD_LIGHT
			"six":
				fill = Tok.SUCCESS; tc = Tok.ON_GREEN; ring = Tok.GREEN_LIGHT
			"wicket":
				fill = Tok.DANGER; tc = Color.WHITE; ring = Tok.DANGER_LIGHT
			"wide", "noball":
				fill = Color(Tok.WARN, 0.18); tc = Tok.WARN; ring = Tok.WARN
			"bye":
				tc = Tok.TEXT_2
			"run":
				fill = Tok.BLUE_DARK; ring = Tok.BLUE
		if kind == "wide" or kind == "noball" or not legal:
			# extras are diamonds: the shape (not just the amber tint) says "this ball does not count towards the six"
			var outer := PackedVector2Array([c + Vector2(0, -22), c + Vector2(22, 0), c + Vector2(0, 22), c + Vector2(-22, 0)])
			draw_colored_polygon(outer, Tok.WARN_DARK)
			draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), ring, 3.0, true)
		else:
			draw_circle(c, 21.0, ring)
			draw_circle(c, 19.0, fill)
		var s := "•" if sym == "0" else sym
		var f := Tok.font("display")
		var fs := 26 if s.length() <= 1 else (20 if s.length() == 2 else 16)
		draw_string(f, Vector2(0, c.y + fs * 0.34), s, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, tc)



# ------------------------------------------------------------------------------------------------ actions
func _lock_action(committed: String) -> void:
	if _assist_on():
		return                       # the strategy chips stay live while the coach's ball resolves; they apply to the next ball
	## While a delivery resolves the decision controls stay in place but cannot be pressed; the committed choice stays lit.
	for c in _controls(action_holder):
		c.disabled = true
	for p in _tiles:
		pass
	for t in _controls(action_holder):
		if t is Tile and (String(t.title) == committed or String(t.get_meta("ty", "")) == committed):
			t.selected = true

func _controls(n: Node) -> Array:
	var out: Array = []
	if n is Button:
		out.append(n)
	for c in n.get_children():
		out.append_array(_controls(c))
	return out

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
	Game.show_tip("bat", "Tap a shot. Under each: the runs you can expect a ball and your chance of getting out. ODDS shows every outcome.")
	var odds: Dictionary = m.intent_odds()       # real numbers from the same formula the resolver uses
	for it in INTENTS:
		var t := Tile.make(str(it[0]), it[1], it[2])
		t.title_size = 60
		t.risk = int(RISK.get(int(it[0]), 0))
		if odds.has(int(it[0])):
			t.odds_lines = ["avg %.1f" % float(odds[int(it[0])].rpb), "out %d%%" % roundi(float(odds[int(it[0])].W) * 100.0)]
		t.custom_minimum_size = Vector2(0, 176)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if it[0] == rec:
			t.tag = "COACH"
		var iv: int = it[0]
		t.pressed.connect(func(): _play_bat(iv))
		h.add_child(t)
	if m.focus_mode():
		coach_lbl.text = "You are %s. Your call. %s" % [Pl.short_name(m.s.teams[m.s.user].xi[m.focus_idx()]), why]
	elif inn.free_hit:
		coach_lbl.text = "FREE HIT: you cannot be dismissed except by a run-out. " + why
	else:
		coach_lbl.text = why if why != "" else "avg = runs a ball you can expect, out = chance of a wicket. ODDS shows every outcome. A shot is a chance, never a guarantee."
	coach_panel.visible = true
	UI.appear(h, Vector2.ZERO, 0.18)

func _build_bowl_action() -> void:
	var inn := m.cur()
	var dls := m.deliveries(inn.bowler)
	var v := UI.vbox([], 8)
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
	row.columns = 2 if (dls.size() == 4 or dls.size() == 2) else 3  # no orphaned tile on its own row
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	_tiles.clear()
	for d in dls:
		var t := Tile.make(String(d.label).to_upper(), d.reason if not d.ok else "", Tok.GOLD)
		t.title_size = 26
		t.custom_minimum_size = Vector2(0, UI.TOUCH)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.disabled = not d.ok
		if d.type == rec.get("type", ""):
			t.tag = "COACH"
		t.selected = d.type == sel_dv.type
		t.set_meta("ty", d.type)
		var ty: String = d.type
		t.pressed.connect(func(): _sel_delivery(ty))
		row.add_child(t)
		_tiles.append([ty, t])
	_refresh_bowl_odds()
	var row2 := UI.hbox([], 6)
	v.add_child(row2)
	row2.add_child(UI.label("LINE", 16, Tok.TEXT_2, "bold"))
	_line_btns.clear()
	for ln in LINES:
		var b := GButton.make(ln[1], "tab", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = ln[0] == sel_dv.line
		var key: String = ln[0]
		b.pressed.connect(func(): _sel_line(key))
		row2.add_child(b)
		_line_btns.append([key, b])
	row2.add_child(UI.spacer(false, 8))
	row2.add_child(UI.label("PLAN", 16, Tok.TEXT_2, "bold"))
	_tac_btns.clear()
	for tc in TACTICS:
		var b2 := GButton.make(tc[1], "tab", 16)
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.selected = tc[0] == sel_dv.tactic
		var key2: String = tc[0]
		b2.pressed.connect(func(): _sel_tactic(key2))
		row2.add_child(b2)
		_tac_btns.append([key2, b2])
	var row3 := UI.hbox([], 10)
	v.add_child(row3)
	var tv := UI.vbox([], 2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sum_lbl = UI.label("", 20, Tok.GOLD, "display")
	_sum_lbl.clip_text = true
	_tip_lbl = UI.label("", 16, Tok.TEXT_2, "body")
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.custom_minimum_size = Vector2(120, 0)
	_tip_lbl.max_lines_visible = 2
	tv.add_child(_sum_lbl)
	tv.add_child(_tip_lbl)
	row3.add_child(tv)
	_bowl_btn = GButton.make("BOWL", "primary", 34)
	_bowl_btn.custom_minimum_size = Vector2(230, 76)
	_bowl_btn.pressed.connect(func(): _play_bowl(sel_dv.duplicate()))
	row3.add_child(_bowl_btn)
	_update_tip()
	var why := ""
	if _hints_on():
		why = String(rec.get("why", ""))
	if inn.free_hit:
		why = "FREE HIT: only a run-out can dismiss the batter. " + why
	_hint_extra = why
	_update_tip()
	coach_panel.visible = false

func _update_tip() -> void:
	if _tip_lbl == null:
		return
	var tip := String(Pl.DELIVERY_TIP.get(sel_dv.type, ""))
	_tip_lbl.text = (_hint_extra + " " + tip).strip_edges() if _hint_extra != "" else tip
	if _sum_lbl:
		var dl := String(Pl.DELIVERY_LABEL.get(sel_dv.type, "")).to_upper()
		var ln := String(sel_dv.line).to_upper()
		var tc := "NORMAL" if sel_dv.tactic == "none" else String(sel_dv.tactic).to_upper()
		_sum_lbl.text = "%s  ·  %s  ·  %s" % [dl, ln, tc]

func _refresh_bowl_odds() -> void:
	## Each delivery tile shows what it is worth against the batter on strike, for the line and plan currently selected.
	var by_type := {}
	for o in m.delivery_odds(String(sel_dv.get("line", "stumps")), String(sel_dv.get("tactic", "none"))):
		by_type[String(o.type)] = o
	for p in _tiles:
		var o: Dictionary = by_type.get(String(p[0]), {})
		if o.is_empty() or not bool(o.ok):
			continue
		p[1].sub = "out %d%%  ·  %.1f a ball" % [roundi(float(o.W) * 100.0), float(o.rpb)]
		p[1].queue_redraw()

func _sel_delivery(t: String) -> void:
	sel_dv.type = t
	for p in _tiles:
		p[1].selected = p[0] == t
	_update_tip()

func _sel_line(k: String) -> void:
	sel_dv.line = k
	for p in _line_btns:
		p[1].selected = p[0] == k
	_refresh_bowl_odds()
	_update_tip()

func _sel_tactic(k: String) -> void:
	sel_dv.tactic = k
	for p in _tac_btns:
		p[1].selected = p[0] == k
	_refresh_bowl_odds()
	_update_tip()

# ------------------------------------------------------------------------------------------------ overlays
func _on_field_edited() -> void:
	if _field_desc_cb.is_valid() and overlay != null and is_instance_valid(overlay):
		_field_desc_cb.call()

func _sheet_blocks_field(block: bool) -> void:
	## While the captain places fielders the sheet must let taps through to the field above it.
	if overlay == null or not is_instance_valid(overlay):
		return
	var f := Control.MOUSE_FILTER_STOP if block else Control.MOUSE_FILTER_IGNORE
	overlay.mouse_filter = f
	if overlay.get_child_count() > 0 and overlay.get_child(0) is ColorRect:
		overlay.get_child(0).mouse_filter = f

func _close_overlay() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null
	if fv != null and fv.edit_mode:
		fv.set_edit(false)
		fv.refresh(m)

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
	var cap0: Dictionary = t0.xi[int(t0.captain)]
	var cap1: Dictionary = t1.xi[int(t1.captain)]
	v.add_child(UI.label("Captains: %s  ·  %s" % [Pl.short_name(cap0), Pl.short_name(cap1)], 20, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	var ven: Dictionary = m.s.venue
	v.add_child(UI.label("%s, %s  ·  %s  ·  %s %d°C" % [ven.name, ven.city, ven.pitch_name, ven.weather, ven.temp], 19, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.divider())
	var body := UI.vbox([], 12)
	v.add_child(body)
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
	var coin := Coin.make(170)
	body.add_child(coin)
	var l := UI.label("The coin is in the air…", 24, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	body.add_child(l)
	coin.flip(String(m.s.toss.coin).to_lower() == "heads")
	await coin.landed
	if dead or not is_instance_valid(body):
		return
	await get_tree().create_timer(0.35).timeout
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
	Sfx.music_match()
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
	var test_break: bool = Rules.is_test(n.rules)
	if test_break:
		_test_break_text(v, n)
	elif so:
		v.add_child(UI.label("Scores are level! One over each and two wickets in hand.", 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var other: Dictionary = m.team(n.bowl)
		var left: int = n.rules.overs * Rules.bpo(n.rules)
		var tgt: int = n.runs + 1
		v.add_child(UI.label("%s need %d to win from %d balls (%.2f an over)." % [other.name, tgt, left, tgt * float(Rules.bpo(n.rules)) / left], 24, Tok.GOLD_LIGHT, "bold", HORIZONTAL_ALIGNMENT_CENTER))
		var you_chase: bool = n.bowl == m.s.user
		v.add_child(UI.label("You are chasing this target." if you_chase else "You are defending this total. Take early wickets.", 19, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER))
	var hb := UI.hbox([], 12)
	var card := GButton.make("SCORECARD", "secondary", 24)
	card.custom_minimum_size = Vector2(0, 68)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(_open_card)
	hb.add_child(card)
	if m.s.has("pending_followon"):
		var enf := GButton.make("ENFORCE FOLLOW-ON", "secondary", 22)
		enf.custom_minimum_size = Vector2(0, 68)
		enf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		enf.pressed.connect(func():
			if m.follow_on(true):
				Game.save_match()
				_show_break())
		v.add_child(enf)
	var go := GButton.make("START SUPER OVER" if so else ("START CHASE" if m.s.inn[idx].target == 0 else "START INNINGS %d" % (idx + 2)), "primary", 28)
	if test_break:
		go.text = ("BAT AGAIN" if m.s.has("pending_followon") else "START INNINGS %d" % (idx + 2))
	go.custom_minimum_size = Vector2(0, 68)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(func():
		if m.s.phase != "break":
			return   # double tap on START INNINGS
		if m.s.has("pending_followon"):
			m.follow_on(false)        # BAT AGAIN: the person chose to bat on rather than enforce
		m.continue_after_break()
		Game.save_match()
		Sfx.play("whoosh")
		_next())
	hb.add_child(go)
	v.add_child(hb)
	_modal(v, 640)

func _test_break_text(v: VBoxContainer, n: Dictionary) -> void:
	## What the Test break says: the day, where the match stands and, if the person leads by enough, the follow-on choice.
	var lines: Array = []
	lines.append("DAY %d  ·  %d OVERS PLAYED" % [m.test_day(), m.balls_total() / Rules.bpo(n.rules)])
	if m.s.has("pending_followon"):
		var pf: Dictionary = m.s.pending_followon
		lines.append("You lead by %d. Enforce the follow-on and make %s bat again, or bat again yourselves?" % [int(pf.lead), m.team(1 - int(pf.leader)).name])
	elif m.s.has("test_next"):
		var nx: Dictionary = m.s.test_next
		var bat_name: String = String(m.team(int(nx.bat)).name)
		if int(nx.target) > 0:
			var you_chase: bool = int(nx.bat) == m.s.user
			lines.append("%s need %d to win with about %d overs left." % [bat_name, int(nx.target), m.balls_left(n) / Rules.bpo(n.rules)])
			lines.append("You are chasing." if you_chase else "You are defending. Bowl them out.")
		else:
			if bool(m.s.get("followed_on", false)):
				lines.append("%s have been asked to follow on." % bat_name)
			lines.append("%s bat next." % bat_name)
	for t in lines:
		var l := UI.label(t, 21, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(300, 0)
		v.add_child(l)

# ---- over plan (bowler + field)
func _open_plan(new_over: bool) -> void:
	if m.s.phase != "play" or not m.user_is_bowling() or (busy and not new_over):
		return
	if auto_until >= 0:
		_stop_auto()
	var inn := m.cur()
	var pick_bowler: bool = new_over and inn.bowler < 0
	var st := {"field": String(inn.field), "bowler": -1}   # nothing is written to the match until the player confirms
	var vp_h: float = get_viewport_rect().size.y
	if pick_bowler:
		Game.show_tip("bowl", "Each bowler shows his rating and how he looks against the batter on strike: out % and runs a ball.")
	var v := UI.vbox([], 8)
	var title := ("OVER %d  ·  SELECT BOWLER" % (inn.balls / Rules.bpo(inn.rules) + 1)) if pick_bowler else "SET THE FIELD"
	v.add_child(UI.label(title, 30, Tok.GOLD, "display"))
	var coach_b := (Coach.pick_bowler(m) if _coach_available() else AI.choose_bowler(m)) if pick_bowler and (_hints_on() or _coach_available()) else -1
	var blist := GridContainer.new()
	blist.columns = 1
	blist.add_theme_constant_override("h_separation", 8)
	blist.add_theme_constant_override("v_separation", 8)
	var bbtns := {}
	if pick_bowler:
		var first_ok := -1
		var avail: Array = m.available_bowlers()
		avail.sort_custom(func(x, y): return Pl.bowl_ovr(x.p) > Pl.bowl_ovr(y.p))       # best bowler first (neutral: the order is by rating, not a recommendation)
		for b in avail:
			var wc: Dictionary = b.card
			var nm: String = Pl.short_name(b.p)
			var line2: String
			var line3 := ""
			if b.ok:
				line2 = "%s-%d-%d-%d  ·  %d ov left" % [UI.overs_text(wc.balls), wc.maidens, wc.runs, wc.wkts, maxi(int(b.left) / Rules.bpo(inn.rules), 0)]
				if Rules.is_test(inn.rules):
					line2 = "%s-%d-%d-%d" % [UI.overs_text(wc.balls), wc.maidens, wc.runs, wc.wkts]          # no quota in a Test
				var mu: Dictionary = m.bowler_matchup(int(b.i))        # what he is worth against the batter now on strike
				if not mu.is_empty():
					line3 = "rated %d  ·  out %d%%  ·  %.1f a ball" % [int(mu.bowl), roundi(float(mu.W) * 100.0), float(mu.rpb)]
			else:
				line2 = String(b.reason)
			var btn := GButton.make("", "secondary", 17)
			btn.custom_minimum_size = Vector2(0, 84)
			var name_l := UI.label(nm, 22, Tok.TEXT if b.ok else Tok.TEXT_2, "bold")
			name_l.clip_text = true
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var style_l := UI.label(String(Pl.KIND_LABEL.get(String(b.p.kind), "")) + ("  ·  " + line2 if b.ok else "  ·  " + line2), 15, Tok.TEXT_2, "body")
			style_l.clip_text = true
			var head_row := UI.hbox([name_l], 6)
			if b.i == coach_b and b.ok:
				var cb := UI.label("COACH", 13, Tok.INK, "bold", HORIZONTAL_ALIGNMENT_CENTER)
				cb.add_theme_stylebox_override("normal", Tok.box(Tok.GOLD, 6, Color(0, 0, 0, 0), 0, 0, 3))
				head_row.add_child(cb)
			var left := UI.vbox([head_row, style_l], 1)
			left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var cols := UI.hbox([left], 8)
			if b.ok:
				var mu2: Dictionary = m.bowler_matchup(int(b.i))
				if not mu2.is_empty():
					for stat in [[str(int(mu2.bowl)), "RATED", Tok.GOLD_LIGHT], ["%d%%" % roundi(float(mu2.W) * 100.0), "OUT", Tok.TEXT], ["%.1f" % float(mu2.rpb), "PER BALL", Tok.TEXT]]:
						var sv := UI.vbox([UI.label(String(stat[0]), 28, stat[2], "display", HORIZONTAL_ALIGNMENT_CENTER), UI.label(String(stat[1]), 12, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)], -4)
						sv.custom_minimum_size = Vector2(74, 0)
						sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
						cols.add_child(sv)
			var host := MarginContainer.new()
			host.set_anchors_preset(Control.PRESET_FULL_RECT)
			host.add_theme_constant_override("margin_left", 82)
			host.add_theme_constant_override("margin_right", 12)
			host.add_theme_constant_override("margin_top", 6)
			host.add_theme_constant_override("margin_bottom", 6)
			host.mouse_filter = Control.MOUSE_FILTER_IGNORE
			host.add_child(cols)
			for node in [host, cols, left, head_row, name_l, style_l]:
				node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(host)
			btn.set_portrait(Avatar.make(b.p, m.s.teams[inn.bowl], 64.0, "cap"), 64.0)
			btn.clip_text = true
			btn.disabled = not b.ok
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.set_meta("i", int(b.i))
			bbtns[int(b.i)] = btn
			blist.add_child(btn)
			if b.ok and first_ok < 0:
				first_ok = int(b.i)
		var sel_b := func(i: int) -> void:
			for k in bbtns:
				bbtns[k].selected = k == i
		for k in bbtns:
			var ki: int = k
			bbtns[k].pressed.connect(func():
				st.bowler = ki
				sel_b.call(ki)
				fv.preview_field(m, st.field))
		var fixed := 470.0            # title, field grid, description, buttons, gaps and panel padding
		var list_h := clampf(vp_h * 0.74 - fixed, 176.0, 300.0)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.custom_minimum_size = Vector2(0, list_h)
		blist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(blist)
		v.add_child(sc)
		var pre: int = coach_b if coach_b >= 0 else first_ok
		if pre >= 0:
			st.bowler = pre
			sel_b.call(pre)
		else:
			v.add_child(UI.label("No bowler is available.", 20, Tok.DANGER))
		st.field = (Coach.field_for(m, maxi(int(st.bowler), 0)) if _coach_available() else Field.suggest_for(m.bowler_p(maxi(int(st.bowler), 0)), inn.balls / Rules.bpo(inn.rules), inn.rules)) if inn.field_stale else String(inn.field)
	v.add_child(UI.label("FIELD", 16, Tok.TEXT_2, "bold"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var fbtns := {}
	var desc := UI.label("", 16, Tok.TEXT_2, "body")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 44)
	var in_pp: bool = inn.balls / Rules.bpo(inn.rules) < inn.rules.powerplay_overs
	var lim: int = int(inn.rules.pp_outside if in_pp else inn.rules.outside)
	var show_desc := func() -> void:
		if st.field == "custom":
			var n_out: int = fv.outside_now() if fv.edit_mode else Field.outside_count(m.field_positions(inn, "custom"))
			desc.text = "YOUR FIELD: tap a fielder, then tap where he should stand.  Outside the circle: %d of %d allowed%s." % [n_out, lim, " (powerplay)" if in_pp else ""] if fv.edit_mode else "YOUR FIELD: the layout you set last. Use FIELD during an over to move fielders."
			desc.add_theme_color_override("font_color", Tok.DANGER if (fv.edit_mode and n_out > lim) else Tok.TEXT_2)
			if _field_ok_btn != null and is_instance_valid(_field_ok_btn):
				_field_ok_btn.disabled = fv.edit_mode and n_out > lim
			return
		desc.add_theme_color_override("font_color", Tok.TEXT_2)
		if _field_ok_btn != null and is_instance_valid(_field_ok_btn):
			_field_ok_btn.disabled = false
		var pr: Dictionary = Field.PRESETS[st.field]
		var t: String = String(pr.name).to_upper() + ": " + String(pr.desc)
		if Field.was_adjusted(st.field, in_pp, inn.rules):
			t += " Powerplay limits fielders outside the circle to %d, so extras are brought in." % inn.rules.pp_outside
		desc.text = t
	var has_custom: bool = inn.get("field_custom", []).size() == 9
	var base_preset: Array = [String(inn.field) if String(inn.field) != "custom" else "balanced"]
	var rec_bi: int = maxi(int(st.bowler) if pick_bowler else int(inn.bowler), 0)
	var rec_f := (Coach.field_for(m, rec_bi) if _coach_available() else Field.suggest_for(m.bowler_p(rec_bi), inn.balls / Rules.bpo(inn.rules), inn.rules)) if inn.bowler >= 0 or pick_bowler else ""
	for id in Field.IDS:
		var nm2 := String(Field.PRESETS[id].name).to_upper()
		var b := GButton.make(nm2 + ("\nCOACH" if id == rec_f and (_hints_on() or _coach_available()) else ""), "tab", 16)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.selected = id == st.field
		fbtns[id] = b
		var fid: String = id
		b.pressed.connect(func():
			st.field = fid
			base_preset[0] = fid
			fv.set_edit(false)
			_sheet_blocks_field(true)
			for k in fbtns:
				fbtns[k].selected = k == fid
			fv.preview_field(m, fid)
			show_desc.call())
		grid.add_child(b)
	# the captain's own field: free placement while a ball is not being bowled (FIELD), or the last layout again at the start of an over
	var cb := GButton.make("CUSTOM" if (not pick_bowler or has_custom) else "CUSTOM\n(use FIELD)", "tab", 16)
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb.clip_text = true
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.disabled = pick_bowler and not has_custom
	cb.selected = st.field == "custom"
	fbtns["custom"] = cb
	cb.pressed.connect(func():
		st.field = "custom"
		for k in fbtns:
			fbtns[k].selected = k == "custom"
		if pick_bowler:
			fv.set_edit(false)
			fv.preview_field(m, "custom")
		else:
			fv.preview_field(m, "custom" if has_custom else String(base_preset[0]))
			fv.set_edit(true)
			_sheet_blocks_field(false)
		show_desc.call())
	grid.add_child(cb)
	_field_desc_cb = show_desc
	v.add_child(grid)
	v.add_child(desc)
	show_desc.call()
	fv.preview_field(m, st.field)
	var hb := UI.hbox([], 10)
	if not pick_bowler:
		var cancel := GButton.make("CANCEL", "secondary", 24)
		cancel.custom_minimum_size = Vector2(0, 76)
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel.pressed.connect(func():
			fv.set_edit(false)
			fv.refresh(m)
			_close_overlay())
		hb.add_child(cancel)
	var ok := GButton.make("START OVER" if pick_bowler else "APPLY FIELD", "primary", 30)
	_field_ok_btn = ok
	ok.custom_minimum_size = Vector2(0, 76)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(func():
		if pick_bowler:
			if int(st.bowler) < 0:
				Game.notify("Choose a bowler first.", "error")
				return
			if not m.set_bowler(int(st.bowler)):      # the engine re-validates quota and last-over rules at commit time
				Game.notify("That bowler can't bowl this over. Pick another.", "error")
				return
		elif m.cur().bowler < 0:
			return
		if st.field == "custom":
			var err := ""
			if fv.edit_mode:
				err = m.set_custom_field(fv.custom_positions())
			else:
				err = m.set_custom_field(m.cur().get("field_custom", []))
			if err != "":
				Game.notify(err, "error")
				return
		else:
			m.set_field(st.field)
		fv.set_edit(false)
		Game.save_match()
		_close_overlay()
		if pick_bowler:
			_next()
		else:
			fv.refresh(m)
			_hud())
	hb.add_child(ok)
	v.add_child(hb)
	_modal(v, 696, 0.5, true)

# ---- scorecard
func _stat_card(child: Control, border: Color = Tok.DIVIDER) -> Control:
	return UI.panel(child, Color(Tok.SURFACE, 0.94), 14, 10, border)

func _open_tactics_or_odds() -> void:
	if m.user_is_bowling():
		_open_plan(false)
	else:
		_open_odds()

func _open_odds() -> void:
	## The exact chances behind the five shots against the bowler now bowling. Nothing here is a hint: it is the engine's own arithmetic.
	if m.s.phase != "play" or not m.user_is_batting():
		return
	var inn := m.cur()
	var odds: Dictionary = m.intent_odds()
	if odds.is_empty():
		return
	var bt: Dictionary = m.s.teams[inn.bat]
	var wt: Dictionary = m.s.teams[inn.bowl]
	var bp: Dictionary = bt.xi[inn.striker]
	var wp: Dictionary = wt.xi[inn.bowler]
	var v := UI.vbox([], 8)
	v.add_child(UI.label("YOUR CHANCES THIS BALL", 28, Tok.GOLD, "display"))
	v.add_child(UI.label("%s (bat %d)  vs  %s (%s, bowl %d)" % [Pl.short_name(bp), Pl.bat_ovr(bp), Pl.short_name(wp), String(Pl.KIND_LABEL.get(String(wp.kind), "")), Pl.bowl_ovr(wp)], 20, Tok.TEXT, "bold"))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 6)
	for h in ["SHOT", "DOT", "1", "2", "3", "4", "6", "OUT"]:
		var l := UI.label(h, 20, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)
		l.custom_minimum_size = Vector2(84 if h == "SHOT" else 68, 0)
		grid.add_child(l)
	for it in INTENTS:
		var o: Dictionary = odds[int(it[0])]
		var name_l := UI.label(str(it[0]), 30, it[2], "display", HORIZONTAL_ALIGNMENT_CENTER)
		name_l.custom_minimum_size = Vector2(84, 0)
		grid.add_child(name_l)
		for k in ["dot", "1", "2", "3", "4", "6", "W"]:
			var pc := roundi(float(o[k]) * 100.0)
			var col: Color = Tok.DANGER_LIGHT if k == "W" else (Tok.GOLD_LIGHT if (k == "4" or k == "6") else Tok.TEXT)
			var cl := UI.label("%d%%" % pc if pc > 0 or float(o[k]) < 0.005 else "<1%", 20, col, "bold", HORIZONTAL_ALIGNMENT_CENTER)
			cl.custom_minimum_size = Vector2(68, 0)
			grid.add_child(cl)
	v.add_child(grid)
	var note := UI.label("Chances per ball for each shot, averaged over every delivery this bowler can bowl: you cannot see which one is coming. Extras are not included. A better batter or a weaker bowler moves these numbers; a shot is a chance, never a promise.", 18, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	var close := GButton.make("CLOSE", "primary", 28)
	close.custom_minimum_size = Vector2(0, 84)
	close.pressed.connect(_restore_phase_ui)
	v.add_child(close)
	_modal(v, 696.0, 0.5, true)

func _open_card() -> void:
	if m.s.cur < 0 or m.s.inn.is_empty():
		return   # no innings yet (toss pending)
	var was_play := overlay != null
	var v := UI.vbox([], 8)
	var tabs := UI.hbox([], 8)
	var holder := UI.vbox([], 0)
	var sc := UI.scroll(holder)
	sc.custom_minimum_size = Vector2(0, 760)
	var st := {"i": 0, "view": 0}      # which innings; view 0 scorecard, 1 ball-by-ball commentary, 2 match stats
	var show := func(i: int) -> void:
		st.i = i
		for c in holder.get_children():
			c.queue_free()
		match int(st.view):
			1: holder.add_child(CommentaryView.build(m, i))
			2: holder.add_child(AnalysisView.build(m, Callable(self, "_stat_card"), i))
			_: holder.add_child(ScorecardView.build(m, i))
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
	var mode := GButton.make("COMMENTARY", "secondary", 20)
	mode.custom_minimum_size = Vector2(190, 46)
	mode.pressed.connect(func():
		st.view = (int(st.view) + 1) % 3
		mode.text = ["COMMENTARY", "STATS", "SCORECARD"][int(st.view)]      # the label names what a tap shows next
		show.call(st.i))
	tabs.add_child(mode)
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
	var card := GButton.make("SCORECARD AND STATS", "secondary", 24)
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
	var lvl_hints: bool = Difficulty.get_level(m.s.diff).hints
	var hint := GButton.make("HINTS: " + (("ON" if Game.setting("hints") else "OFF") if lvl_hints else "N/A"), "secondary", 20)
	hint.disabled = not lvl_hints
	hint.tooltip_text = "" if lvl_hints else "%s difficulty has no coach hints." % Difficulty.get_level(m.s.diff).name
	hint.pressed.connect(func():
		Game.set_setting("hints", not Game.setting("hints"))
		hint.text = "HINTS: " + ("ON" if Game.setting("hints") else "OFF")
		_update_tip()
		_hud())
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts.add_child(hint)
	v.add_child(opts)
	v.add_child(UI.divider())
	var save_exit := GButton.make("SAVE & EXIT TO MENU", "secondary", 22)
	save_exit.pressed.connect(func():
		if not Game.save_match():
			# Never claim a save that did not happen: the last good checkpoint is intact, so say so and let the player choose.
			_confirm("Could not save right now (storage?). Your last saved ball is kept. Leave anyway?", "LEAVE", _leave_to_menu)
			return
		_leave_to_menu())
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

func _leave_to_menu() -> void:
	Sfx.crowd_stop()
	Game.clear_stack()
	Game.go("menu", {}, false)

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
