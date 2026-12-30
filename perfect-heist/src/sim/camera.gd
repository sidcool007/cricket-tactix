## Camera: fixed position (usually a wall cell), rotates deterministically through `facings`, holding each for `hold`
## ticks. Uses the same cone + line-of-sight + suspicion rules as guards. Can be disabled once from its panel cell.
extends RefCounted

var id: String
var pos := Vector2i.ZERO
var facings: Array[Vector2i] = []
var hold := 3
var vision_range := 6
var panel := Vector2i(-1, -1)
var facing := Vector2i(1, 0)
var suspicion := 0
var sees_player := false
var disabled := false
var phase := 0   # ticks elapsed; facing = facings[(phase / hold) % n]

static func create(def: Dictionary):
	var c = load("res://src/sim/camera.gd").new()
	c.id = def["id"]
	c.pos = Vector2i(int(def["pos"][0]), int(def["pos"][1]))
	for f in def["facings"]:
		c.facings.append(Vector2i(int(f[0]), int(f[1])))
	c.hold = int(def.get("hold", 3))
	c.vision_range = int(def.get("range", 6))
	if def.has("panel"):
		c.panel = Vector2i(int(def["panel"][0]), int(def["panel"][1]))
	c.facing = c.facings[0]
	return c

func advance() -> void:
	phase += 1
	facing = facings[(phase / hold) % facings.size()]

func disable() -> void:
	disabled = true
	suspicion = 0
	sees_player = false

func period() -> int:
	return hold * facings.size()

func snapshot() -> Dictionary:
	return {"id": id, "pos": pos, "facing": facing, "suspicion": suspicion, "disabled": disabled}
