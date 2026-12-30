extends SceneTree
const Mission = preload("res://src/sim/mission.gd")
const Plan = preload("res://src/sim/plan.gd")
const Executor = preload("res://src/sim/executor.gd")
func _init() -> void:
	var m = Mission.load_file("res://missions/m1_gallery.json")
	var r = Executor.run(m, Plan.from_array(m.data["known_failures"][0]["actions"]))
	print(r.outcome, " ", r.get("cause"), " ", r.get("errors"))
	print(r.get("debrief"))
	quit()
