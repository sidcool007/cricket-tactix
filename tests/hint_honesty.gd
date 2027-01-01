extends SceneTree
## Explainability check: is the coach's written reason consistent with the intent it recommends?   godot --headless --script tests/hint_honesty.gd -- [matches]
## hint_intent() picks the intent from the model's values and writes a reason from situation rules. If the two disagree (text says "rotate" while the
## recommended intent is 6) the player is told something the game does not believe. This counts such disagreements over simulated batting positions.
func _class(why: String) -> String:
	if why.begins_with("Free hit") or why.begins_with("Need ") or why.begins_with("This matchup favours aggression"):
		return "aggressive"
	if why.begins_with("Comfortable rate") or why.begins_with("Lower order is thin") or why.begins_with("Build the innings"):
		return "passive"
	return "neutral"

func _initialize() -> void:
	var n := 10
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		n = int(a[0])
	var total := 0
	var bad := 0
	var by_why := {}
	var examples: Array = []
	for k in n:
		var m := SimLib.make_match(7000 + k, k % 8, (k + 3) % 8, 1, 20, -1)      # no human side: with one, the engine waits for human choices and the loop would spin on one position
		m.toss(true)
		if m.s.phase == "toss":
			m.elect("bat" if k % 2 == 0 else "bowl")
		var guard := 0
		while not m.is_over() and guard < 3000:
			guard += 1
			if m.s.phase == "break":
				m.continue_after_break()
				continue
			m.ai_prepare()
			var inn := m.cur()
			if int(inn.idx) == 1 and (guard % 3 == 0) and not m.s.phase in ["toss", "break", "done"]:   # chasing positions: where the reason rules branch on the required rate
				var h: Dictionary = AI.hint_intent(m)
				var c := _class(String(h.why))
				total += 1
				var key := String(h.why).left(24)
				var rec: Array = by_why.get(key, [0, 0])
				rec[0] += 1
				var ok := not ((String(h.get("stance", "")) == "aggressive" and int(h.intent) < 4) or (String(h.get("stance", "")) == "cautious" and int(h.intent) >= 4)) and c != "__never__"
				if not ok:
					bad += 1
					rec[1] += 1
					if examples.size() < 4:
						examples.append("%s -> intent %d" % [h.why, h.intent])
				by_why[key] = rec
			var it: int = AI.choose_intent(m)
			if m.play_ball(it, AI.choose_delivery(m, false, true)).is_empty():
				break                                    # never spin on one position
		print("HINT progress match %d of %d: positions so far %d, contradictory %d" % [k + 1, n, total, bad])
	print("HINT positions=%d contradictory=%d (%.1f%%)" % [total, bad, 100.0 * bad / maxf(total, 1)])
	for key in by_why:
		print("HINT %-26s shown %4d  contradicts the recommended intent %4d" % [key, by_why[key][0], by_why[key][1]])
	for e in examples:
		print("HINT example: ", e)
	quit(0)
