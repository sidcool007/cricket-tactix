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
const DOTS := ["defended solidly", "beaten outside off", "left alone", "no run", "blocked back to the bowler", "swings and misses", "good ball, nothing on it", "played and missed",
	"pushes at it and finds no bat", "a watchful forward defence", "leaves it and the keeper takes it", "beats the outside edge", "played straight to the fielder, no run",
	"dug out from the crease", "rides the bounce and lets it go", "a tight line, no room to score", "shoulders arms", "jabs it into the ground"]
# Variants for the rarer outcomes. Each keeps the marker words the tests and the scoreboard rely on (Wide!, NO BALL, the dismissal keyword, a bye or leg bye).
const WIDE_WHERE := ["down the leg side", "too wide outside off", "well wide of the stumps", "high and wide", "way outside the tramlines", "across the batter and down leg"]
const WIDE_FORMS := ["%sWide! %s strays %s.", "%sWide! %s sends it %s.", "%sWide! A loose delivery from %s, %s.", "%sWide! %s is off target, %s."]
const NOBALL_FORMS := ["%sNO BALL! %s oversteps. Free hit coming up.", "%sNO BALL! %s is over the line. Free hit next.", "%sNO BALL! %s has overstepped and it is a free hit."]
const BYES := ["beats everything, and they scamper a bye.", "is missed by everyone, and they run a bye.", "beats the bat and the keeper, and they steal a bye."]
const LEGBYES := ["off the pad for a leg bye. Loud appeal turned down.", "clips the pad and trickles away for a leg bye.", "off the thigh pad for a leg bye. A half-hearted appeal."]
const BOWLED := ["BOWLED! %s stumps are shattered.", "BOWLED! %s stumps are knocked back.", "BOWLED! Through the gate, %s is gone.", "BOWLED! %s misses and the stumps are rattled."]
const LBW := ["LBW! Plumb in front, %s has to go.", "LBW! Struck on the pad right in front, %s is given out.", "LBW! %s is trapped on the crease."]
const CAUGHT_BEHIND := ["CAUGHT BEHIND! %s gets a thin edge.", "CAUGHT BEHIND! A feather of an edge, %s walks.", "CAUGHT BEHIND! %s nicks it and the keeper takes it."]
const STUMPED := ["STUMPED! %s is beaten and the keeper whips off the bails.", "STUMPED! %s is out of the crease and the keeper is quick."]

static func sur(n: String) -> String:
	var i := n.find(" ")
	return n.substr(i + 1) if i >= 0 else n

static func _idx(a: Array, ev: Dictionary) -> int:
	return (int(ev.over) * 31 + int(ev.score[0]) * 17 + int(ev.score[2]) * 7 + int(ev.batter_i) * 3 + int(ev.bowler_i)) % a.size()

static func _pick(a: Array, ev: Dictionary) -> String:
	return a[_idx(a, ev)]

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
			"bowled":
				var bi := _idx(BOWLED, ev)
				out = head + String(BOWLED[bi]) % (Pl.poss(who) if bi < 2 else who)      # the first two forms say "<name>'s stumps", the others use the plain name
			"lbw": out = head + _pick(LBW, ev) % who
			"caught_behind": out = head + _pick(CAUGHT_BEHIND, ev) % who
			"stumped": out = head + _pick(STUMPED, ev) % who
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
			out = "NO BALL! %s Free hit next." % out
		elif ev.extra == "wide":
			out = "Wide! %s" % out
	elif k == "wide" or ev.extra == "wide":
		out = _pick(WIDE_FORMS, ev) % [fh, b, _pick(WIDE_WHERE, ev)]
		if int(ev.runs) > 1:
			out += " %d runs in all." % int(ev.runs)
	elif ev.extra == "noball":
		out = _pick(NOBALL_FORMS, ev) % [head, b]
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
		out = head + _pick(BYES, ev)
	elif ev.legbye > 0:
		out = head + _pick(LEGBYES, ev)
	else:
		out = head + q + _pick(DOTS, ev) + "."
	if ev.milestone == "50":
		out += " FIFTY for %s!" % t
	elif ev.milestone == "100":
		out += " A CENTURY for %s!" % t
	return out
