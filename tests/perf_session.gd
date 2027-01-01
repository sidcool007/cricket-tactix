extends SceneTree
## Performance of a long session, without a renderer.   godot --headless --script tests/perf_session.gd -- MATCHES [FORMAT]
## Plays MATCHES consecutive matches in which both sides use the full AI (the strongest, slowest decisions), timing every decision and every ball,
## the save checkpoint after every ball (pack and checksum), and watching memory. Reports p50 / p95 / p99 / max in milliseconds.
func _pct(a: Array, p: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[mini(int(float(b.size() - 1) * p), b.size() - 1)])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 10
	var fmt: String = a[1] if a.size() > 1 else "T20"
	var t_bowler: Array = []
	var t_field: Array = []
	var t_delivery: Array = []
	var t_intent: Array = []
	var t_ball: Array = []
	var t_pack: Array = []
	var sizes: Array = []
	var mem0 := int(OS.get_static_memory_usage())
	var mem_after: Array = []
	var balls := 0
	for k in n:
		var m := SimLib.make_match(15000 + k, k % 8, (k * 3 + 1) % 8 if (k * 3 + 1) % 8 != k % 8 else (k + 2) % 8, 1, 20, -1, fmt)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat")
		var guard := 0
		while not m.is_over() and guard < 6000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			var inn := m.cur()
			if inn.bowler < 0:
				var t0 := Time.get_ticks_usec()
				m.ai_prepare()
				t_bowler.append((Time.get_ticks_usec() - t0) / 1000.0)
				if inn.bowler < 0:
					m.set_bowler(AI.quick_bowler(m, RandomNumberGenerator.new()))
			if inn.field_stale:
				var tf := Time.get_ticks_usec()
				m.set_field(AI.choose_field(m))
				t_field.append((Time.get_ticks_usec() - tf) / 1000.0)
			var t1 := Time.get_ticks_usec()
			var dv: Dictionary = AI.choose_delivery(m)
			t_delivery.append((Time.get_ticks_usec() - t1) / 1000.0)
			var t2 := Time.get_ticks_usec()
			var it: int = AI.choose_intent(m)
			t_intent.append((Time.get_ticks_usec() - t2) / 1000.0)
			var t3 := Time.get_ticks_usec()
			var ev := m.play_ball(it, dv)
			t_ball.append((Time.get_ticks_usec() - t3) / 1000.0)
			if ev.is_empty():
				continue
			balls += 1
			var t4 := Time.get_ticks_usec()
			var bytes := SaveStore.pack({"m": m.s, "ctx": {"mode": "quick"}})
			t_pack.append((Time.get_ticks_usec() - t4) / 1000.0)
			if balls % 50 == 0:
				sizes.append(bytes.size())
		mem_after.append(int(OS.get_static_memory_usage()) - mem0)
	var kb := func(x: float) -> String: return "%.0f KB" % (x / 1024.0)
	print("PERF format=%s matches=%d balls=%d (every decision by the full AI, the strongest and slowest)" % [fmt, n, balls])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["bowler + field prep", _pct(t_bowler, 0.5), _pct(t_bowler, 0.95), _pct(t_bowler, 0.99), _pct(t_bowler, 1.0)])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["field choice", _pct(t_field, 0.5), _pct(t_field, 0.95), _pct(t_field, 0.99), _pct(t_field, 1.0)])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["delivery choice", _pct(t_delivery, 0.5), _pct(t_delivery, 0.95), _pct(t_delivery, 0.99), _pct(t_delivery, 1.0)])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["batting intent choice", _pct(t_intent, 0.5), _pct(t_intent, 0.95), _pct(t_intent, 0.99), _pct(t_intent, 1.0)])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["resolve one ball", _pct(t_ball, 0.5), _pct(t_ball, 0.95), _pct(t_ball, 0.99), _pct(t_ball, 1.0)])
	print("PERF ms  %-22s p50 %.2f  p95 %.2f  p99 %.2f  max %.2f" % ["checkpoint pack+hash", _pct(t_pack, 0.5), _pct(t_pack, 0.95), _pct(t_pack, 0.99), _pct(t_pack, 1.0)])
	print("PERF checkpoint size: first %s, largest %s" % [kb.call(float(sizes[0]) if sizes.size() > 0 else 0.0), kb.call(float(sizes.max()) if sizes.size() > 0 else 0.0)])
	print("PERF static memory growth after each match (bytes over the start): %s" % str(mem_after))
	quit(0)
