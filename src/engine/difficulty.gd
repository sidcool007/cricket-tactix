class_name Difficulty
extends RefCounted
## Difficulty changes AI decision quality and AI execution consistency only. Outcomes are never rigged.

const LEVELS := [
	{"id": 0, "name": "Rookie", "desc": "Relaxed AI that makes tactical mistakes. Coach hints on.", "tau": .55, "blunder": .12, "read": 0.0, "exec": 1.20, "hints": true},
	{"id": 1, "name": "Pro", "desc": "A fair contest. Sensible AI captain.", "tau": .22, "blunder": .04, "read": .30, "exec": 1.0, "hints": true},
	{"id": 2, "name": "Veteran", "desc": "Sharp AI that reads your patterns.", "tau": .10, "blunder": .012, "read": .60, "exec": .92, "hints": false},
	{"id": 3, "name": "Legend", "desc": "Ruthless AI, near-perfect execution. No hints.", "tau": .04, "blunder": 0.0, "read": .90, "exec": .84, "hints": false},
]

static func get_level(i: int) -> Dictionary:
	return LEVELS[clampi(i, 0, 3)]
