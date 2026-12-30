## Board: draws a mission map plus a "view" (positions at one tick). Presentation only; reads state, never mutates it.
## Vision overlays come from Vision.visible_cells, the exact function the simulation uses for detection.
extends Control

const Vision = preload("res://src/sim/vision.gd")

signal cell_clicked(cell: Vector2i)

var mission
var view: Dictionary = {}       # {guards:[{id,pos,facing,suspicion}], cameras:[...], player?:Vector2i, acquired?, has_key?}
var plan_cells: Array = []      # polyline of planned move waypoints
var show_player := false
var threshold := 3
var cell_px := 32.0
var origin := Vector2.ZERO

const C_FLOOR := Color("23262e")
const C_WALL := Color("0c0d11")
const C_GRID := Color("2f333d")
const C_VISION := Color(1.0, 0.76, 0.2, 0.28)
const C_CAMVIS := Color(1.0, 0.35, 0.35, 0.30)
const C_GUARD := Color("ffb347")
const C_CAM := Color("ff6b6b")
const C_PLAYER := Color("5ad1ff")
const C_PLAN := Color("5ad1ff")
const C_TEXT := Color("e8eaf0")

func set_mission(m) -> void:
	mission = m
	queue_redraw()

func _layout() -> void:
	if mission == null:
		return
	var g = mission.grid
	cell_px = floorf(minf(size.x / g.width, size.y / g.height))
	origin = Vector2((size.x - cell_px * g.width) / 2.0, (size.y - cell_px * g.height) / 2.0)

func _gui_input(event: InputEvent) -> void:
	if mission == null:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_layout()
		var p: Vector2 = (event.position - origin) / cell_px
		var c := Vector2i(floori(p.x), floori(p.y))
		if mission.grid.in_bounds(c):
			cell_clicked.emit(c)

func _rect(c: Vector2i) -> Rect2:
	return Rect2(origin + Vector2(c) * cell_px, Vector2(cell_px, cell_px))

func _center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * cell_px

func _label(c: Vector2i, txt: String, col := C_TEXT) -> void:
	var f := ThemeDB.fallback_font
	var fs := int(cell_px * 0.55)
	var sz := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_string(f, _center(c) + Vector2(-sz.x / 2.0, sz.y * 0.3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw() -> void:
	if mission == null:
		return
	_layout()
	var g = mission.grid
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var r := _rect(c)
			var t: String = g.tile(c)
			if t == "#":
				draw_rect(r, C_WALL)
				continue
			draw_rect(r, C_FLOOR)
			draw_rect(r, C_GRID, false, 1.0)
	# vision overlays (under icons). Hatch lines make coverage readable without relying on colour alone.
	for gd in view.get("guards", []):
		_draw_vision(gd, _range_of(gd["id"]), C_VISION)
	for cd in view.get("cameras", []):
		if not cd["disabled"]:
			_draw_vision(cd, _range_of(cd["id"]), C_CAMVIS)
	# special tiles
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			match g.tile(c):
				"S": _label(c, "IN", C_PLAYER)
				"X": _label(c, "EXIT", Color("7CFC9A"))
				"T": _label(c, "$", Color("ffd34d"))
				"K": _label(c, "KEY", Color("c9a0ff"))
				"D":
					draw_rect(_rect(c).grow(-cell_px * 0.15), Color("8a6d3b"), false, 3.0)
				"L":
					draw_rect(_rect(c).grow(-cell_px * 0.12), Color("a33"), true)
					_label(c, "L", C_TEXT)
	for cd in mission.data.get("cameras", []):
		if cd.has("panel"):
			var pc := Vector2i(int(cd["panel"][0]), int(cd["panel"][1]))
			draw_rect(_rect(pc).grow(-cell_px * 0.2), Color("ff6b6b"), false, 2.0)
			_label(pc, "P", C_CAM)
	# plan polyline
	if plan_cells.size() > 1:
		var pts := PackedVector2Array()
		for c in plan_cells:
			pts.append(_center(c))
		draw_polyline(pts, C_PLAN, 3.0)
		for i in range(1, plan_cells.size()):
			draw_circle(_center(plan_cells[i]), cell_px * 0.12, C_PLAN)
	# cameras
	for cd in view.get("cameras", []):
		var cc: Vector2i = cd["pos"]
		var col := Color("777777") if cd["disabled"] else C_CAM
		draw_rect(_rect(cc).grow(-cell_px * 0.1), col)
		if not cd["disabled"]:
			draw_line(_center(cc), _center(cc) + Vector2(cd["facing"]) * cell_px * 0.9, Color.WHITE, 3.0)
		_label(cc, "C", Color.BLACK)
		_draw_meter(cc, cd["suspicion"])
	# guards
	for gd in view.get("guards", []):
		_draw_actor(gd["pos"], gd["facing"], C_GUARD, true)
		_draw_meter(gd["pos"], gd["suspicion"])
		var st: String = gd.get("state", "PATROL")
		if st != "PATROL":   # glyph as well as colour: ! = staring at you, ? = going to look
			var f := ThemeDB.fallback_font
			draw_string(f, _center(gd["pos"]) + Vector2(cell_px * 0.1, -cell_px * 0.5), "!" if st == "SUSPICIOUS" else "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(cell_px * 0.7), Color.WHITE)
	if show_player and view.has("player"):
		_draw_actor(view["player"], Vector2i.ZERO, C_PLAYER, false)

func _range_of(id: String) -> int:
	for gd in mission.data.get("guards", []):
		if gd["id"] == id:
			return int(gd.get("vision_range", 5))
	for cd in mission.data.get("cameras", []):
		if cd["id"] == id:
			return int(cd.get("range", 6))
	return 5

func _draw_vision(w: Dictionary, rng: int, col: Color) -> void:
	for c in Vision.visible_cells(mission.grid, w["pos"], w["facing"], rng):
		var r := _rect(c)
		draw_rect(r, col)
		# diagonal hatch so coverage is visible without colour
		draw_line(r.position + Vector2(0, r.size.y), r.position + Vector2(r.size.x, 0), Color(1, 1, 1, 0.18), 1.0)

func _draw_actor(c: Vector2i, facing: Vector2i, col: Color, is_guard: bool) -> void:
	var ctr := _center(c)
	var r := cell_px * 0.34
	if is_guard:
		var f := Vector2(facing) if facing != Vector2i.ZERO else Vector2(1, 0)
		var side := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([ctr + f * r * 1.4, ctr - f * r + side * r, ctr - f * r - side * r]), col)
	else:
		draw_circle(ctr, r, col)
		draw_arc(ctr, r, 0, TAU, 24, Color.WHITE, 2.0)

func _draw_meter(c: Vector2i, suspicion: int) -> void:
	if suspicion <= 0:
		return
	var r := _rect(c)
	var w := r.size.x / maxf(threshold, 1)
	for i in threshold:
		var seg := Rect2(r.position + Vector2(i * w, -6), Vector2(w - 2, 5))
		draw_rect(seg, Color("ff4d4d") if i < suspicion else Color(1, 1, 1, 0.2))
