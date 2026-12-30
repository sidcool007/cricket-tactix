class_name Rules
extends RefCounted
## Versioned, data-driven rules. Rules are plain dictionaries so they persist with a match.
##
## Formats (see docs/FORMATS.md): T5, T10, T20, the 100-ball format ("H100"), ODI and Test. Everything the engine needs about a format lives in this
## dictionary: balls per over, quotas, powerplay and field limits per phase, the tempo of scoring and (for Test) days, sessions and innings. An old save
## without the newer keys loads as the T20 family because every reader uses the helpers below, which carry the defaults.

const FORMATS := ["T5", "T10", "T20", "H100", "ODI", "TEST"]
const LABELS := {"T5": "T5", "T10": "T10", "T20": "T20", "H100": "The Hundred", "ODI": "ODI", "TEST": "Test"}
const SUBS := {"T5": "5 OVERS A SIDE", "T10": "10 OVERS A SIDE", "T20": "20 OVERS A SIDE", "H100": "100 BALLS A SIDE", "ODI": "50 OVERS A SIDE", "TEST": "FIVE DAYS, TWO INNINGS EACH"}

static func t20(overs: int = 20) -> Dictionary:
	var pp: int = 6 if overs >= 20 else (3 if overs >= 10 else 2)
	return {
		"name": "T20" if overs == 20 else "T%d" % overs,
		"version": 1, "overs": overs, "max_wickets": 10,
		"max_bowler_overs": maxi(1, ceili(overs / 5.0)),
		"powerplay_overs": pp, "pp_outside": 2, "outside": 5,
		"bouncers_per_over": 2, "free_hit": true, "super_over": true,
	}

static func make(id: String) -> Dictionary:
	## The rules of a format by its id. Unknown ids fall back to T20 (a corrupt or future save never stops a match from loading).
	match id:
		"T5": return t20(5)
		"T10": return t20(10)
		"H100": return hundred()
		"ODI": return odi()
		"TEST": return test()
	return t20(20)

static func format_of(r: Dictionary) -> String:
	## The id of a rules dictionary ("T20" for anything an older save wrote).
	var n := String(r.get("name", "T20"))
	if n == "The Hundred" or n == "H100":
		return "H100"
	if n == "ODI" or n == "TEST":
		return n
	if n == "T5" or n == "T10":
		return n
	return "T20"

static func for_overs(overs: int) -> Dictionary:
	## Back-compat: older careers and settings stored the format as a number of overs.
	if overs >= 50:
		return odi()
	return t20(overs)

static func hundred() -> Dictionary:
	var r := t20(20)
	r["name"] = "The Hundred"
	r["version"] = 1
	r["overs"] = 20                       # twenty sets of five balls
	r["bpo"] = 5
	r["max_bowler_overs"] = 4             # at most twenty balls a bowler
	r["powerplay_overs"] = 5              # the first 25 balls
	r["consecutive"] = true               # a bowler may bowl two sets in a row (ten balls), as the captain likes
	r["max_consecutive"] = 2              # ...but never three: a bowler delivers five or ten consecutive balls
	r["end_balls"] = 10                   # the ends change every ten balls, not at the end of each five-ball set (so the strike changes then, not at each set)
	r["par_k"] = 0.97
	r["tempo"] = {"dot": 1.0, "run": 1.0, "b4": 1.07, "b6": 1.12, "w": 1.0}
	return r

static func odi() -> Dictionary:
	var r := t20(50)
	r["name"] = "ODI"
	r["version"] = 1
	r["max_bowler_overs"] = 10
	r["powerplay_overs"] = 10             # overs 1-10: two outside the circle
	r["pp_outside"] = 2
	r["mid_outside"] = 4                  # overs 11-40: four outside
	r["outside"] = 5                      # overs 41-50: five outside
	r["death_from"] = 40
	r["bouncers_per_over"] = 2
	r["par_k"] = 1.72
	r["fat_ref"] = 48.0
	r["tempo"] = {"dot": 1.55, "run": 0.80, "b4": 0.95, "b6": 0.75, "w": 0.66}
	return r

