extends SceneTree
func _init() -> void:
	var m := SimLib.make_match(5, 0, 1, 1)
	m.toss(true)
	if m.s.phase == "toss": m.elect("bat")
	m.ai_prepare()
	var inn := m.cur()
	if inn.bowler < 0: m.set_bowler(m.available_bowlers()[0].i)
	if inn.field_stale: m.set_field("balanced")
	for i in [1,2,3,4,6]:
		var dv := {"type": "good", "line": "stumps", "tactic": "none"}
		var c := m.ball_ctx(i, dv)
		var be := Resolver.bat_eff(c); var bw := Resolver.bow_eff(c)
		var pr := Resolver.probs(c)
		print(i, " bat ", snappedf(be,0.1), " bow ", snappedf(bw,0.1), " edge ", snappedf((be-bw-8)/50.0,0.01), " fm ", Resolver._neutral(i), " probs ", pr)
	print(m.s.venue)
	quit()
