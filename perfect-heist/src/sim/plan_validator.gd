## PlanValidator: rejects plans that are illegal under the RULES, never because they differ from a
## reference solution. Returns an Array of human-readable error strings ([] = valid).
extends RefCounted

const Pathfinding = preload("res://src/sim/pathfinding.gd")
const Plan = preload("res://src/sim/plan.gd")

const MAX_WAIT := 50

static func validate(mission, plan) -> Array:
	var errs: Array = []
	var pos: Vector2i = mission.grid.entry
	var acquired := false
	var key := false
	var noise := int(mission.noisemakers)
	var exited := false
	if plan.actions.is_empty():
		return ["Plan is empty."]
	for i in plan.actions.size():
		var a: Dictionary = plan.actions[i]
		var n: int = i + 1
		if exited:
			errs.append("Step %d: nothing can follow 'exit'." % n)
			break
		match a.get("type", ""):
			"move_to":
				if not a.has("cell") or a["cell"].size() != 2:
					errs.append("Step %d: move_to needs a cell [x, y]." % n)
					continue
				var c := Plan.cell_of(a)
				if not mission.grid.is_walkable(c, key):
					errs.append("Step %d: (%d,%d) is a wall, a locked door you cannot open yet, or outside the map." % [n, c.x, c.y])
					continue
				if Pathfinding.path(mission.grid, pos, c, key) == null:
					errs.append("Step %d: (%d,%d) cannot be reached from (%d,%d)." % [n, c.x, c.y, pos.x, pos.y])
					continue
				pos = c
			"wait":
				var t := int(a.get("ticks", 0))
				if t < 1 or t > MAX_WAIT:
					errs.append("Step %d: wait must be 1-%d ticks." % [n, MAX_WAIT])
			"acquire":
				if pos != mission.grid.target:
					errs.append("Step %d: acquire requires standing on the target (%d,%d); you are at (%d,%d)." % [n, mission.grid.target.x, mission.grid.target.y, pos.x, pos.y])
				else:
					acquired = true
			"pickup":
				if pos != mission.grid.key_cell:
					errs.append("Step %d: pickup requires standing on the keycard (%d,%d); you are at (%d,%d)." % [n, mission.grid.key_cell.x, mission.grid.key_cell.y, pos.x, pos.y])
				else:
					key = true
			"throw":
				if not a.has("cell") or a["cell"].size() != 2:
					errs.append("Step %d: throw needs a cell [x, y]." % n)
					continue
				var tc := Plan.cell_of(a)
				if noise <= 0:
					errs.append("Step %d: no noisemakers left." % n)
				elif absi(tc.x - pos.x) + absi(tc.y - pos.y) > mission.throw_range:
					errs.append("Step %d: (%d,%d) is out of throwing range (%d) from (%d,%d)." % [n, tc.x, tc.y, mission.throw_range, pos.x, pos.y])
				elif not mission.grid.is_walkable(tc, true):
					errs.append("Step %d: (%d,%d) is a wall; a noisemaker needs a floor cell." % [n, tc.x, tc.y])
				else:
					noise -= 1
			"disable":
				var cam_ok := false
				for cd in mission.data.get("cameras", []):
					if cd["id"] == a.get("camera", ""):
						cam_ok = true
						if not cd.has("panel") or Vector2i(int(cd["panel"][0]), int(cd["panel"][1])) != pos:
							errs.append("Step %d: camera %s can only be disabled from its panel; you are at (%d,%d)." % [n, cd["id"], pos.x, pos.y])
				if not cam_ok:
					errs.append("Step %d: unknown camera '%s'." % [n, a.get("camera", "")])
			"exit":
				if pos != mission.grid.exit_cell:
					errs.append("Step %d: exit requires standing on the exit (%d,%d); you are at (%d,%d)." % [n, mission.grid.exit_cell.x, mission.grid.exit_cell.y, pos.x, pos.y])
				elif not acquired:
					errs.append("Step %d: exit before the target is acquired." % n)
				exited = true
			_:
				errs.append("Step %d: unknown action '%s'." % [n, a.get("type", "")])
	if not exited and errs.is_empty():
		errs.append("Plan has no termination: it must end with 'exit'.")
	return errs
