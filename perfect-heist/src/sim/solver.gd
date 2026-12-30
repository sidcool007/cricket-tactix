## Solver (MissionValidator core): exhaustive BFS over the tick-based state space. Proves a mission is
## solvable, and can be asked to avoid cells to prove alternative approaches exist.
extends RefCounted

const Simulation = preload("res://src/sim/simulation.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")

## Returns {solved, ticks, primitives, states} for the fastest solution that never enters `banned`.
static func solve(mission, banned: Array = [], max_states := 200000) -> Dictionary:
	var start = Simulation.new(mission, false)
	var seen := {start.state_key(): true}
	var frontier: Array = [[start, []]]
	var states := 0
	while not frontier.is_empty() and states < max_states:
		var next: Array = []
		for item in frontier:
			var sim = item[0]
			var path: Array = item[1]
			for prim in _moves(mission, sim, banned):
				var c = sim.clone()
				c.step(prim)
				states += 1
				var np: Array = path + [prim]
				if c.done:
					if c.outcome == "success":
						return {"solved": true, "ticks": c.tick, "primitives": np, "states": states}
					continue
				var k: String = c.state_key()
				if seen.has(k):
					continue
				seen[k] = true
				next.append([c, np])
		frontier = next
	return {"solved": false, "ticks": -1, "primitives": [], "states": states}

static func _moves(mission, sim, banned: Array) -> Array:
	var out: Array = []
	for d in MapGrid.DIRS:
		var dest: Vector2i = sim.player + d
		if mission.grid.is_walkable(dest, sim.has_key) and not banned.has(dest):
			out.append({"type": "move", "dir": d})
	out.append({"type": "wait"})
	if sim.player == mission.grid.target and not sim.target_acquired:
		out.append({"type": "acquire"})
	if sim.player == mission.grid.key_cell and not sim.has_key:
		out.append({"type": "pickup"})
	for c in sim.cameras:
		if c.panel == sim.player and not c.disabled:
			out.append({"type": "disable", "camera": c.id})
	if sim.player == mission.grid.exit_cell and sim.target_acquired:
		out.append({"type": "exit"})
	return out

## Convert solver primitives into a compact structured plan (straight runs merge into one move_to; exact because a
## straight run has a unique shortest path). Used to author reference solutions.
static func to_plan_actions(mission, prims: Array) -> Array:
	var acts: Array = []
	var pos: Vector2i = mission.grid.entry
	var last_dir := Vector2i.ZERO
	for p in prims:
		match p["type"]:
			"move":
				pos += p["dir"]
				if not acts.is_empty() and acts[-1]["type"] == "move_to" and last_dir == p["dir"]:
					acts[-1]["cell"] = [pos.x, pos.y]
				else:
					acts.append({"type": "move_to", "cell": [pos.x, pos.y]})
				last_dir = p["dir"]
			"wait":
				if not acts.is_empty() and acts[-1]["type"] == "wait":
					acts[-1]["ticks"] += 1
				else:
					acts.append({"type": "wait", "ticks": 1})
				last_dir = Vector2i.ZERO
			"acquire":
				if acts.is_empty() or acts[-1]["type"] != "acquire":
					acts.append({"type": "acquire"})
				last_dir = Vector2i.ZERO
			_:
				var a: Dictionary = p.duplicate()
				acts.append(a)
				last_dir = Vector2i.ZERO
	return acts
