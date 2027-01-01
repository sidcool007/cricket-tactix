extends SceneTree
## Replayability study: does a run of matches between the SAME two sides keep producing different games?   godot --headless --script tests/replay_study.gd -- [matches per pair]
## Plays consecutive T20 matches (different seeds, everything else equal) for two pairings and measures the variety a player would feel over a 20-match stretch:
## who wins, how far totals spread, how many distinct ways a batter is out, how many different players top-score or take the match award, how often a
## scoreline repeats exactly. These are GUARDRAILS against a stale game (always the same winner, the same score, the same hero); they are not a fun score
## and not evidence of realism. Decisions are made by the AI for both sides; human play adds more variety, so this is a floor, not a ceiling.
var fails: Array = []

func _std(a: Array) -> float:
	if a.size() < 2:
		return 0.0
	var m := 0.0
	for x in a:
		m += float(x)
	m /= a.size()
	var v := 0.0
	for x in a:
		v += (float(x) - m) * (float(x) - m)
	return sqrt(v / (a.size() - 1))

func _mean(a: Array) -> float:
	var m := 0.0
	for x in a:
		m += float(x)
	return m / maxf(a.size(), 1)

func _chk(name: String, ok: bool, detail: String) -> void:
	print("REPLAY %s %s  %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		fails.append(name)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var pairs := [[0, 1], [2, 3]]          # two pairings: sixty full-AI matches took over 15 minutes
	for pr in pairs:
		var wins := [0, 0]
		var ties := 0
		var firsts: Array = []
		var seconds: Array = []
		var scorelines := {}
		var kinds := {}
		var scorers := {}
		var poms := {}
		var chase_wins := 0
		var decided := 0
		var margins: Array = []
		for k in n:
			var m := SimLib.make_match(90000 + k * 7 + pr[0] * 1000, pr[0], pr[1], 1, 20)
			SimLib.play_out(m)
			var res: Dictionary = m.s.result
			if String(res.get("type", "")) == "win":
				wins[int(res.winner)] += 1
				decided += 1
				var chased: bool = int(res.winner) == int(m.s.inn[1].bat)
				if chased:
					chase_wins += 1
				margins.append(int(res.get("margin", 0)))
			else:
				ties += 1
			var i0: Dictionary = m.s.inn[0]
			var i1: Dictionary = m.s.inn[1]
			firsts.append(int(i0.runs))
			seconds.append(int(i1.runs))
			var key := "%d/%d v %d/%d" % [int(i0.runs), int(i0.wkts), int(i1.runs), int(i1.wkts)]
			scorelines[key] = int(scorelines.get(key, 0)) + 1
			for inn in [i0, i1]:
				var best := -1
				var best_r := -1
				for j in 11:
					if int(inn.bc[j].runs) > best_r:
						best_r = int(inn.bc[j].runs)
						best = j
				var sk := "%d|%d" % [int(inn.bat), best]
				scorers[sk] = int(scorers.get(sk, 0)) + 1
				for e in inn.log:
					var wk := String(e.get("wk", ""))
					if wk != "":
						kinds[wk] = int(kinds.get(wk, 0)) + 1
			var mom: Dictionary = res.get("mom", {})
			if not mom.is_empty():
				var pk := "%s|%s" % [str(mom.get("side", "")), str(mom.get("i", mom.get("name", "")))]
				poms[pk] = int(poms.get(pk, 0)) + 1
		var tag := "pair %d v %d" % [pr[0], pr[1]]
		var share := float(wins[0]) / maxf(decided, 1)
		var repeats := 0
		for key in scorelines:
			if int(scorelines[key]) > 1:
				repeats += int(scorelines[key]) - 1
		print("REPLAY %s  wins %d-%d ties %d  chase wins %d of %d  first-innings mean %.0f sd %.1f  second mean %.0f sd %.1f  margins mean %.0f" % [tag, wins[0], wins[1], ties, chase_wins, decided, _mean(firsts), _std(firsts), _mean(seconds), _std(seconds), _mean(margins)])
		print("REPLAY %s  distinct dismissal kinds %d %s  distinct top scorers %d  distinct match awards %d  repeated scorelines %d" % [tag, kinds.size(), str(kinds), scorers.size(), poms.size(), repeats])
		_chk(tag + ": neither side wins everything", share >= 0.15 and share <= 0.85, "side one won %.0f%% of %d decided matches" % [share * 100.0, decided])
		_chk(tag + ": totals spread", _std(firsts) >= 18.0, "first-innings standard deviation %.1f (guardrail >= 18)" % _std(firsts))
		_chk(tag + ": several ways of getting out", kinds.size() >= 5, "%d kinds seen (guardrail >= 5)" % kinds.size())
		_chk(tag + ": different heroes", scorers.size() >= 6 and poms.size() >= 5, "%d distinct top scorers, %d distinct match awards (guardrail >= 6 and >= 5)" % [scorers.size(), poms.size()])
		_chk(tag + ": no repeated scoreline", repeats <= 1, "%d repeats among %d matches (guardrail <= 1)" % [repeats, n])
	print("REPLAY SUMMARY %d guardrail failures %s" % [fails.size(), str(fails)])
	quit(1 if fails.size() > 0 else 0)
