extends SceneTree
## Batch calibration per format: godot --headless --script tests/format_calib.gd -- FORMAT N [mode] [key=value ...]
## Prints one FCAL line with the numbers docs/FORMATS.md quotes. The AI plays both sides (quick heuristics or the full value model).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var fmt: String = args[0] if args.size() > 0 else "T20"
	var n := int(args[1]) if args.size() > 1 else 100
	var mode: String = args[2] if args.size() > 2 else "quick"
	var tempo := {}
	for a in args.slice(3):
		var kv: PackedStringArray = a.split("=")
		tempo[kv[0]] = float(kv[1])
	var r := Rules.make(fmt)
	var B := Rules.bpo(r)
	var agg := {"balls": 0, "runs": 0, "dots": 0, "bound": 0, "wk": 0, "inn": 0, "allout": 0, "tot": 0.0, "chase": 0, "tie": 0, "dec": 0, "pp_r": 0, "pp_b": 0, "mid_r": 0, "mid_b": 0, "dth_r": 0, "dth_b": 0, "maxq": 0, "sizes": []}
	var dov := Rules.death_overs(r)
	var t0 := Time.get_ticks_msec()
	for k in n:
		var a := k % 8
		var b := (k * 3 + 1) % 8
		if a == b:
			b = (b + 1) % 8
		var m := SimLib.make_match(5000 + k, a, b, 1, 20, -1, fmt)
		if not tempo.is_empty():
			var tp: Dictionary = m.s.rules.get("tempo", {}).duplicate()
			for key in tempo:
				tp[key] = tempo[key]
			m.s.rules["tempo"] = tp
			m.s.main_rules = m.s.rules
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 20000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			var ev: Dictionary = m.step_quick() if mode == "quick" else m.step_ai()
			if int(ev.inn) > 1 and not Rules.is_test(r):
				continue
			if ev.legal:
				agg.balls += 1
				var ov: int = ev.over
				agg.runs += int(ev.runs)
				if ov < int(r.powerplay_overs):
					agg.pp_r += int(ev.runs)
					agg.pp_b += 1
				elif dov > 0 and ov >= int(r.overs) - dov:
					agg.dth_r += int(ev.runs)
					agg.dth_b += 1
				else:
					agg.mid_r += int(ev.runs)
					agg.mid_b += 1
				if int(ev.runs) == 0 and ev.wicket.is_empty():
					agg.dots += 1
			if int(ev.boundary) >= 4:
				agg.bound += 1
			if not ev.wicket.is_empty():
				agg.wk += 1
		if guard >= 20000:
			print("FCAL STALL fmt=%s match=%d" % [fmt, k])
		for i in m.s.inn.size():
			var inn: Dictionary = m.s.inn[i]
			if inn.so:
				continue
			agg.inn += 1
			agg.tot += inn.runs
			agg.sizes.append(inn.runs)
			if inn.end_reason == "all_out":
				agg.allout += 1
		var res: Dictionary = m.s.result
		var t: String = String(res.get("type", ""))
		if t == "tie":
			agg.tie += 1
		elif t == "draw":
			agg.dec += 1
		elif t == "win" and m.s.inn.size() >= 2 and int(res.winner) == int(m.s.inn[m.s.inn.size() - 1].bat) and not Rules.is_test(r):
			agg.chase += 1
	var dt := Time.get_ticks_msec() - t0
	var b2: float = maxf(agg.balls, 1)
	agg.sizes.sort()
	var sd := 0.0
	var mean: float = agg.tot / maxf(agg.inn, 1)
	for x in agg.sizes:
		sd += (float(x) - mean) * (float(x) - mean)
	sd = sqrt(sd / maxf(agg.inn, 1))
	print("FCAL fmt=%s n=%d ms/match=%.0f rpo=%.2f dot%%=%.1f boundary%%=%.1f wkts/100b=%.2f inn_avg=%.1f inn_sd=%.1f inn_min=%d inn_max=%d allout%%=%.1f chase%%=%.1f ties=%d draws=%d" % [fmt, n, float(dt) / n, agg.runs * float(B) / b2, agg.dots * 100.0 / b2, agg.bound * 100.0 / b2, agg.wk * 100.0 / b2, mean, sd, agg.sizes[0] if agg.sizes.size() > 0 else 0, agg.sizes[-1] if agg.sizes.size() > 0 else 0, agg.allout * 100.0 / maxf(agg.inn, 1), agg.chase * 100.0 / n, agg.tie, agg.dec])
	print("FCAL phases fmt=%s pp_rpo=%.2f mid_rpo=%.2f death_rpo=%.2f" % [fmt, agg.pp_r * float(B) / maxf(agg.pp_b, 1), agg.mid_r * float(B) / maxf(agg.mid_b, 1), agg.dth_r * float(B) / maxf(agg.dth_b, 1)])
	quit()
