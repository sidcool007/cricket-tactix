class_name ChaosBot
extends Node
## Developer-only monkey tester (`--drive=chaos`): hammers the real UI with random presses, double taps, Android back
## requests, pause/resume notifications and window resizes, and checks match-state invariants as it goes.
## Prints CHAOS lines; the caller greps the log for SCRIPT ERROR. Has no effect in normal builds.

var main: Control
var rng := RandomNumberGenerator.new()
var actions := 0
var limit := 3000
var seen := {}
var screens := {}
var busy_since := -1
var soft_locks := 0
var violations: Array = []
var small := {}   # touch-target audit: buttons whose clickable rectangle is under 84 canvas px (48 dp) tall, per screen
const SIZES := [Vector2i(720, 1280), Vector2i(720, 1560), Vector2i(540, 960), Vector2i(1080, 1920), Vector2i(600, 1024), Vector2i(1000, 720)]

func _ready() -> void:
	rng.seed = int(OS.get_environment("CHAOS_SEED")) if OS.get_environment("CHAOS_SEED") != "" else 4242
	Game.profile.settings["seen_help"] = true

func _buttons(n: Node, out: Array) -> void:
	if n is BaseButton and n.is_visible_in_tree() and not n.disabled:
		out.append(n)
	for c in n.get_children():
		_buttons(c, out)

func _label(b: Node) -> String:
	return String(b.title) if b is Tile else String(b.text)

func _process(_dt: float) -> void:
	if main == null or main.screen == null or main.current_name == "splash":
		return
	# soft-lock watchdog: the UI must never stay "busy" (transition running) for long
	if main._busy:
		if busy_since < 0:
			busy_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - busy_since > 8000:
			soft_locks += 1
			violations.append("soft-lock: _busy for 8s on %s" % main.current_name)
			busy_since = -1
			main._busy = false
		return
	busy_since = -1
	actions += 1
	screens[main.current_name] = int(screens.get(main.current_name, 0)) + 1
	if actions > limit:
		_report()
		return
	var r := rng.randf()
	var btns: Array = []
	var top: Node = main.screen
	if main.current_name == "match" and main.screen.get("overlay") != null and is_instance_valid(main.screen.overlay):
		top = main.screen.overlay
	_buttons(top, btns)
	if get_viewport().get_visible_rect().size.x <= 721.0:       # only meaningful at the 720 px reference width
		for tb in btns:
			var sz: Vector2 = tb.size
			if sz.y > 4.0 and sz.y < 82.0:
				small["%s | %s" % [main.current_name, _label(tb).replace("\n", " ")]] = Vector2i(int(sz.x), int(sz.y))
	if r < 0.64 and not btns.is_empty():
		var b: BaseButton = btns[rng.randi() % btns.size()]
		seen[_label(b)] = int(seen.get(_label(b), 0)) + 1
		b.pressed.emit()
		if rng.randf() < 0.12 and is_instance_valid(b):
			b.pressed.emit()          # double tap in the same frame
	elif r < 0.74:
		if main.current_name == "menu" and Game.stack_empty():
			main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)   # first press only shows the toast
			main._last_back_ms = -10000                           # never let the bot reach the real exit
		else:
			main._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	elif r < 0.80:
		main._notification(NOTIFICATION_APPLICATION_PAUSED)
		main._notification(NOTIFICATION_APPLICATION_RESUMED)
	elif r < 0.84:
		get_window().size = SIZES[rng.randi() % SIZES.size()]
	elif r < 0.87 and Game.cm != null:
		# simulated process kill + cold start resume: reload the checkpoint and compare
		var before := var_to_bytes(Game.cm.s)
		if Game.save_match():
			var d := SaveStore.read("match")
			if d.is_empty() or not d.has("m") or var_to_bytes(d.m) != before:
				violations.append("checkpoint reload differs from live state on %s" % main.current_name)
			else:
				var rebuilt := CricketMatch.from_save(d.m)
				if rebuilt.s.cur != Game.cm.s.cur or rebuilt.is_over() != Game.cm.is_over():
					violations.append("rebuilt match disagrees with live match on %s" % main.current_name)
	if actions % 25 == 0:
		_check_state()

func _check_state() -> void:
	var m: CricketMatch = Game.cm
	if m == null or m.s.cur < 0:
		return
	var inn: Dictionary = m.cur()
	if inn.balls > inn.rules.overs * Rules.bpo(inn.rules) or inn.wkts > inn.rules.max_wickets or inn.runs < 0:
		violations.append("bad innings totals %d/%d in %d balls" % [inn.runs, inn.wkts, inn.balls])
	if not inn.done and inn.striker == inn.non:
		violations.append("striker == non-striker")
	var outs := 0
	for i in 11:
		if inn.bc[i].state == "out":
			outs += 1
	if outs != inn.wkts:
		violations.append("out count %d != wkts %d" % [outs, inn.wkts])

func _report() -> void:
	print("CHAOS actions=%d screens=%s soft_locks=%d violations=%d" % [actions, screens, soft_locks, violations.size()])
	var top: Array = seen.keys()
	top.sort_custom(func(a, b): return seen[a] > seen[b])
	print("CHAOS distinct buttons pressed: %d" % top.size())
	print("CHAOS small touch targets (<82 px tall at 720 wide): %d" % small.size())
	for k in small:
		print("CHAOS   small: %s  %s" % [k, small[k]])
	for v in violations.slice(0, 10):
		print("CHAOS VIOLATION ", v)
	get_tree().quit(1 if violations.size() > 0 else 0)
