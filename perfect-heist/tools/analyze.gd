## Mission analysis: solver result, each `alt_bans` entry (cells the player may not enter), and the known failures.
## Run: godot --headless --path . -s res://tools/analyze.gd -- <mission_id>
extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Solver = preload("res://src/sim/solver.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
func _init() -> void:
	var m = Mission.load_file("res://missions/" + OS.get_cmdline_user_args()[0] + ".json")
	var t0 := Time.get_ticks_msec()
	var r = Solver.solve(m)
	print("solve: ", r.solved, " ticks=", r.ticks, " states=", r.states, " ms=", Time.get_ticks_msec() - t0)
	print("  plan: ", JSON.stringify(Solver.to_plan_actions(m, r.primitives)))
	for b in m.data.get("alt_bans", []):
		var cells: Array = []
		for c in b["cells"]:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		var r2 = Solver.solve(m, cells)
		print("ban ", b["name"], ": ", r2.solved, " ticks=", r2.ticks)
		if r2.solved:
			print("  plan: ", JSON.stringify(Solver.to_plan_actions(m, r2.primitives)))
	for k in m.data.get("known_failures", []):
		var e = Executor.run(m, Plan.from_array(k["actions"]))
		print("failure plan '", k["name"], "': ", e.outcome, " ", e.get("cause"), e.get("errors"))
	for ref in m.data.get("reference_solutions", []):
		var e = Executor.run(m, Plan.from_array(ref["actions"]))
		print("reference '", ref["name"], "': ", e.outcome, " ticks=", e.get("ticks"), " ", e.get("errors"), e.get("cause"))
	quit()
