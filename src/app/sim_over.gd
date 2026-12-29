class_name SimOver
extends RefCounted
## Pure rules for the "SIM OVER" convenience button, kept out of the UI so they can be tested against the real engine.
## SIM OVER auto-plays the remainder of the CURRENT over with the quick heuristic (AI.quick_intent / quick_delivery,
## not the coach oracle and not an optimal strategy). It never starts the next over and never makes a required
## decision (bowler or field for a new over) on the player's behalf.

## Over index (0-based) at which auto-play must hand control back: the end of the current over.
static func span(m: CricketMatch) -> int:
	## Overs a SIM press plays: one, or ten while the person is batting in a Test (a Test has no over limit and would otherwise need hundreds of presses).
	return 10 if (Rules.is_test(m.cur().rules) and m.user_is_batting()) else 1

static func target_over(m: CricketMatch) -> int:
	return m.cur().balls / Rules.bpo(m.cur().rules) + span(m)

## SIM OVER may only start inside a live over: a bowler must already be chosen when the user is bowling.
static func can_start(m: CricketMatch) -> bool:
	if m.s.phase != "play" or m.cur().done:
		return false
	if m.user_is_bowling() and m.cur().bowler < 0:
		return false
	return true

## What the auto-player should do next. Never returns anything that plays a ball without a legal bowler in place.
static func decide(m: CricketMatch, until: int) -> String:
	if until < 0 or not can_start(m):
		return "stop"
	if m.cur().balls / Rules.bpo(m.cur().rules) >= until:
		return "stop"        # over complete: control returns BEFORE any next-over decision is made
	return "ball"
