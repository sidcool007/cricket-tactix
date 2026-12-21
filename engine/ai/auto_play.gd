extends RefCounted
## Drives a match with captain AIs. Powers Sim (whole match), Stance mode (play on until an
## interrupt) and the opposition. Every decision goes through the normal engine inputs and
## decision log, so replay stays exact.

const CaptainAI = preload("res://engine/ai/captain_ai.gd")


## Advances the match by one ball (starting an innings / choosing a bowler if needed).
## `ais` is indexed by team (0, 1). Returns the delivery event, or {} if nothing was played.
static func step(e, ais: Array) -> Dictionary:
	if e.status == "toss":
		var winner: int = ais[0].rng.rand_int(2)   # AI stream, never the engine RNG (keeps replay exact)
		e.do_toss(winner, ais[winner].toss_choice(e.view()))
		return {}
	if e.status == "innings_ready" or e.status == "innings_break":
		e.start_innings()
	if e.status == "need_bowler":
		var err: Dictionary = e.set_bowler(ais[e.bowl_team()].choose_bowler(e.view(), e.legal_bowlers()))
		assert(err.is_empty(), "AI chose an illegal bowler")
	if e.status != "in_play":
		return {}
	var v: Dictionary = e.view()
	var plan: Dictionary = ais[e.bowl_team()].choose_ball(v)
	var intent: int = ais[e.bat_team].choose_intent(v, plan.f)   # the batter sees the field, not the delivery
	var ev: Dictionary = e.play_ball(plan.d, intent, plan.f, plan.l, plan.m)
	assert(not ev.has("error"), "AI chose an illegal ball: " + str(ev))
	return ev


static func play_match(e, ais: Array) -> void:
	var guard := 0
	while not e.is_complete():
		guard += 1
		assert(guard < 1000, "auto-play did not terminate")
		step(e, ais)


## Why Stance mode should hand control back to the player after `ev`. "" = keep playing.
static func interrupt_reason(ev: Dictionary, e) -> String:
	if ev.is_empty():
		return ""
	if e.is_complete():
		return "match_over"
	if ev.wicket != null:
		return "wicket"
	var bpo: int = int(e.rules.balls_per_over)
	if ev.legal and e.legal_balls % bpo == 0:
		if e.over_index() == int(e.rules.powerplay_overs):
			return "powerplay_over"
		return "over_end"
	var bs: Dictionary = e.batter_state.get(e.striker, {"runs": 0})
	var before: int = int(bs.runs) - int(ev.bat_runs)
	for m in [50, 100]:
		if before < m and int(bs.runs) >= m:
			return "milestone"
	if e.innings == 1 and e.balls_left() <= 18 and e.target - e.runs <= 24:
		return "tight_finish"
	return ""


## Plays on with the current stance until an interrupt (or `max_balls`). Returns the reason.
static func play_until_interrupt(e, ais: Array, max_balls: int = 1000) -> String:
	for i in max_balls:
		var ev := step(e, ais)
		var why := interrupt_reason(ev, e)
		if why != "":
			return why
	return "limit"
