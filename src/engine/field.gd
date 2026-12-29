class_name Field
extends RefCounted
## Fielding presets. Positions are batter-relative (0 deg = straight, negative = off side for a
## right-hander, radius 0..1 where 1 is the rope and ~0.45 is the 30-yard circle). The same
## positions drive both the simulation (sector coverage) and the on-screen field.

const CIRCLE := 0.45
const IDS := ["attacking", "balanced", "defensive", "powerplay", "death", "spin_attack", "boundary"]

const PRESETS := {
	"attacking": {"name": "Attacking", "desc": "Catchers up, boundaries on offer. Wicket hunting.", "tags": ["Take Wickets", "Higher Risk"],
		"pos": [["Slip", -166, .11], ["2nd Slip", -152, .14], ["Gully", -130, .2], ["Point", -90, .34], ["Cover", -45, .36], ["Mid-off", -15, .38], ["Long-on", 12, .88], ["Short Leg", 105, .14], ["Midwicket", 55, .36]]},
	"balanced": {"name": "Balanced", "desc": "Standard field with balance between attack and control.", "tags": ["Contain Runs", "Take Wickets", "Lower Risk"],
		"pos": [["Slip", -165, .11], ["Point", -90, .36], ["Mid-off", -16, .40], ["Square Leg", 95, .36], ["Deep Cover", -45, .86], ["Long-on", 12, .90], ["Deep Midwicket", 55, .86], ["Fine Leg", 150, .86], ["Third Man", -140, .86]]},
	"defensive": {"name": "Defensive", "desc": "Sweepers out, singles denied inside. Protects 4s and 2s.", "tags": ["Contain Runs", "Fewer Boundaries"],
		"pos": [["Point", -90, .36], ["Cover", -42, .38], ["Mid-on", 18, .38], ["Square Leg", 98, .36], ["Deep Cover", -45, .8], ["Long-off", -12, .84], ["Long-on", 14, .84], ["Deep Midwicket", 58, .82], ["Deep Square", 110, .8]]},
	"powerplay": {"name": "Powerplay", "desc": "Legal in the first overs: two outside the circle.", "tags": ["Powerplay Legal", "Balanced"],
		"pos": [["Slip", -165, .11], ["Point", -90, .36], ["Cover", -45, .38], ["Mid-off", -15, .40], ["Mid-on", 15, .40], ["Midwicket", 55, .38], ["Square Leg", 95, .35], ["Third Man", -140, .86], ["Fine Leg", 150, .86]]},
	"death": {"name": "Death Overs", "desc": "Rope riders everywhere. Built for yorkers and slower balls.", "tags": ["Fewer Boundaries", "Singles Open"],
		"pos": [["Point", -90, .38], ["Mid-off", -18, .42], ["Mid-on", 18, .42], ["Square Leg", 96, .40], ["Third Man", -142, .94], ["Deep Cover", -40, .94], ["Long-on", 8, .96], ["Deep Midwicket", 55, .94], ["Fine Leg", 150, .94]]},
	"spin_attack": {"name": "Spin Attack", "desc": "Close catchers around the bat. Spinners hunt wickets.", "tags": ["Spin Wickets", "Legal in Powerplay"],
		"pos": [["Slip", -166, .11], ["Short Leg", 112, .13], ["Point", -90, .30], ["Cover", -45, .34], ["Mid-off", -15, .36], ["Mid-on", 15, .36], ["Midwicket", 50, .34], ["Long-on", 10, .90], ["Deep Midwicket", 60, .88]]},
	"boundary": {"name": "Boundary Protection", "desc": "Everyone on the rope. Singles are free, fours are hard.", "tags": ["Fewer Boundaries", "Singles Open"],
		"pos": [["Cover", -45, .44], ["Mid-on", 16, .44], ["Square Leg", 96, .44], ["Point", -90, .44], ["Deep Cover", -45, .96], ["Long-off", -12, .97], ["Long-on", 14, .97], ["Deep Midwicket", 58, .95], ["Fine Leg", 150, .95]]},
}

static func outside_count(pos: Array) -> int:
	var n := 0
	for p in pos:
		if p[2] > CIRCLE:
			n += 1
	return n

static func positions(preset: String, powerplay: bool, rules: Dictionary) -> Array:
	## Legalised copy of the preset (extra outside fielders pulled inside during a powerplay).
	var pos: Array = []
	for p in PRESETS[preset].pos:
		pos.append([p[0], float(p[1]), float(p[2])])
	return legalise(pos, powerplay, rules)

static func legalise(pos: Array, powerplay: bool, rules: Dictionary) -> Array:
	var lim: int = rules.pp_outside if powerplay else rules.outside
	while outside_count(pos) > lim:
		var best := -1
		for i in pos.size():
			if pos[i][2] > CIRCLE and (best < 0 or pos[i][2] > pos[best][2]):
				best = i
		pos[best][2] = 0.40
	return pos

