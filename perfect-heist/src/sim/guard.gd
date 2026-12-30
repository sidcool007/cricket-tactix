## Guard: deterministic looping patrol plus a suspicion meter. No randomness.
## States (derived, never stored separately so they cannot disagree with the data):
##   ALERT       suspicion >= threshold (mission failure)
##   SUSPICIOUS  currently sees the player: the guard FREEZES in place (facing unchanged) while it looks
##   INVESTIGATE following a detour: walk to the last cell the player was seen, search there SEARCH_TICKS, walk back
##   PATROL      otherwise
## A detour starts when a guard loses sight of the player while suspicion is still above 0. It always terminates:
## the path is finite and ends on the patrol cell the guard left, after which the loop resumes.
extends RefCounted

const Pathfinding = preload("res://src/sim/pathfinding.gd")

var id: String
var vision_range: int
var cells: Array[Vector2i] = []   # full closed patrol loop
var idx := 0
var pos := Vector2i.ZERO
var facing := Vector2i(1, 0)
var suspicion := 0
var sees_player := false
var last_seen := Vector2i(-1, -1)
var detour: Array[Vector2i] = []
var detour_i := 0

const SEARCH_TICKS := 2

static func create(grid, def: Dictionary):
	var g = load("res://src/sim/guard.gd").new()
	g.id = def["id"]
	g.vision_range = int(def.get("vision_range", 5))
	var pts: Array[Vector2i] = []
	for p in def["patrol"]:
		pts.append(Vector2i(int(p[0]), int(p[1])))
	for i in pts.size():
		var seg = Pathfinding.path(grid, pts[i], pts[(i + 1) % pts.size()], true)
		assert(seg != null, "guard %s patrol waypoints not connected" % g.id)
		if i == 0:
			g.cells.append(pts[0])
		for k in range(seg.size()):
			g.cells.append(seg[k])
	if g.cells.size() > 1 and g.cells[g.cells.size() - 1] == g.cells[0]:
		g.cells.pop_back()
	g.pos = g.cells[0]
	if g.cells.size() > 1:
		g.facing = g.cells[1] - g.cells[0]
	return g

func advance(grid) -> void:
	if sees_player:
		return   # SUSPICIOUS: holds position while looking at the player
	if detour_i < detour.size():
		var nxt: Vector2i = detour[detour_i]
		detour_i += 1
		if nxt != pos:
			facing = nxt - pos
		pos = nxt
		if detour_i >= detour.size():
			detour = []
			detour_i = 0
		return
	if cells.size() <= 1:
		return
	var n := (idx + 1) % cells.size()
	facing = cells[n] - cells[idx]
	idx = n
	pos = cells[idx]

## Called by the simulation when this guard loses sight of the player with suspicion left over.
func begin_investigation(grid, target: Vector2i) -> void:
	var there = Pathfinding.path(grid, pos, target, true)
	var back = Pathfinding.path(grid, target, cells[idx], true)
	if there == null or back == null:
		return
	var route: Array[Vector2i] = []
	route.append_array(there)
	for i in SEARCH_TICKS:
		route.append(target if there.is_empty() else there[there.size() - 1])
	route.append_array(back)
	if route.is_empty() or (pos == cells[idx] and route.all(func(c): return c == pos)):
		return
	detour = route
	detour_i = 0

func is_investigating() -> bool:
	return detour_i < detour.size()

func state_name(threshold: int) -> String:
	if suspicion >= threshold:
		return "ALERT"
	if sees_player:
		return "SUSPICIOUS"
	return "INVESTIGATE" if is_investigating() else "PATROL"

func snapshot() -> Dictionary:
	return {"id": id, "pos": pos, "facing": facing, "suspicion": suspicion,
		"state": "SUSPICIOUS" if sees_player else ("INVESTIGATE" if is_investigating() else "PATROL")}

## Compact state fingerprint for solver de-duplication: a plain patrolling guard is fully described by its loop index.
func key() -> String:
	if suspicion == 0 and not sees_player and not is_investigating():
		return str(idx)
	return "%d:%d:%d,%d:%d:%d,%d:%d" % [idx, suspicion, pos.x, pos.y, detour_i, int(sees_player), last_seen.x, last_seen.y]
