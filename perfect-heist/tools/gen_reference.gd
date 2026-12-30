## Prints compressed reference plans (straight runs merged into single move_to) found by the solver.
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
func _init() -> void:
	var m = Mission.load_file("res://missions/" + OS.get_cmdline_user_args()[0] + ".json")
	for ban in [[], [Vector2i(7,4)], [Vector2i(7,1)]]:
		print("solving ", ban)
		var r = Solver.solve(m, ban)
		print("solved ", r.ticks)
		var acts: Array = []
		var pos: Vector2i = m.grid.entry
		var last_dir := Vector2i.ZERO
		for p in r.primitives:
			match p.type:
				"move":
					pos += p.dir
					if not acts.is_empty() and acts[-1].type == "move_to" and last_dir == p.dir:
						acts[-1].cell = [pos.x, pos.y]
					else:
						acts.append({"type": "move_to", "cell": [pos.x, pos.y]})
					last_dir = p.dir
				"wait":
					if not acts.is_empty() and acts[-1].type == "wait": acts[-1].ticks += 1
					else: acts.append({"type": "wait", "ticks": 1})
					last_dir = Vector2i.ZERO
				"acquire":
					if acts.is_empty() or acts[-1].type != "acquire": acts.append({"type": "acquire"})
					last_dir = Vector2i.ZERO
				"exit": acts.append({"type": "exit"})
		var res = Executor.run(m, Plan.from_array(acts))
		print("BAN ", ban, " -> ", res.outcome, " ticks ", res.get("ticks"))
		print(JSON.stringify(acts))
	quit()
