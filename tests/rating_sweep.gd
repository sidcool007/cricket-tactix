extends SceneTree
## How much do ratings matter? Prints (1) the per-ball outcome odds for a weak, equal and elite batter against a weak, equal and elite bowler
## (same ball, same conditions) and (2) how often the strongest squad beats the weakest.
## usage: godot --headless --script tests/rating_sweep.gd -- [matches] [key=value CAL overrides]
func _scaled(p: Dictionary, target: float, kind: String) -> Dictionary:
	var q: Dictionary = p.duplicate(true)
	var base: float = float(Pl.bat_ovr(p)) if kind == "bat" else float(Pl.bowl_ovr(p))
	var k := target / maxf(base, 1.0)
	for key in q.a:
		if key in ["stamina", "temperament"]:
			continue
		q.a[key] = clampf(float(q.a[key]) * k, 5.0, 99.0)
	return q

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 120
	for a in args.slice(1):
		var kv: PackedStringArray = a.split("=")
		Resolver.CAL[kv[0]] = float(kv[1])
	var m := SimLib.make_match(5, 0, 1, 1, 20)
	m.toss(true)
	if m.s.phase == "toss":
		m.elect("bat")
	for i in 14:
		m.step_quick()
	m.ai_prepare()
	var dvs: Array = m.deliveries(m.cur().bowler)
	var dv := {"type": "stock", "line": "stumps", "tactic": "none"}
	for d in dvs:
		if d.ok:
			dv = {"type": d.type, "line": "stumps", "tactic": "none"}
			break
	var c := m.ball_ctx(6, dv)
	var rows := {}
	for bo in [60, 72, 85]:
		for wo in [60, 72, 85]:
			var cc := c.duplicate(true)
			cc.batter = _scaled(c.batter, bo, "bat")
			cc.bowler = _scaled(c.bowler, wo, "bow")
			var p := Resolver.probs(cc)
			rows["bat%d_bowl%d" % [bo, wo]] = p
	for k in rows:
		var p: Dictionary = rows[k]
		print("SWEEP %s six=%.1f four=%.1f dot=%.1f out=%.1f" % [k, p["6"] * 100.0, p["4"] * 100.0, p["dot"] * 100.0, p["W"] * 100.0])
	var strong := 0
	var tot := 0
	var runs_a := 0.0
	var runs_b := 0.0
	for k in n:
		var a := 0 if k % 2 == 0 else 7        # Indus Titans (strongest) and Delta Tigers (weakest), both batting orders
		var b := 7 if k % 2 == 0 else 0
		var mm := SimLib.make_match(7000 + k, a, b, 1)
		mm.toss(true)
		if mm.s.phase == "toss":
			mm.elect("bat" if k % 4 < 2 else "bowl")
		var guard := 0
		while not mm.is_over() and guard < 2000:
			guard += 1
			if mm.s.phase == "break":
				mm.continue_after_break()
				continue
			mm.step_quick()
		var w: int = int(mm.s.result.get("winner", -1))
		tot += 1
		if w >= 0 and mm.s.teams[w].id == Content.world()[0].id:
			strong += 1
	print("SWEEP strongest_beats_weakest=%d of %d (%.0f%%)" % [strong, tot, 100.0 * strong / tot])
	quit()
