extends SceneTree
## Headless UI smoke test: plays a full match through the real match screen (every ball, stance
## and sim), checks engine consistency, autosave/resume and early exit.
##   godot --headless --path . --script res://tools/ui_smoke.gd
const Data = preload("res://engine/core/data.gd")
const Engine_ = preload("res://engine/match/match_engine.gd")
const MatchUI = preload("res://ui/match_ui.gd")
const Scorecard = preload("res://engine/stats/scorecard.gd")
const Checkpoint = preload("res://engine/persistence/checkpoint.gd")

var fails := 0

func check(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		print("FAIL ", msg)

func _mk(seed_v: int, user: int):
	var n: Dictionary = Data.nations()
	var e = Engine_.new(Data.rules(), Data.model(), n.ind, n.aus, seed_v, Data.conditions("balanced"))
	e.do_toss(0, "bat")
	e.start_innings()
	var m = Control.new()
	m.set_script(MatchUI)
	m.setup(e, user, "normal", "full")
	root.add_child(m)
	return m

func _until(cond: Callable, max_s := 30.0) -> bool:
	var t := 0.0
	while not cond.call() and t < max_s:
		await process_frame
		t += 1.0 / 60.0
	return cond.call()

func _init() -> void:
	Engine.time_scale = 12.0
	DirAccess.remove_absolute("user://match_autosave.ctx")
	for user in [0, 1]:
		var m = _mk(100 + user, user)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + user
		var balls := 0
		# manual phase: 3 overs of input in whichever role is asked for
		while balls < 24 and not m.e.is_complete():
			if not await _until(func(): return m._waiting in ["intent", "plan", "bowler"]):
				check(false, "UI never asked for input (user %d, ball %d)" % [user, balls])
				break
			match m._waiting:
				"intent":
					m._submit({"intent": [1, 2, 3, 4, 6][rng.randi() % 5]})
					balls += 1
				"plan":
					var legal: Array = m.e.legal_deliveries(m.e.bowler)
					var pl: Dictionary = m.my_plan.duplicate()
					pl.d = legal[rng.randi() % legal.size()]
					m._submit({"plan": pl})
					balls += 1
				"bowler":
					var lb: Array = m.e.legal_bowlers()
					m._submit({"bowler": lb[rng.randi() % lb.size()]})
			await process_frame
			m.fv.skip()
		var keys: Array = m._intent_btns.keys()
		keys.sort()
		check(keys == [1, 2, 3, 4, 6], "exactly five batting intents 1,2,3,4,6 (no zero)")
		m._show_pause()
		check(m._overlay != null and is_instance_valid(m._overlay) and m._overlay.mouse_filter == Control.MOUSE_FILTER_STOP, "pause overlay blocks the match controls")
		m._confirm("Exit?", "x", "Exit", func() -> void: pass)
		check(m._overlay != null, "confirm dialog opens")
		m._show_field_preview()
		check(m._overlay != null, "field preview opens")
		m._show_scorecard()
		var tabs: TabContainer = null
		for n in m._overlay.find_children("*", "TabContainer", true, false):
			tabs = n
		check(tabs != null and tabs.get_tab_count() >= 2 and tabs.get_tab_title(tabs.get_tab_count() - 1) == "Commentary", "scorecard has batting/bowling and commentary tabs")
		m._close_overlay()
		check(m._overlay == null, "overlay closes")
		check(FileAccess.file_exists("user://match_autosave.ctx"), "autosave written")
		var snap: Dictionary = Checkpoint.load_latest("user://match_autosave.ctx")
		var r = Engine_.from_dict(snap)
		check(r != null and r.events.size() == m.e.events.size(), "autosave resumes to same ball count")
		# stance for a while, switching stance, then sim to the end
		m._set_mode("stance")
		m._set_stance("attack")
		for i in 6:
			await _until(func(): return m._waiting == "resume", 20.0)
			if m._waiting == "resume":
				m.resume_pressed.emit()
			await process_frame
		m._set_mode("sim")
		var done: bool = await _until(func(): return m.e.is_complete(), 90.0)
		check(done, "match completes (user %d)" % user)
		check(Scorecard.verify(m.e).is_empty(), "scorecard consistent after UI match (user %d): %s" % [user, str(Scorecard.verify(m.e))])
		var rep = Engine_.replay(m.e.rules, m.e.model, m.e.teams[0], m.e.teams[1], m.e.seed_value, m.e.decisions, m.e.cond)
		check(rep.innings_scores == m.e.innings_scores, "UI match replays exactly")
		await _until(func(): return not FileAccess.file_exists("user://match_autosave.ctx"), 15.0)
		check(not FileAccess.file_exists("user://match_autosave.ctx"), "autosave cleared at match end")
		m.queue_free()
		await process_frame
	# early exit mid-wait must not error or leak a running loop
	var m2 = _mk(7, 0)
	await _until(func(): return m2._waiting == "intent")
	m2.queue_free()
	await process_frame
	await process_frame
	print("ui_smoke: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
