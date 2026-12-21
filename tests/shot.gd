extends SceneTree
## Render a screen and save a screenshot: godot --script tests/shot.gd -- <screen> <w> <h> <out> [json args]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var screen: String = a[0]
	var w := int(a[1]); var h := int(a[2])
	var out: String = a[3]
	var args: Dictionary = JSON.parse_string(a[4]) if a.size() > 4 else {}
	root.size = Vector2i(w, h)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var main = load("res://src/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	if screen != "splash":
		root.get_node("Sfx").ready_flag = true
		root.get_node("Game").go(screen, args, false)
	await create_timer(float(a[5]) if a.size() > 5 else 1.0).timeout
	await process_frame
	root.get_texture().get_image().save_png(out)
	print("saved ", out)
	quit()
