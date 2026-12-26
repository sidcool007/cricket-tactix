extends SceneTree
## Prints what is actually persisted in the profile file (run with the same XDG_DATA_HOME as the app run you want to inspect).
func _initialize() -> void:
	var d := SaveStore.read("profile")
	if d.is_empty():
		print("PROFILE none")
		quit(1)
		return
	var t: Dictionary = d.get("tournament", {})
	print("PROFILE matches=%d wins=%d runs=%d wickets=%d history=%d stars=%s star_total=%d daily_done=%d daily_streak=%d daily_wins=%d cup_stage=%s cup_round=%d cup_results=%d champion=%d mute=%s master=%.2f ach=%d recorded=%d xp=%d cups=%d cup_ach=%s" % [
		int(d.stats.matches), int(d.stats.wins), int(d.stats.runs), int(d.stats.wickets), d.history.size(), str(d.stars), _sum(d.stars),
		int(d.daily.done_day), int(d.daily.streak), int(d.daily.wins), str(t.get("stage", "-")), int(t.get("round", 0)), t.get("results", {}).size(), int(t.get("champion", -1)),
		str(d.settings.mute), float(d.settings.master), d.ach.size(), d.get("recorded", []).size(), int(d.get("xp", 0)), int(d.get("cups", 0)), str(d.ach.has("cup"))])
	quit()

func _sum(m: Dictionary) -> int:
	var n := 0
	for k in m:
		n += int(m[k])
	return n
