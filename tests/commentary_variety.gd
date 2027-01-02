extends SceneTree
## Repetition audit: how varied is the commentary a player reads?   godot --headless --script tests/commentary_variety.gd -- [matches]
## Plays matches with the quick engine, normalises every commentary line (player names replaced) and counts distinct sentence templates per outcome kind, the most
## repeated ones, and the longest run of identical consecutive templates. A guardrail against a game that reads the same all evening; not a literary judgement.
func _initialize() -> void:
	var n := 30
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		n = int(a[0])
	var by_kind := {}
	var total := 0
	var longest_same := 0
	var run := 0
	var last := ""
	for k in n:
		var m := SimLib.make_match(31000 + k, k % 8, (k + 3) % 8, 1, 20)
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat")
		var g := 0
		while not m.is_over() and g < 4000:
			g += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.step_quick()
		for inn in m.s.inn:
			for e in inn.log:
				var t := String(e.get("text", ""))
				for nm in [String(e.get("bowler", "")), String(e.get("batter", ""))]:
					if nm != "":
						t = t.replace(nm, "{P}")
						var parts: PackedStringArray = nm.split(" ")
						if parts.size() > 1:
							t = t.replace(String(parts[parts.size() - 1]), "{P}")
				var kind := String(e.get("kind", ""))
				if bool(e.get("w", false)):
					kind = "wicket"
				var d: Dictionary = by_kind.get(kind, {})
				d[t] = int(d.get(t, 0)) + 1
				by_kind[kind] = d
				total += 1
				if t == last:
					run += 1
				else:
					run = 1
				longest_same = maxi(longest_same, run)
				last = t
	print("VARIETY lines=%d matches=%d longest run of an identical line=%d" % [total, n, longest_same])
	var fails: Array = []
	if longest_same > 3:
		fails.append("the same line %d times in a row" % longest_same)
	for kind in by_kind:
		var d: Dictionary = by_kind[kind]
		var cnt := 0
		var top := ""
		var topn := 0
		for t in d:
			cnt += int(d[t])
			if int(d[t]) > topn:
				topn = int(d[t])
				top = t
		if cnt >= 100 and float(topn) / float(cnt) > 0.15:
			fails.append("%s: one line is %.0f%% of %d lines" % [kind, 100.0 * topn / cnt, cnt])
		print("VARIETY %-10s lines %5d distinct %4d (%.0f%%) most repeated x%d: %s" % [kind, cnt, d.size(), 100.0 * d.size() / maxf(cnt, 1), topn, top.left(90)])
	print("VARIETY SUMMARY %d guardrail failures %s (guardrails: no outcome kind with 100+ lines has one line above 15%% of them; no line repeated more than 3 times in a row)" % [fails.size(), str(fails)])
	quit(1 if fails.size() > 0 else 0)
