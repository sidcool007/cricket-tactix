class_name Commentary
extends RefCounted
## Commentary is generated from the authoritative event only, and uses a deterministic pick
## (hash of the event) so it never consumes simulation randomness.

const SHOT_FOUR := ["drives crisply down the ground", "whips it through midwicket", "pulls it through square leg", "glances it fine for four",
	"edges it past the keeper", "guides it down to third man", "cuts it past point", "drives through the covers"]
const SHOT_SIX := ["launches it over long-on", "swats it into the stands over midwicket", "pulls it high over square leg", "scoops it over fine leg",
	"ramps it over the keeper", "upper-cuts it over third man", "slashes it over point", "lofts it over extra cover"]
const SHOT_RUN := ["pushes it down the ground", "works it off the pads", "clips it to square leg", "tucks it away fine", "nudges it behind",
	"steers it down to third man", "cuts it to point", "drives it to cover"]
const DOTS := ["defended solidly", "beaten outside off", "left alone", "no run", "blocked back to the bowler", "swings and misses", "good ball, nothing on it", "played and missed"]

static func sur(n: String) -> String:
	var i := n.find(" ")
	return n.substr(i + 1) if i >= 0 else n

static func _pick(a: Array, ev: Dictionary) -> String:
	var h: int = (int(ev.over) * 31 + int(ev.score[0]) * 17 + int(ev.score[2]) * 7 + int(ev.batter_i) * 3 + int(ev.bowler_i)) % a.size()
	return a[h]

static func dname(t: String) -> String:
	return String(Pl.DELIVERY_LABEL.get(t, t)).to_lower()

static func line(m: CricketMatch, ev: Dictionary) -> String:
	var b := sur(ev.bowler)
	var t := sur(ev.batter)
	var head := "%s to %s, %s, " % [b, t, dname(ev.dtype)]
	var q := ""
	if ev.quality == "loose": q = "a loose one. "
	elif ev.quality == "peach": q = "a beauty. "
	var fh := "FREE HIT! " if ev.free_hit else ""
	var out := ""
	var k: String = ev.kind
	if not ev.wicket.is_empty():
		var w: Dictionary = ev.wicket
		var who: String = sur(w.out_name)
		match w.kind:
			"bowled": out = head + "BOWLED! %s's stumps are shattered." % who
			"lbw": out = head + "LBW! Plumb in front, %s has to go." % who
			"caught_behind": out = head + "CAUGHT BEHIND! %s gets a thin edge." % who
			"stumped": out = head + "STUMPED! %s is beaten and the keeper whips off the bails." % who
			"hit_wicket": out = head + "HIT WICKET! %s steps back and disturbs the stumps." % who
			"run_out": out = "RUN OUT! %s is short of the crease after a sharp throw from %s." % [who, sur(w.fielder)]
			_:
				if w.fielder == ev.bowler:
					out = head + "CAUGHT AND BOWLED! %s takes a sharp return catch." % b
				else:
					out = head + "OUT! %s holds the catch at %s. %s has to go." % [sur(w.fielder), String(w.pos_name).to_lower(), who]
		out = fh + out if ev.free_hit and w.kind == "run_out" else out
		if w.kind == "run_out" and int(ev.bat_runs) > 0:
			out += " They had completed %d." % int(ev.bat_runs)       # the scoreboard credits that run, so the sentence must too
		# a dismissal on an extra must say so as well: the ball does not count, and the next one is a free hit after a no-ball
		if ev.extra == "noball":
			out = "NO BALL! %s oversteps, yet there is a wicket. %s Free hit next." % [b, out]
		elif ev.extra == "wide":
			out = "Wide! %s strays, but it still brings a wicket. %s" % [b, out]
	elif k == "wide" or ev.extra == "wide":
		out = "%sWide! %s strays %s." % [fh, b, ["down the leg side", "too wide outside off", "well wide of the stumps"][int(ev.score[0]) % 3]]
		if int(ev.runs) > 1:
			out += " %d runs in all." % int(ev.runs)
	elif ev.extra == "noball":
		out = "%sNO BALL! %s oversteps. Free hit coming up." % [head, b]
		if ev.bat_runs > 0:
			out = "%sNO BALL and %d off the bat! Free hit next." % [head, ev.bat_runs]
	elif ev.boundary == 4:
		out = head + q + "%s %s for FOUR!" % [t, SHOT_FOUR[ev.sector] if ev.sector < 8 else "finds the rope"]
		if ev.sector == 4: out = head + "FOUR! Thick edge runs away past the keeper."
	elif ev.boundary == 6:
		out = head + q + "%s %s. SIX!" % [t, SHOT_SIX[ev.sector]]
	elif ev.bat_runs > 0:
		var n := "a single" if ev.bat_runs == 1 else ("two" if ev.bat_runs == 2 else "three")
		out = head + "%s %s for %s." % [t, SHOT_RUN[ev.sector], n]
		if ev.overthrow > 0:
			out += " Overthrow! %d extra." % ev.overthrow
	elif ev.bye > 0:
		out = head + "beats everything, and they scamper a bye."
	elif ev.legbye > 0:
		out = head + "off the pad for a leg bye. Loud appeal turned down."
	else:
		out = head + q + _pick(DOTS, ev) + "."
	if ev.milestone == "50":
		out += " FIFTY for %s!" % t
	elif ev.milestone == "100":
		out += " A CENTURY for %s!" % t
	return out
