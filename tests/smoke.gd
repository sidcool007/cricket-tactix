extends SceneTree
func _init() -> void:
	var m := SimLib.make_match(1, 0, 1, 1)
	var t := Time.get_ticks_msec()
	SimLib.play_out(m)
	print("done in ", Time.get_ticks_msec() - t, "ms ", m.s.result)
	for n in m.s.inn:
		print(n.runs, "/", n.wkts, " ", n.balls)
	quit()
