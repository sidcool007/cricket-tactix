class_name SimLib
extends RefCounted

static func make_match(seed_v: int, a_i: int, b_i: int, diff: int, overs: int = 20, user: int = -1, fmt: String = "") -> CricketMatch:
	var w := Content.world()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var xi: Array = [Content.default_xi(w[a_i]), Content.default_xi(w[b_i])]
	var keepers: Array = []
	for side in 2:
		var t: Dictionary = w[[a_i, b_i][side]]
		var k := 0
		for j in 11:
			if t.squad[xi[side][j]].role == "WK":
				k = j
		keepers.append(k)
	var m := CricketMatch.create({"teams": [w[a_i], w[b_i]], "xi": xi, "captain": [0, 0], "keeper": keepers, "user": user, "diff": diff,
		"rules": (Rules.make(fmt) if fmt != "" else Rules.t20(overs)), "venue": Content.pick_venue(rng), "seed": seed_v})
	return m

static func play_out(m: CricketMatch, fast: bool = true, forced_intent: int = 0, forced_side: int = -1) -> void:
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat" if m.s.seed % 2 == 0 else "bowl")
	var guard := 0
	while not m.is_over() and guard < 3000:
		guard += 1
		if m.s.phase == "break":
			m.continue_after_break()
			continue
		m.ai_prepare()
		var inn := m.cur()
		var intent := 0
		if forced_intent > 0 and inn.bat == forced_side:
			intent = forced_intent
		else:
			intent = AI.choose_intent(m)
		var dv := AI.choose_delivery(m, false, fast)
		m.play_ball(intent, dv)
