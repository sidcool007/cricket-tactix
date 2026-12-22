extends SceneTree
## Visual smoke test: drives the real UI headlessly under a virtual display and saves PNGs.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/ui_shot.gd -- /tmp/shots
var out := "/tmp/shots"
var app

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var sz := OS.get_cmdline_user_args()
	root.size = Vector2i(int(sz[1]) if sz.size() > 2 else 1280, int(sz[2]) if sz.size() > 2 else 720)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _wait(0.3)
	await _shot("01_menu")
	app._setup()
	await _shot("01a_setup")
	app._settings()
	await _shot("01c_settings")
	app._xi()
	await _wait(0.4)
	await _shot("01b_xi")
	app._toss()
	await _wait(0.8)
	await _shot("02_toss")
	app._tutorial()
	await _shot("02b_tutorial")
	app.get_child(app.get_child_count() - 1).queue_free()
	var eng = app._new_engine()
	app._start(eng, 0, "field")
	await _wait(0.5)
	var m = app._match_ui
	await _shot("03_bowler_pick")
	m._submit({"bowler": m.e.legal_bowlers()[0]})
	await _wait(0.4)
	await _shot("04_plan")
	for i in 7:
		m._submit({"plan": m.my_plan.duplicate()})
		await _wait(0.5)
		if i == 2:
			await _shot("05_anim")
		await _wait(1.3)
	await _shot("06_after")
	m._show_pause()
	await _wait(0.3)
	await _shot("06b_pause")
	m._show_field_preview()
	await _wait(0.3)
	await _shot("06c_field_preview")
	m._show_scorecard()
	await _wait(0.3)
	await _shot("06d_scorecard")
	m._close_overlay()
	m._set_mode("sim")
	await _wait(30.0)
	await _shot("07_sim")
	m._submit({})
	await _wait(0.5)
	app._start(app._new_engine(), 0, "bat")
	await _wait(0.6)
	await _shot("08_batting")
	print("status=", m.e.status, " runs=", m.e.runs, " innings=", m.e.innings)
	quit()
