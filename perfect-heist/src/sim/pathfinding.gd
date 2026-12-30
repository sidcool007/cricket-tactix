## Deterministic BFS pathfinding. Neighbour order is fixed (N,E,S,W) so ties always resolve identically.
extends RefCounted

const MapGrid = preload("res://src/sim/map_grid.gd")

## Returns cells from `from` (exclusive) to `to` (inclusive); [] if from == to; null if unreachable.
static func path(grid, from: Vector2i, to: Vector2i, has_key := false):
	if not grid.is_walkable(from, has_key) or not grid.is_walkable(to, has_key):
		return null
	if from == to:
		return []
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in MapGrid.DIRS:
			var n: Vector2i = cur + d
			if prev.has(n) or not grid.is_walkable(n, has_key):
				continue
			prev[n] = cur
			if n == to:
				var out: Array[Vector2i] = []
				var c := to
				while c != from:
					out.push_front(c)
					c = prev[c]
				return out
			queue.append(n)
	return null
