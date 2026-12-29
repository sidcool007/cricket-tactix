class_name Pacing
extends RefCounted
## Presentation timing only: how long the match screen holds after a resolved ball before offering the next decision.
## Pure function so the screen and the pacing tests use exactly the same numbers. It can never influence an outcome.

static func after_delay(ev: Dictionary, speed: float, auto_playing: bool) -> float:
	var delay := 0.12
	if not ev.wicket.is_empty():
		delay = 1.05
	elif ev.milestone != "":
		delay = 1.0
	elif ev.boundary == 6:
		delay = 0.7
	elif ev.boundary == 4:
		delay = 0.5
	elif ev.extra == "wide":
		delay = 0.3
	elif ev.extra == "noball":
		delay = 0.6
	if ev.over_end and ev.innings_end == "":
		delay = maxf(delay, 0.55)
	if speed <= 0.0:
		delay *= 0.3
	elif speed > 2.5:
		delay *= 0.4
	elif speed > 1.5:
		delay *= 0.6
	if auto_playing:
		delay *= 0.6
	if ev.innings_end != "":
		delay = maxf(delay, 0.9)
	return delay