static func test() -> Dictionary:
	## Defined with the Test engine (see docs/FORMATS.md). A day is about 72 overs of play; four innings; a draw when the five days run out.
	var r := t20(0)
	r["name"] = "TEST"
	r["version"] = 1
	r["overs"] = 0                        # no limit on an innings
	r["test"] = true
	r["days"] = 5
	r["day_overs"] = 72                   # 90 overs are scheduled; slow over rates and bad light leave about 72 of play a day
	r["innings_each"] = 2
	r["follow_on"] = 200
	r["max_bowler_overs"] = 99            # no quota in a Test
	r["powerplay_overs"] = 0
	r["pp_outside"] = 5
	r["outside"] = 5
	r["free_hit"] = false
	r["super_over"] = false
	r["bouncers_per_over"] = 2
	r["par_k"] = 1.0
	r["fat_ref"] = 60.0
	r["tempo"] = {"dot": 3.3, "run": 0.79, "b4": 1.6, "b6": 0.95, "w": 0.78}
	return r

static func super_over(base: Dictionary) -> Dictionary:
	var r: Dictionary = base.duplicate()
	r["overs"] = 1
	r["max_wickets"] = 2
	r["max_bowler_overs"] = 1
	r["powerplay_overs"] = 1
	r["bpo"] = bpo(base)                  # a tied Hundred is settled over five balls, not six (every other format: six)
	r.erase("end_balls")
	r.erase("max_consecutive")
	r.erase("mid_outside")
	r.erase("death_from")
	r.erase("tempo")
	return r

# ---------------------------------------------------------------------------------- readers (every engine and UI path goes through these)
static func end_balls(r: Dictionary) -> int:
	## Balls between changes of ends; the batters swap ends (strike) at that point. An over in every other format.
	return int(r.get("end_balls", bpo(r)))

static func bpo(r: Dictionary) -> int:
	return int(r.get("bpo", 6))

static func is_test(r: Dictionary) -> bool:
	return bool(r.get("test", false))

static func innings_balls(r: Dictionary) -> int:
	## Balls in a limited-overs innings (0 for a Test: no limit).
	return int(r.get("overs", 20)) * bpo(r)

static func xp_overs(r: Dictionary) -> int:
	## The length a format counts for in the XP formula (a Test is a long match; the Hundred is a T20-sized one).
	return 40 if is_test(r) else int(r.get("overs", 20))

static func test_total_balls(r: Dictionary) -> int:
	return int(r.get("days", 5)) * int(r.get("day_overs", 72)) * bpo(r)

static func quota_balls(r: Dictionary) -> int:
	return int(r.get("max_bowler_overs", 4)) * bpo(r)

static func par_k(r: Dictionary) -> float:
	return float(r.get("par_k", float(r.get("overs", 20)) / 20.0))

static func at(r: Dictionary, over: int) -> Dictionary:
	## The rules as they stand in a given over: the outside-the-circle limit depends on the phase (ODI: 2, then 4, then 5).
	if not r.has("mid_outside"):
		return r
	var o := r.duplicate()
	if over >= int(r.get("death_from", 40)):
		o["outside"] = int(r.outside)
	else:
		o["outside"] = int(r.mid_outside)
	return o

static func death_overs(r: Dictionary) -> int:
	## How many closing overs count as "the death" (4 in T20, 10 in ODI, none in a Test).
	if is_test(r):
		return 0
	return maxi(10 if int(r.get("overs", 20)) >= 40 else 4, 0)

static func par_rate(r: Dictionary) -> float:
	## A par run rate per over of the format, for the pressure and hint wording that used to assume T20 (7.5).
	if is_test(r):
		return 3.2
	var t: Dictionary = r.get("tempo", {})
	if t.is_empty():
		return 7.5 if int(r.get("overs", 20)) >= 10 else 8.4
	return 5.4 if int(r.get("overs", 20)) >= 40 else 8.0