static func was_adjusted(preset: String, powerplay: bool, rules: Dictionary) -> bool:
	return outside_count(PRESETS[preset].pos) > (rules.pp_outside if powerplay else rules.outside)

static func klass(r: float) -> int:
	return 0 if r < 0.2 else (1 if r < CIRCLE else (2 if r < 0.75 else 3))  # close, ring, mid, deep

const SECTOR_CENTERS := [0.0, 45.0, 90.0, 135.0, 180.0, -135.0, -90.0, -45.0]
const SECTOR_NAMES := ["down the ground", "midwicket", "square leg", "fine leg", "behind the keeper", "third man", "point", "cover"]

static func angdiff(a: float, b: float) -> float:
	return absf(fposmod(a - b + 180.0, 360.0) - 180.0)

static func coverage(pos: Array) -> Array:
	## 8 sectors x [close, ring, mid, deep] weighted by angular proximity.
	var cov: Array = []
	for k in 8:
		var c := [0.0, 0.0, 0.0, 0.0]
		for p in pos:
			var w := maxf(0.0, 1.0 - angdiff(p[1], SECTOR_CENTERS[k]) / 55.0)
			if w > 0.0:
				c[klass(p[2])] += w
		cov.append(c)
	return cov

static func assign(pos: Array, xi: Array, keeper: int, bowler: int) -> Array:
	## Maps each position to an xi index: best catchers close, best throwers deep, rest in the ring.
	var pool: Array = []
	for i in xi.size():
		if i != keeper and i != bowler:
			pool.append(i)
	var out: Array = []
	out.resize(pos.size())
	var order: Array = range(pos.size())
	order.sort_custom(func(x, y): return klass(pos[x][2]) < klass(pos[y][2]))
	for oi in order:
		var k := klass(pos[oi][2])
		var best := -1
		var bs := -1.0
		for i in pool:
			var a: Dictionary = xi[i].a
			var s: float = a.catching if k == 0 else (a.throwing if k == 3 else a.ground + a.agility * 0.3)
			if s > bs:
				bs = s
				best = i
		pool.erase(best)
		out[oi] = best
	return out

static func suggest_for(bowler: Dictionary, over: int, rules: Dictionary) -> String:
	if over < rules.powerplay_overs:
		return "spin_attack" if Pl.is_spin(bowler) else "powerplay"
	if Rules.death_overs(rules) > 0 and over >= rules.overs - Rules.death_overs(rules):
		return "death"
	return "spin_attack" if Pl.is_spin(bowler) else "balanced"

# ----------------------------------------------------------------------------------- custom fields
const NAMES := [[-165.0, "Slip", "Third Man"], [-130.0, "Gully", "Third Man"], [-90.0, "Point", "Deep Point"], [-45.0, "Cover", "Deep Cover"], [-15.0, "Mid-off", "Long-off"],
	[15.0, "Mid-on", "Long-on"], [55.0, "Midwicket", "Deep Midwicket"], [95.0, "Square Leg", "Deep Square Leg"], [135.0, "Short Fine Leg", "Fine Leg"], [168.0, "Leg Slip", "Fine Leg"]]

static func name_for(angle: float, r: float) -> String:
	## A cricket name for a spot the captain picked: the nearest of the standard positions, "Short" when close in and "Deep" out on the rope.
	var best := 0
	var bd := 1e9
	for i in NAMES.size():
		var d := angdiff(angle, NAMES[i][0])
		if d < bd:
			bd = d
			best = i
	if r < 0.2:
		var n: String = NAMES[best][1]
		return n if n in ["Slip", "Gully", "Leg Slip", "Short Fine Leg"] else "Short " + n
	return NAMES[best][1] if r < CIRCLE else NAMES[best][2]

static func check_custom(pos: Array, powerplay: bool, rules: Dictionary) -> String:
	## "" when the layout is legal, otherwise the reason. Nine fielders (the keeper and the bowler are fixed), inside the ground, and no more outside
	## the circle than the rules allow right now.
	if typeof(pos) != TYPE_ARRAY or pos.size() != 9:
		return "A field needs exactly nine fielders besides the keeper and the bowler."
	for p in pos:
		if typeof(p) != TYPE_ARRAY or p.size() < 3:
			return "A fielder has no position."
		if absf(float(p[1])) > 180.0 or float(p[2]) < 0.08 or float(p[2]) > 0.98:
			return "A fielder is outside the ground or on the pitch."
	var lim: int = rules.pp_outside if powerplay else rules.outside
	var out := outside_count(pos)
	if out > lim:
		return "%s only %d fielders may be outside the circle (you have %d)." % ["In the powerplay" if powerplay else "At most", lim, out]
	return ""
