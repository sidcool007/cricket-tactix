## Planner: UI-independent plan-building controller. UI events call this; it validates before accepting anything,
## so the UI can never put an illegal action into the plan (GDD §21: no unvalidated UI mutation).
extends RefCounted

const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Executor = preload("res://src/sim/executor.gd")

var mission
var actions: Array = []

func _init(m) -> void:
	mission = m

## Try to append; returns "" on success, otherwise a human-readable reason (plan unchanged).
func try_append(action: Dictionary) -> String:
	var candidate := actions.duplicate(true)
	candidate.append(action)
	var errs := PlanValidator.validate(mission, Plan.from_array(candidate))
	errs = errs.filter(func(e): return not e.contains("no termination"))
	if not errs.is_empty():
		return errs[0]
	actions.append(action)
	return ""

func try_move_to(cell: Vector2i) -> String:
	return try_append({"type": "move_to", "cell": [cell.x, cell.y]})

func undo() -> void:
	if not actions.is_empty():
		actions.pop_back()

func clear() -> void:
	actions.clear()

func is_complete() -> bool:
	return PlanValidator.validate(mission, Plan.from_array(actions)).is_empty()

func completion_hint() -> String:
	var errs := PlanValidator.validate(mission, Plan.from_array(actions))
	return "" if errs.is_empty() else errs[0]

## Where the player stands (and whether holding the key) after the plan so far.
func virtual_pos() -> Vector2i:
	var pos: Vector2i = mission.grid.entry
	for a in actions:
		if a["type"] == "move_to":
			pos = Plan.cell_of(a)
	return pos

func has_key() -> bool:
	for a in actions:
		if a["type"] == "pickup":
			return true
	return false

func run() -> Dictionary:
	return Executor.run(mission, Plan.from_array(actions))

## Human-readable one-line description of an action, for the plan list.
static func describe(a: Dictionary) -> String:
	match a["type"]:
		"move_to": return "Move to (%d, %d)" % [a["cell"][0], a["cell"][1]]
		"wait": return "Wait %d tick%s" % [a["ticks"], "" if int(a["ticks"]) == 1 else "s"]
		"acquire": return "Take the target"
		"pickup": return "Pick up keycard"
		"disable": return "Disable camera %s" % a["camera"]
		"throw": return "Throw noisemaker at (%d, %d)" % [a["cell"][0], a["cell"][1]]
		"exit": return "Exit"
	return str(a)
