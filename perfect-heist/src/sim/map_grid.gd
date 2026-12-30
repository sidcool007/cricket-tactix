## MapGrid: tile map parsed from ASCII rows. Pure data, no rendering.
## Legend: '#' wall, '.' floor, 'S' entry, 'X' exit, 'T' target, 'D' door (walkable, blocks sight),
## 'L' locked door (blocks sight; player needs the keycard, guards pass), 'K' keycard pickup.
extends RefCounted

const WALL := "#"
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)] # N,E,S,W fixed order

var width: int = 0
var height: int = 0
var rows: Array = []
var entry := Vector2i(-1, -1)
var exit_cell := Vector2i(-1, -1)
var target := Vector2i(-1, -1)
var key_cell := Vector2i(-1, -1)

static func from_rows(map_rows: Array):
	var g = load("res://src/sim/map_grid.gd").new()
	g.rows = map_rows.duplicate()
	g.height = map_rows.size()
	for y in g.height:
		var row: String = map_rows[y]
		g.width = maxi(g.width, row.length())
		for x in row.length():
			match row[x]:
				"S": g.entry = Vector2i(x, y)
				"X": g.exit_cell = Vector2i(x, y)
				"T": g.target = Vector2i(x, y)
				"K": g.key_cell = Vector2i(x, y)
	return g

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.y < height and c.x < rows[c.y].length()

func tile(c: Vector2i) -> String:
	return rows[c.y][c.x] if in_bounds(c) else WALL

func is_wall(c: Vector2i) -> bool:
	return tile(c) == WALL

## Walls and doors block line of sight.
func is_opaque(c: Vector2i) -> bool:
	var t := tile(c)
	return t == "#" or t == "D" or t == "L"

## `has_key`: whether the mover can pass locked doors (guards always can).
func is_walkable(c: Vector2i, has_key := false) -> bool:
	if not in_bounds(c) or is_wall(c):
		return false
	return tile(c) != "L" or has_key
