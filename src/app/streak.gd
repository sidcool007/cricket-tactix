class_name Streak
extends RefCounted
## Pure daily-streak rules (unit tested). Day numbers are whole UTC days.

## A streak survives only if the last completion was today or yesterday.
static func live(done_day: int, streak: int, day: int) -> int:
	return streak if done_day >= day - 1 else 0

static func after_win(done_day: int, streak: int, day: int) -> int:
	# already done today, or done on a later day (the device clock went backwards): the streak does not move
	return streak if done_day >= day else live(done_day, streak, day) + 1
