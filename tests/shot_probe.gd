extends SceneTree
func _init() -> void:
	root.size = Vector2i(1280, 720)
	var c := ColorRect.new(); c.color = Color(0.1,0.3,0.2); c.size = Vector2(1280,720); root.add_child(c)
	var l := Label.new(); l.text = "hello"; l.add_theme_font_size_override("font_size", 64); root.add_child(l)
	await create_timer(0.5).timeout
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png("/tmp/claude-0/s/596124224721/scratchpad/probe.png")
	print("saved ", img.get_size())
	quit()
