extends RefCounted
## NOT the game AI. A crude, stateless-ish policy that lets the headless harness
## and tests play whole matches. The real AI (milestone M3) replaces it.
## Uses its own RNG stream so engine randomness is unaffected.

const Rng = preload("res://engine/core/rng.gd")
var rng


func _init(seed_v: int) -> void:
	rng = Rng.new(seed_v, 77)


func toss() -> Dictionary:
	return {"winner": rng.rand_int(2), "choice": "bat" if rng.rand_int(2) == 0 else "field"}


func pick_bowler(e) -> String:
	var opts: Array = e.legal_bowlers()
	var w: Array = []
	for id in opts:
		var s := float(e.player(id).bowling.main)
		if e.phase() == "death":
			s = s * s / 40.0
		w.append(int(s))
	return opts[rng.weighted_index(w)]


func pick_ball(e) -> Dictionary:
	var reps: Array = e.legal_deliveries(e.bowler)
	var dw: Array = []
	for d in reps:
		var w := 2
		if e.phase() == "death" and (d == "yorker" or d == "slower_ball"):
			w = 5
		elif e.phase() == "powerplay" and (d == "good_length" or d == "full"):
			w = 4
		dw.append(w)
	var delivery: String = reps[rng.weighted_index(dw)]
	var iw := [30, 14, 4, 30, 22]  # intents 1,2,3,4,6 baseline mix
	if e.phase() == "middle":
		iw = [38, 20, 5, 26, 11]
	elif e.phase() == "death":
		iw = [20, 12, 4, 30, 34]
	if e.innings == 1:
		var rr: float = e.required_rate()
		if rr > 11.0:
			iw = [6, 4, 2, 40, 55]
		elif rr < 6.0:
			iw = [40, 20, 6, 25, 8]
	if e.wkts >= 7:
		iw = [iw[0] * 2, iw[1] * 2, iw[2], iw[3], iw[4]]
	var intent: int = [1, 2, 3, 4, 6][rng.weighted_index(iw)]
	var presets: Array = e.legal_field_presets()
	var field := "balanced"
	if e.phase() == "powerplay" and "powerplay" in presets:
		field = "powerplay"
	elif e.phase() == "death" and "death_overs" in presets:
		field = "death_overs"
	elif e.player(e.bowler).bowling.style == "spin" and "spin_attack" in presets:
		field = "spin_attack"
	var line: String = ["off", "stump", "leg"][rng.weighted_index([4, 5, 1])]
	var mode: String = ["control", "standard", "attack", "variation"][rng.weighted_index([3, 5, 2, 1])]
	return {"d": delivery, "i": intent, "f": field, "l": line, "m": mode}


## Plays a match to completion. Returns the engine.
func play_match(e) -> void:
	var t := toss()
	e.do_toss(t.winner, t.choice)
	var guard := 0
	while not e.is_complete():
		guard += 1
		if guard > 1000:
			push_error("policy guard tripped: match did not terminate")
			return
		if e.status == "innings_ready" or e.status == "innings_break":
			e.start_innings()
		var r: Dictionary = e.set_bowler(pick_bowler(e))
		assert(r.is_empty(), "policy chose illegal bowler")
		while e.status == "in_play":
			var b := pick_ball(e)
			var ev: Dictionary = e.play_ball(b.d, b.i, b.f, b.l, b.m)
			assert(not ev.has("error"), "policy chose illegal ball: " + str(ev))
