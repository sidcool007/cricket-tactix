extends SceneTree
## Spread of innings totals and margins, AI vs AI with the full AI (not the quick heuristics). godot --headless --script tests/spread_probe.gd -- N diff
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 100
	var diff := int(a[1]) if a.size() > 1 else 1
	var tots: Array = []
	var byp: Dictionary = {}
	var big := 0
	var close := 0
	for k in n:
		var m := SimLib.make_match(6000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 1) % 8, diff, 20, 0)
		m.toss(true)
		if m.s.phase == "toss": m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 3000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		for x in m.s.inn:
			if not x.so:
				tots.append(x.runs)
				var pk: String = String(m.s.venue.get("pitch", "?"))
				if not byp.has(pk): byp[pk] = []
				byp[pk].append(x.runs)
		var r: Dictionary = m.s.result
		if r.get("by", "") == "runs" and int(r.margin) >= 100: big += 1
		if (r.get("by", "") == "runs" and int(r.margin) <= 10) or (r.get("by", "") == "wickets" and int(r.get("balls_left", 99)) <= 6): close += 1
	var mean := 0.0
	for t in tots: mean += t
	mean /= tots.size()
	var v := 0.0
	for t in tots: v += (t - mean) * (t - mean)
	print("innings n=%d mean %.1f sd %.1f | wins by >=100 runs %d%% | close finishes %d%%" % [tots.size(), mean, sqrt(v / tots.size()), big * 100 / n, close * 100 / n])
	for pk in byp:
		var arr: Array = byp[pk]
		var mu := 0.0
		for t in arr: mu += t
		mu /= arr.size()
		var vv := 0.0
		for t in arr: vv += (t - mu) * (t - mu)
		print("  pitch %-7s n=%3d mean %.1f sd %.1f" % [pk, arr.size(), mu, sqrt(vv / arr.size())])
	quit()
