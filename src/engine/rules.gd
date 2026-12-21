class_name Rules
extends RefCounted
## Versioned, data-driven rules. Rules are plain dictionaries so they persist with a match.

static func t20(overs: int = 20) -> Dictionary:
	var pp: int = 6 if overs >= 20 else (3 if overs >= 10 else 2)
	return {
		"name": "T20" if overs == 20 else "T%d" % overs,
		"version": 1, "overs": overs, "max_wickets": 10,
		"max_bowler_overs": maxi(1, ceili(overs / 5.0)),
		"powerplay_overs": pp, "pp_outside": 2, "outside": 5,
		"bouncers_per_over": 2, "free_hit": true, "super_over": true,
	}

static func super_over(base: Dictionary) -> Dictionary:
	var r: Dictionary = base.duplicate()
	r["overs"] = 1
	r["max_wickets"] = 2
	r["max_bowler_overs"] = 1
	r["powerplay_overs"] = 1
	return r
