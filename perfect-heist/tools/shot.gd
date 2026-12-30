## Drives the real UI and saves screenshots (needs a display: xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/shot.gd -- <outdir>)
extends SceneTree
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	_save(out + "/1_plan.png")
	main.load_mission("m2_back_office")
	main.tick_slider.value = 10
	await _frames(3)
	_save(out + "/2_study.png")
	var m = main.mission
	for a in m.data["reference_solutions"][0]["actions"]:
		var err: String = main.planner.try_append(a)
		if err != "":
			print("append error: ", err)
	main._refresh_plan()
	await _frames(3)
	_save(out + "/3_planned.png")
	main._execute()
	for i in 6:
		await _frames(2)
	main._advance_to(20.0)
	await _frames(3)
	_save(out + "/4_run.png")
	main._advance_to(1000.0)
	await _frames(3)
	_save(out + "/5_result.png")
	# a failing run
	main.load_mission("m3_vault")
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._refresh_plan()
	main._execute()
	main._advance_to(1000.0)
	await _frames(3)
	_save(out + "/6_fail.png")
	quit()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _save(path: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
