class_name Pl
extends RefCounted
## Player helpers. A player is a Dictionary: {id,name,no,role,hand,kind,team,a:{attributes}}.

const PACE_KINDS := ["fast", "medium"]
const SPIN_KINDS := ["offspin", "legspin", "slow_left"]
const KIND_LABEL := {"": "Does not bowl", "fast": "Right-arm fast", "medium": "Right-arm medium", "offspin": "Off-spin",
	"legspin": "Leg-spin", "slow_left": "Left-arm orthodox", "left_fast": "Left-arm fast"}
const DELIVERY_LABEL := {
	"yorker": "Yorker", "good": "Good Length", "full": "Full", "short": "Short", "bouncer": "Bouncer", "slower": "Slower Ball",
	"stock": "Stock Ball", "topspinner": "Top-spinner", "googly": "Googly", "flipper": "Flipper", "slider": "Slider", "arm_ball": "Arm Ball"}
const DELIVERY_TIP := {
	"yorker": "Toe-crusher. Risky if missed, brutal at the death.",
	"good": "Hard to get away. The dependable ball.",
	"full": "Draws the drive. Swings if conditions help.",
	"short": "Pull-shot territory. Tests the batter's nerve.",
	"bouncer": "Hurries the batter. Limited per over.",
	"slower": "Mistimes big hits. Variation required.",
	"stock": "Natural turn. Reliable.",
	"topspinner": "Extra bounce and drop. Induces catches.",
	"googly": "Turns the other way. Tricky for the unwary.",
	"flipper": "Skids on. Bowled and LBW threat.",
	"slider": "Skids on straight.",
	"arm_ball": "Holds its line. Beats the inside edge."}

static func is_spin(p: Dictionary) -> bool:
	return String(p.kind) in SPIN_KINDS

static func is_pace(p: Dictionary) -> bool:
	return String(p.kind) in PACE_KINDS or String(p.kind) == "left_fast"

static func can_bowl(p: Dictionary) -> bool:
	return String(p.kind) != "" and p.a.accuracy >= 28

static func bat_ovr(p: Dictionary) -> int:
	var a: Dictionary = p.a
	return roundi(a.technique * .2 + a.timing * .2 + a.power * .15 + a.placement * .15 + a.vs_pace * .1 + a.vs_spin * .1 + a.temperament * .1)

static func bowl_ovr(p: Dictionary) -> int:
	if not can_bowl(p):
		return 0
	var a: Dictionary = p.a
	var main: float = a.spin if is_spin(p) else a.pace
	return roundi(main * .3 + a.accuracy * .3 + (a.swing if is_pace(p) else a.variation) * .12 + a.variation * .1 + a.control * .18)

static func field_ovr(p: Dictionary) -> int:
	var a: Dictionary = p.a
	return roundi(a.catching * .35 + a.throwing * .25 + a.ground * .25 + a.agility * .15)

static func overall(p: Dictionary) -> int:
	match String(p.role):
		"BOWL": return roundi(bowl_ovr(p) * .85 + bat_ovr(p) * .15)
		"AR": return roundi(bat_ovr(p) * .5 + bowl_ovr(p) * .5)
		"WK": return roundi(bat_ovr(p) * .8 + p.a.keeping * .2)
		_: return bat_ovr(p)

static func role_name(p: Dictionary) -> String:
	return {"BAT": "Batter", "BOWL": "Bowler", "AR": "All-rounder", "WK": "Wicketkeeper"}.get(String(p.role), "Player")

static func bat_style(p: Dictionary) -> String:
	return "Right-hand bat" if String(p.hand) == "R" else "Left-hand bat"

static func repertoire(p: Dictionary) -> Array:
	## Deliveries this bowler can actually execute (never offer the impossible).
	var out: Array = []
	if not can_bowl(p):
		return out
	var a: Dictionary = p.a
	var k := String(p.kind)
	if k == "fast" or k == "left_fast" or k == "medium":
		out.append("good")
		out.append("full")
		out.append("short")
		if a.accuracy >= 45:
			out.append("yorker")
		if a.variation >= 38:
			out.append("slower")
		if k != "medium" and a.pace >= 55 or (k == "medium" and a.pace >= 70):
			out.append("bouncer")
	else:
		out.append("stock")
		var v: float = a.variation
		match k:
			"offspin":
				if v >= 35: out.append("topspinner")
				if v >= 42: out.append("arm_ball")
				if v >= 52: out.append("slider")
			"legspin":
				if v >= 35: out.append("topspinner")
				if v >= 45: out.append("googly")
				if v >= 58: out.append("flipper")
			"slow_left":
				if v >= 35: out.append("topspinner")
				if v >= 42: out.append("arm_ball")
				if v >= 50: out.append("slider")
	return out

static func style_text(p: Dictionary) -> String:
	var s := bat_style(p)
	if can_bowl(p):
		s += " · " + String(KIND_LABEL.get(String(p.kind), ""))
	return s

static func short_name(p: Dictionary) -> String:
	var parts: PackedStringArray = String(p.name).split(" ")
	if parts.size() < 2:
		return String(p.name)
	return "%s. %s" % [parts[0].substr(0, 1), " ".join(parts.slice(1))]

static func tags(p: Dictionary) -> Array:
	## Up to three plain-language strengths and weaknesses read from the player's own numbers (shown on the card and in the matchup panels).
	## Batting tags compare a skill with the batter's own average, so "weak vs short ball" means weaker there than elsewhere; bowling tags are absolute.
	var out: Array = []
	var bowl_tags: Array = []
	var a: Dictionary = p.a
	if bat_ovr(p) >= 40:
		var vs := {"vs_pace": "pace", "vs_spin": "spin", "vs_short": "the short ball", "vs_yorker": "yorkers"}
		var mean := 0.0
		for k in vs:
			mean += float(a[k]) / vs.size()
		var worst := ""
		var best := ""
		for k in vs:
			if worst == "" or float(a[k]) < float(a[worst]):
				worst = k
			if best == "" or float(a[k]) > float(a[best]):
				best = k
		if mean - float(a[worst]) >= 7.0:
			out.append("Struggles against %s" % vs[worst])
		if float(a[best]) - mean >= 7.0:
			out.append("Strong against %s" % vs[best])
		if int(a.power) >= 80:
			out.append("Big hitter")
		elif int(a.technique) >= 80 and int(a.power) < 70:
			out.append("Classical accumulator")
		if int(a.temperament) <= 55:
			out.append("Nervy under pressure")
	if can_bowl(p) and bowl_ovr(p) >= 55:
		if int(a.accuracy) >= 80:
			bowl_tags.append("Pinpoint accuracy")
		if is_spin(p) and int(a.spin) >= 80:
			bowl_tags.append("Big turn")
		if is_pace(p) and int(a.pace) >= 82:
			bowl_tags.append("Genuine pace")
		if int(a.variation) >= 80:
			bowl_tags.append("Hard to read")
		if int(a.stamina) <= 55:
			bowl_tags.append("Tires quickly")
	var ordered: Array = (bowl_tags + out) if String(p.role) in ["BOWL", "AR"] else (out + bowl_tags)      # a bowler's bowling comes first
	return ordered.slice(0, 3)

static func poss(name: String) -> String:
	## Possessive of a name: "Titans'" and "Kulkar's".
	return name + ("'" if name.ends_with("s") or name.ends_with("S") else "'s")

