class_name Trails
extends RefCounted
## Cosmetic rewards: ball-trail colours unlocked by level. Presentation only; never touches the engine.

const LIST := [
	{"id": "gold", "name": "Gold", "lv": 1, "col": Color("F2D27A")},
	{"id": "ice", "name": "Ice", "lv": 2, "col": Color("7FD8FF")},
	{"id": "fire", "name": "Fire", "lv": 4, "col": Color("FF7A3D")},
	{"id": "neon", "name": "Neon", "lv": 6, "col": Color("5CFF9A")},
	{"id": "royal", "name": "Royal", "lv": 8, "col": Color("C28BFF")},
	{"id": "legend", "name": "Legend", "lv": 10, "col": Color("FFFFFF")},
]

## Colour for a chosen id at a player level; anything unknown or still locked falls back to the free default.
static func color_for(id: String, level: int) -> Color:
	for t in LIST:
		if t.id == id and level >= int(t.lv):
			return t.col
	return LIST[0].col

## Trails that become available when going from level a to level b.
static func unlocked_between(a: int, b: int) -> Array:
	var out: Array = []
	for t in LIST:
		if int(t.lv) > a and int(t.lv) <= b:
			out.append(t)
	return out
