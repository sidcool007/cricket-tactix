## Vision rules (see docs/SSOT.md). A guard sees a cell when:
##  1. the cell is in front: forward > 0 and lateral <= forward (a 90 degree cone on the grid),
##  2. forward distance <= range,
##  3. Bresenham line of sight from guard to cell is not blocked by a wall (endpoints excluded).
extends RefCounted

static func line_of_sight(grid, a: Vector2i, b: Vector2i) -> bool:
	var x0 := a.x
	var y0 := a.y
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var err := dx + dy
	while true:
		if not (x0 == a.x and y0 == a.y) and not (x0 == b.x and y0 == b.y):
			if grid.is_opaque(Vector2i(x0, y0)):
				return false
		if x0 == b.x and y0 == b.y:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy
	return true

static func in_cone(origin: Vector2i, facing: Vector2i, vision_range: int, cell: Vector2i) -> bool:
	var d := cell - origin
	if d == Vector2i.ZERO:
		return true
	var forward := d.x * facing.x + d.y * facing.y
	var lateral := absi(d.x * facing.y - d.y * facing.x)
	return forward > 0 and forward <= vision_range and lateral <= forward

static func can_see(grid, origin: Vector2i, facing: Vector2i, vision_range: int, cell: Vector2i) -> bool:
	return in_cone(origin, facing, vision_range, cell) and line_of_sight(grid, origin, cell)

## Every walkable cell the guard currently sees. Used for the on-screen vision overlay.
static func visible_cells(grid, origin: Vector2i, facing: Vector2i, vision_range: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in grid.height:
		for x in grid.width:
			var c := Vector2i(x, y)
			if grid.is_walkable(c) and can_see(grid, origin, facing, vision_range, c):
				out.append(c)
	return out
