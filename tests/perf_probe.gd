extends SceneTree
## Per-call cost of the decision helpers the UI calls on every ball (headless CPU, not a device measurement).
func _init() -> void:
	var m := SimLib.make_match(5, 0, 1, 1, 20, 0)
	m.toss(true)
	if m.s.phase == "toss": m.elect("bat")
	for i in 40:
		m.step_quick()
	m.ai_prepare()
	var N := 30
	var t := Time.get_ticks_usec()
	for i in N: AI.hint_intent(m)
	print("hint_intent   %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0 / N))
	t = Time.get_ticks_usec()
	for i in N: AI.hint_delivery(m)
	print("hint_delivery %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0 / N))
	t = Time.get_ticks_usec()
	for i in N: AI.choose_delivery(m)
	print("choose_delivery %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0 / N))
	t = Time.get_ticks_usec()
	for i in N: AI.choose_intent(m)
	print("choose_intent %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0 / N))
	t = Time.get_ticks_usec()
	for i in 100:
		if m.s.phase != "play": break
		m.step_ai(false)
	print("step_ai (full) %.2f ms/ball" % ((Time.get_ticks_usec() - t) / 1000.0 / 100.0))
	quit()
