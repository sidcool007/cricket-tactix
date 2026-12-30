## Solver (MissionValidator core): exhaustive BFS over the tick-based state space. Proves a mission is
## solvable, and can be asked to avoid cells to prove alternative approaches exist.
extends RefCounted

const Simulation = preload("res://src/sim/simulation.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")

## A* over tick states. Heuristic = static distance to finish the objectives (ignores guards), which is admissible and
## consistent, so the first solution found is a fastest one. Returns {solved, ticks, primitives, states, unique, exhausted}.
## `exhausted` is true only when the whole reachable space was searched (so solved == false then proves unsolvable).
static func solve(mission, banned: Array = [], max_states := 400000) -> Dictionary:
	var to_target := _dist_map(mission, mission.grid.target, banned)
	var to_exit := _dist_map(mission, mission.grid.exit_cell, banned)
	var start = Simulation.new(mission, false)
	var nodes: Array = [{"sim": start, "parent": -1, "prim": {}, "g": 0}]
	var seen := {start.state_key(): true}
	var buckets := {}   # f -> Array of node indices
	var f0 := _h(mission, start, to_target, to_exit)
	buckets[f0] = [0]
	if f0 >= 9999:   # goal statically unreachable under the bans: provably unsolvable
		return {"solved": false, "ticks": -1, "primitives": [], "states": 0, "unique": 1, "exhausted": true}
	var f := f0
	var states := 0
	var open := 1
	while open > 0 and states < max_states:
		while not buckets.has(f) or buckets[f].is_empty():
			f += 1
			if f > mission.max_ticks + 400:
				return {"solved": false, "ticks": -1, "primitives": [], "states": states, "unique": seen.size(), "exhausted": true}
		var ni: int = buckets[f].pop_back()   # deepest-first within an f level
		open -= 1
		var node: Dictionary = nodes[ni]
		var sim = node["sim"]
		for prim in _moves(mission, sim, banned):
			var c = sim.clone()
			c.step(prim)
			states += 1
			if c.done:
				if c.outcome == "success":
					var prims: Array = [prim]
					var k := ni
					while nodes[k]["parent"] != -1:
						prims.push_front(nodes[k]["prim"])
						k = nodes[k]["parent"]
					return {"solved": true, "ticks": c.tick, "primitives": prims, "states": states, "unique": seen.size(), "exhausted": false}
				continue
			var key: String = c.state_key()
			if seen.has(key):
				continue
			seen[key] = true
			nodes.append({"sim": c, "parent": ni, "prim": prim, "g": node["g"] + 1})
			var h := _h(mission, c, to_target, to_exit)
			var nf: int = node["g"] + 1 + h
			if nf < f:
				nf = f
			if not buckets.has(nf):
				buckets[nf] = []
			buckets[nf].append(nodes.size() - 1)
			open += 1
	return {"solved": false, "ticks": -1, "primitives": [], "states": states, "unique": seen.size(), "exhausted": open == 0}

## BFS distances from `goal` over cells walkable with the key, honouring bans (ignores guards: admissible).
static func _dist_map(mission, goal: Vector2i, banned: Array) -> Dictionary:
	var dist := {goal: 0}
	var q: Array[Vector2i] = [goal]
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		for d in MapGrid.DIRS:
			var n: Vector2i = cur + d
			if not dist.has(n) and mission.grid.is_walkable(n, true) and not banned.has(n):
				dist[n] = dist[cur] + 1
				q.append(n)
	return dist

static func _h(mission, sim, to_target: Dictionary, to_exit: Dictionary) -> int:
	var big := 9999
	if sim.target_acquired:
		return int(to_exit.get(sim.player, big)) + 1
	return int(to_target.get(sim.player, big)) + (mission.acquire_ticks - sim.acquire_progress) + int(to_exit.get(mission.grid.target, big)) + 1

static func _moves(mission, sim, banned: Array) -> Array:
	var out: Array = []
	for d in MapGrid.DIRS:
		var dest: Vector2i = sim.player + d
		if mission.grid.is_walkable(dest, sim.has_key) and not banned.has(dest):
			out.append({"type": "move", "dir": d})
	if sim.player == mission.grid.target and not sim.target_acquired:
		out.append({"type": "acquire"})
	if sim.noise_left > 0:
		var spots: Array = mission.data.get("noise_spots", [])   # designer-declared throw targets keep the search small
		for sp in spots:
			var tc := Vector2i(int(sp[0]), int(sp[1]))
			if absi(tc.x - sim.player.x) + absi(tc.y - sim.player.y) <= mission.throw_range and not banned.has(tc):
				out.append({"type": "throw", "cell": tc})
	if sim.player == mission.grid.key_cell and not sim.has_key:
		out.append({"type": "pickup"})
	for c in sim.cameras:
		if c.panel == sim.player and not c.disabled:
			out.append({"type": "disable", "camera": c.id})
	if sim.player == mission.grid.exit_cell and sim.target_acquired:
		out.append({"type": "exit"})
	out.append({"type": "wait"})   # last: A* explores the latest-generated child first, so plans prefer waiting to pacing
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
			"throw":
				acts.append({"type": "throw", "cell": [p["cell"].x, p["cell"].y]})
				last_dir = Vector2i.ZERO
			_:
				var a: Dictionary = p.duplicate()
				acts.append(a)
				last_dir = Vector2i.ZERO
	return acts
