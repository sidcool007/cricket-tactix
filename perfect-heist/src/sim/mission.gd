## Mission: data loaded from external JSON. No mission logic lives in scene/UI code.
extends RefCounted

const MapGrid = preload("res://src/sim/map_grid.gd")
const Guard = preload("res://src/sim/guard.gd")
const Camera = preload("res://src/sim/camera.gd")

var data: Dictionary
var id: String
var grid
var suspicion_threshold := 3
var close_range := 2      # Manhattan distance at or below which suspicion builds twice as fast
var max_ticks := 150
var acquire_ticks := 2
var noise_radius := 8     # guards within this Manhattan distance of a thrown noisemaker go to investigate it
var throw_range := 6      # max Manhattan distance the player can throw
var noisemakers := 0

static func load_file(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "mission JSON invalid: " + path)
	return from_dict(parsed)

static func from_dict(d: Dictionary):
	var m = load("res://src/sim/mission.gd").new()
	m.data = d
	m.id = d["id"]
	m.grid = MapGrid.from_rows(d["map"])
	var rules: Dictionary = d.get("rules", {})
	m.suspicion_threshold = int(rules.get("suspicion_threshold", 3))
	m.close_range = int(rules.get("close_range", 2))
	m.max_ticks = int(rules.get("max_ticks", 150))
	m.acquire_ticks = int(rules.get("acquire_ticks", 2))
	m.noise_radius = int(rules.get("noise_radius", 8))
	m.throw_range = int(rules.get("throw_range", 6))
	m.noisemakers = int(d.get("equipment", {}).get("noisemaker", 0))
	return m

func make_guards() -> Array:
	var out := []
	for gd in data.get("guards", []):
		out.append(Guard.create(grid, gd))
	return out

func make_cameras() -> Array:
	var out := []
	for cd in data.get("cameras", []):
		out.append(Camera.create(cd))
	return out

## Copy of this mission with equipment removed (used to prove an approach exists without it).
func without_equipment():
	var d: Dictionary = data.duplicate(true)
	d["equipment"] = {}
	return load("res://src/sim/mission.gd").from_dict(d)
