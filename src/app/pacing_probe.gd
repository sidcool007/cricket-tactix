class_name PacingProbe
extends RefCounted
## Developer-only (godot -- --pacing=N): how long a match takes, from the game's own animation builder (FieldView) and the
## shared pause rules (Pacing). Prints EXPERIENCE lines; it plays nothing and changes nothing.

static func run(host: Control, matches: int) -> void:
	var fv := FieldView.new()
	fv.size = Vector2(680, 680)
	host.add_child(fv)
	await host.get_tree().process_frame
	var ms = load("res://src/ui/screens/match_screen.gd")
	var speeds := {"1x": ms.SPEEDS[1], "2x": ms.SPEEDS[2], "SKIP": ms.SPEEDS[0]}
	var sum := {"1x": 0.0, "2x": 0.0, "SKIP": 0.0}
	var n := 0
	var decisions := 0
	var matches_played := 0
	for k in matches:
		var m := Game.new_match_for(k % 8, (k * 3 + 1) % 8, {"seed": 12000 + k, "diff": 1})
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 3000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			var ev := m.step_quick()
			if ev.is_empty():
				continue
			decisions += 1
			var an: Dictionary = fv._build(ev)
			for name in speeds:
				var sp: float = speeds[name]
				sum[name] += (0.0 if sp <= 0.0 else float(an.dur) / sp) + Pacing.after_delay(ev, sp, false)
			n += 1
		matches_played += 1
	var dpm := float(decisions) / maxf(matches_played, 1)
	var per := {}
	for name in sum:
		per[name] = sum[name] / maxf(n, 1)
	print("PACING deliveries_per_T20=%.1f sec_per_ball_1x=%.2f sec_per_ball_2x=%.2f sec_per_ball_skip=%.2f" % [dpm, per["1x"], per["2x"], per["SKIP"]])
	for think in [3.0, 5.0, 8.0]:
		print("PACING estimate think=%.0fs T20=%.0f min T10=%.0f min T5=%.0f min (1x); T20 at 2x=%.0f min" % [think,
			dpm * (per["1x"] + think) / 60.0, dpm * 0.5 * (per["1x"] + think) / 60.0, dpm * 0.25 * (per["1x"] + think) / 60.0, dpm * (per["2x"] + think) / 60.0])
	var t20: float = dpm * (per["1x"] + 5.0) / 60.0
	var t5: float = dpm * 0.25 * (per["1x"] + 5.0) / 60.0
	var ok: bool = t20 >= 20.0 and t20 <= 45.0 and t5 <= 10.0 and per["1x"] >= 0.8 and per["1x"] <= 3.2
	print("PACING %s guardrails: T20 at 5 s thinking 20-45 min (got %.1f), T5 under 10 min (got %.1f), ball animation 0.8-3.2 s (got %.2f)" % ["OK" if ok else "FAIL", t20, t5, per["1x"]])
	host.get_tree().quit()
