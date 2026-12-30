## Simulation: authoritative, tick-based, deterministic. Never touches rendering or wall-clock time.
##
## FIXED UPDATE ORDER per tick (changing it changes mission outcomes; see docs/SSOT.md):
##   1. Resolve the player's primitive action (move / wait / acquire / exit request).
##   2. Advance every guard along its patrol (guard index order).
##   3. Contact check (guard and player on same cell, or player tried to enter a guard's cell).
##   4. Perception + suspicion update for each guard (guard index order), using post-move positions.
##   5. Objective updates (acquire progress).
##   6. Record trace snapshot.
##   7. Terminal check: detection fails the mission (even on an exit tick); otherwise a requested
##      exit with the target in hand succeeds. Then tick += 1.
extends RefCounted

const MapGrid = preload("res://src/sim/map_grid.gd")
const Vision = preload("res://src/sim/vision.gd")

var mission
var guards: Array = []
var tick := 0
var player := Vector2i.ZERO
var acquire_progress := 0
var target_acquired := false
var done := false
var outcome := ""          # "success" | "failure" while done
var cause := {}            # structured failure cause
var events: Array = []     # [{tick, type, ...}]
var trace: Array = []      # per-tick snapshots (replay source)

func _init(m) -> void:
	mission = m
	guards = m.make_guards()
	player = m.grid.entry
	_snapshot()

func clone():
	var s = load("res://src/sim/simulation.gd").new(mission)
	s.guards = []
	for g in guards:
		var c = g.get_script().new()
		c.id = g.id; c.vision_range = g.vision_range; c.cells = g.cells
		c.idx = g.idx; c.pos = g.pos; c.facing = g.facing
		c.suspicion = g.suspicion; c.sees_player = g.sees_player
		s.guards.append(c)
	s.tick = tick; s.player = player; s.acquire_progress = acquire_progress
	s.target_acquired = target_acquired; s.done = done; s.outcome = outcome
	s.cause = cause.duplicate(true); s.events = events.duplicate(true); s.trace = trace.duplicate(true)
	return s

## Compact key for solver state de-duplication (tick folded by patrol period by caller).
func state_key() -> String:
	var parts := [player.x, player.y, int(target_acquired), acquire_progress]
	for g in guards:
		parts.append_array([g.idx, g.suspicion])
	return ",".join(parts.map(func(v): return str(v)))

func _log(type: String, extra: Dictionary = {}) -> void:
	var e := {"tick": tick, "type": type}
	e.merge(extra)
	events.append(e)

func _fail(reason: String, extra: Dictionary = {}) -> void:
	if done:
		return
	done = true
	outcome = "failure"
	cause = {"reason": reason, "tick": tick}
	cause.merge(extra)

## primitive: {"type": "move", "dir": Vector2i} | {"type": "wait"} | {"type": "acquire"} | {"type": "exit"}
func step(primitive: Dictionary) -> void:
	if done:
		return
	var exit_requested := false
	var contact_guard := ""
	# 1. player action
	match primitive["type"]:
		"move":
			var dest: Vector2i = player + primitive["dir"]
			if not mission.grid.is_walkable(dest):
				_fail("illegal_move", {"cell": dest})
				return
			for g in guards:
				if g.pos == dest:
					contact_guard = g.id
			player = dest
			acquire_progress = 0
		"wait":
			pass
		"acquire":
			if player != mission.grid.target:
				_fail("acquire_off_target", {"cell": player})
				return
			if not target_acquired:
				acquire_progress += 1
		"exit":
			if player != mission.grid.exit_cell:
				_fail("exit_off_exit_cell", {"cell": player})
				return
			if not target_acquired:
				_fail("exit_without_target", {})
				return
			exit_requested = true
	# 2. guards move
	for g in guards:
		g.advance()
	# 3. contact
	if contact_guard == "":
		for g in guards:
			if g.pos == player:
				contact_guard = g.id
	# 4. perception
	for g in guards:
		var seen: bool = Vision.can_see(mission.grid, g.pos, g.facing, g.vision_range, player)
		var dist: int = absi(player.x - g.pos.x) + absi(player.y - g.pos.y)
		var before: int = g.suspicion
		if seen:
			g.suspicion += 2 if dist <= mission.close_range else 1
			if not g.sees_player:
				_log("sighted", {"guard": g.id, "guard_pos": g.pos, "player_pos": player, "dist": dist})
		else:
			g.suspicion = maxi(0, g.suspicion - 1)
		g.sees_player = seen
		if g.suspicion >= mission.suspicion_threshold and before < mission.suspicion_threshold:
			_log("detected", {"guard": g.id, "guard_pos": g.pos, "player_pos": player, "dist": dist,
				"suspicion_before": before, "suspicion_after": g.suspicion})
			_fail("detected", {"guard": g.id, "guard_pos": g.pos, "player_pos": player, "dist": dist,
				"suspicion_before": before, "suspicion_after": g.suspicion})
	if contact_guard != "":
		_log("contact", {"guard": contact_guard, "player_pos": player})
		_fail("contact", {"guard": contact_guard, "player_pos": player})
	# 5. objectives
	if not target_acquired and acquire_progress >= mission.acquire_ticks:
		target_acquired = true
		_log("target_acquired", {"player_pos": player})
	# 6. trace
	_snapshot()
	# 7. terminal
	if not done and exit_requested:
		done = true
		outcome = "success"
		_log("exited", {"player_pos": player})
	elif not done and tick + 1 >= mission.max_ticks:
		_fail("timeout", {})
	tick += 1

func _snapshot() -> void:
	var gs := []
	for g in guards:
		gs.append(g.snapshot())
	trace.append({"tick": tick, "player": player, "guards": gs, "acquired": target_acquired})
