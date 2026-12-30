## Guard: deterministic looping patrol plus a suspicion meter. No randomness.
## States: PATROL (suspicion 0) -> SUSPICIOUS (0 < s < threshold) -> ALERT (s >= threshold).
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

func advance() -> void:
	if cells.size() <= 1:
		return
	var nxt := (idx + 1) % cells.size()
	facing = cells[nxt] - cells[idx]
	idx = nxt
	pos = cells[idx]

func state_name(threshold: int) -> String:
	if suspicion >= threshold:
		return "ALERT"
	return "SUSPICIOUS" if suspicion > 0 else "PATROL"

func snapshot() -> Dictionary:
	return {"id": id, "pos": pos, "facing": facing, "suspicion": suspicion}
