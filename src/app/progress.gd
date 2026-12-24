class_name Progress
extends RefCounted
## Cosmetic progression maths (XP). Pure functions so they can be unit-tested; never touches the match engine.

## XP for a finished match: effort counts as well as winning, harder AI pays more, and the flat part scales with
## match length so a 5-over game is not the fastest way to level up.
static func match_xp(won: bool, runs: int, wk: int, fours: int, sixes: int, diff: int, overs: int = 20) -> int:
	var base := int((60 + (80 if won else 0)) * clampf(float(overs) / 20.0, 0.25, 1.0))
	var perf := mini(runs, 200) / 4 + wk * 8 + fours + sixes * 2
	return int((base + perf) * (1.0 + 0.15 * diff))
