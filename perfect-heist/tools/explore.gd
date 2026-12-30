extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
func _init() -> void:
	var m = Mission.load_file("res://missions/" + OS.get_cmdline_user_args()[0] + ".json")
	var r = Solver.solve(m)
	print("solved=", r.solved, " ticks=", r.ticks, " states=", r.states)
	for ban in [[Vector2i(7,4)], [Vector2i(7,1)], [Vector2i(7,1),Vector2i(7,4)]]:
		var r2 = Solver.solve(m, ban)
		print("ban ", ban, " solved=", r2.solved, " ticks=", r2.ticks)
	quit()
