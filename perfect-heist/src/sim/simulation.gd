## Simulation: authoritative, tick-based, deterministic. Never touches rendering or wall-clock time.
##
## FIXED UPDATE ORDER per tick (changing it changes mission outcomes; see SSOT.md):
##   1. Resolve the player's primitive action (move / wait / acquire / pickup / disable / exit request).
##   2. Advance every guard along its patrol (index order), then rotate every camera (index order).
##   3. Contact check (guard and player on same cell, or player tried to enter a guard's cell).
##   4. Perception + suspicion for each watcher (guards, then enabled cameras), using post-move positions.
##   5. Objective updates (acquire progress).
##   6. Record trace snapshot.
##   7. Terminal check: detection fails the mission (even on an exit tick); otherwise a requested
##      exit with the target in hand succeeds. Then tick += 1.
extends RefCounted

const MapGrid = preload("res://src/sim/map_grid.gd")
const Vision = preload("res://src/sim/vision.gd")

var mission
var guards: Array = []
var cameras: Array = []
var tick := 0
var player := Vector2i.ZERO
var has_key := false
var noise_left := 0
var acquire_progress := 0
var target_acquired := false
var done := false
var outcome := ""          # "success" | "failure" while done
var cause := {}            # structured failure cause
var events: Array = []     # [{tick, type, ...}]
var trace: Array = []      # per-tick snapshots (replay source)
var record := true         # solver turns this off for speed

func _init(m, rec := true, fresh := true) -> void:
	mission = m
	record = rec
	if not fresh:
		return   # clone() fills state in itself; skip rebuilding patrol paths
	guards = m.make_guards()
	cameras = m.make_cameras()
	player = m.grid.entry
	noise_left = m.noisemakers
	_snapshot()

func clone():
	var s = load("res://src/sim/simulation.gd").new(mission, record, false)
	s.guards = []
	for g in guards:
		var c = g.get_script().new()
		c.id = g.id; c.vision_range = g.vision_range; c.cells = g.cells
		c.idx = g.idx; c.pos = g.pos; c.facing = g.facing
		c.suspicion = g.suspicion; c.sees_player = g.sees_player
		c.last_seen = g.last_seen; c.detour = g.detour; c.detour_i = g.detour_i
		s.guards.append(c)
	s.cameras = []
	for cam in cameras:
		var c2 = cam.get_script().new()
		c2.id = cam.id; c2.pos = cam.pos; c2.facings = cam.facings; c2.hold = cam.hold
		c2.vision_range = cam.vision_range; c2.panel = cam.panel; c2.facing = cam.facing
		c2.suspicion = cam.suspicion; c2.sees_player = cam.sees_player
		c2.disabled = cam.disabled; c2.phase = cam.phase
		s.cameras.append(c2)
	s.tick = tick; s.player = player; s.has_key = has_key; s.noise_left = noise_left; s.acquire_progress = acquire_progress
	s.target_acquired = target_acquired; s.done = done; s.outcome = outcome
	s.cause = cause.duplicate(true)
	if record:
		s.events = events.duplicate(true); s.trace = trace.duplicate(true)
	else:
		s.events = []; s.trace = []
	return s

## Compact key for solver state de-duplication. Includes everything that affects the future.
func state_key() -> String:
	var parts := [player.x, player.y, int(target_acquired), acquire_progress, int(has_key), noise_left]
	for g in guards:
		parts.append(g.key())
	for c in cameras:
		parts.append_array([c.phase % c.period(), c.suspicion, int(c.disabled)])
	return ",".join(parts.map(func(v): return str(v)))

func watchers() -> Array:
	var out: Array = guards.duplicate()
	for c in cameras:
		if not c.disabled:
			out.append(c)
	return out

func _log(type: String, extra: Dictionary = {}) -> void:
	if not record:
		return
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

## primitive: {"type": "move", "dir": Vector2i} | wait | acquire | pickup | {"type":"disable","camera":id} | exit
func step(primitive: Dictionary) -> void:
	if done:
		return
	var exit_requested := false
	var contact_guard := ""
	# 1. player action
	match primitive["type"]:
		"move":
			var dest: Vector2i = player + primitive["dir"]
			if not mission.grid.is_walkable(dest, has_key):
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
		"pickup":
			if player != mission.grid.key_cell:
				_fail("pickup_off_key", {"cell": player})
				return
			if not has_key:
				has_key = true
				_log("key_acquired", {"player_pos": player})
		"throw":
			var tc: Vector2i = primitive["cell"]
			var td: int = absi(tc.x - player.x) + absi(tc.y - player.y)
			if noise_left <= 0 or td > mission.throw_range or not mission.grid.is_walkable(tc, true):
				_fail("illegal_throw", {"cell": tc})
				return
			noise_left -= 1
			var lured := []
			for g in guards:
				var gd: int = absi(tc.x - g.pos.x) + absi(tc.y - g.pos.y)
				if gd <= mission.noise_radius and g.suspicion < mission.suspicion_threshold:
					g.begin_investigation(mission.grid, tc)
					if g.is_investigating():
						lured.append(g.id)
			_log("noise", {"cell": tc, "lured": lured})
		"disable":
			var cam = null
			for c in cameras:
				if c.id == primitive.get("camera", ""):
					cam = c
			if cam == null or cam.panel != player:
				_fail("disable_off_panel", {"cell": player})
				return
			if not cam.disabled:
				cam.disable()
				_log("camera_disabled", {"camera": cam.id, "player_pos": player})
		"exit":
			if player != mission.grid.exit_cell:
				_fail("exit_off_exit_cell", {"cell": player})
				return
			if not target_acquired:
				_fail("exit_without_target", {})
				return
			exit_requested = true
	# 2. guards move, cameras rotate
	for g in guards:
		g.advance(mission.grid)
	for c in cameras:
		c.advance()
	# 3. contact
	if contact_guard == "":
		for g in guards:
			if g.pos == player:
				contact_guard = g.id
	# 4. perception
	for w in watchers():
		var seen: bool = Vision.can_see(mission.grid, w.pos, w.facing, w.vision_range, player)
		var dist: int = absi(player.x - w.pos.x) + absi(player.y - w.pos.y)
		var before: int = w.suspicion
		if seen:
			w.suspicion += 2 if dist <= mission.close_range else 1
			if not w.sees_player:
				_log("sighted", {"guard": w.id, "guard_pos": w.pos, "player_pos": player, "dist": dist})
		else:
			w.suspicion = maxi(0, w.suspicion - 1)
		if seen and w in guards:
			w.last_seen = player
		if w in guards and w.sees_player and not seen and w.suspicion > 0:
			w.begin_investigation(mission.grid, w.last_seen)   # lost sight with suspicion left: go and look
			_log("investigating", {"guard": w.id, "target": w.last_seen})
		w.sees_player = seen
		if w.suspicion >= mission.suspicion_threshold and before < mission.suspicion_threshold:
			var info := {"guard": w.id, "guard_pos": w.pos, "player_pos": player, "dist": dist,
				"suspicion_before": before, "suspicion_after": w.suspicion,
				"kind": "camera" if w in cameras else "guard"}
			_log("detected", info)
			_fail("detected", info)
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
	if not record:
		return
	var gs := []
	for g in guards:
		gs.append(g.snapshot())
	var cs := []
	for c in cameras:
		cs.append(c.snapshot())
	trace.append({"tick": tick, "player": player, "guards": gs, "cameras": cs,
		"acquired": target_acquired, "has_key": has_key, "noise_left": noise_left})
