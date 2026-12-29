class_name DriveBot
extends Node
## Developer-only UI driver: presses real buttons the way a player would, to prove a full match can be played through the UI.
## Enabled with `--drive=<mode>`; has no effect in normal builds.

## Generous on purpose: the CI emulator renders in software and varies a lot between runners. The check is about completing without
## a crash or soft-lock; the elapsed ms is logged so a real slowdown stays visible.
const TIMEOUT_MS := 540000

var main: Control
var mode := "quick"
var presses := 0
var log_lines: Array = []
var t0 := 0
var rng := RandomNumberGenerator.new()
var target_matches := 1
var done_matches := 0
var seen := {}
var fmt := "T20"            # --format=: the format of the match the bot plays

func _ready() -> void:
	rng.seed = 7
	Game.profile.settings["seen_help"] = true
	if mode == "cup":
		Game.profile.tournament = {}
	t0 = Time.get_ticks_msec()

func _visible_buttons(n: Node, out: Array) -> void:
	if n is BaseButton and n.is_visible_in_tree() and not n.disabled:
		out.append(n)
	for c in n.get_children():
		_visible_buttons(c, out)

func _label(b: Node) -> String:
	if b.get("title") != null:        # Tile and MenuCard carry a title, buttons a text
		return String(b.get("title"))
	if b.get("text") != null:
		return String(b.get("text"))
	return ""

var first_decision_presses := -1
var _in_result := false
var shots_dir := ""          # --shots=<dir>: save what a player sees at every decision point (playtest mode, developer only)
var shot_n := 0
var play_style := "random"   # --style=player: choose batting intents from the on-screen odds the way a person would

func _shot(tag: String) -> void:
	if shots_dir == "":
		return
	shot_n += 1
	var img := main.get_viewport().get_texture().get_image()
	img.save_png("%s/%03d_%s.png" % [shots_dir, shot_n, tag])
	var btns: Array = []
	_visible_buttons(main.screen, btns)
	var labs: Array = []
	for b in btns:
		labs.append(_label(b))
	print("PLAYTEST %03d %s screen=%s buttons=%s" % [shot_n, tag, main.current_name, str(labs)])

func _player_intent(cm: CricketMatch) -> String:
	## Chasing: value runs; defending or early: avoid wickets. Uses only the odds panel data.
	var odds := cm.intent_odds()
	if odds.is_empty():
		return ""
	var inn := cm.cur()
	var need := 0.0
	if cm.s.cur == 1:
		var left: int = int(inn.rules.overs) * Rules.bpo(inn.rules) - int(inn.balls)
		need = float(int(cm.s.inn[0].runs) + 1 - int(inn.runs)) / maxf(float(left), 1.0)
	var wk_cost := 7.0 + 4.0 * float(10 - int(inn.wkts)) / 10.0
	if need > 1.6:
		wk_cost = 3.0
	var best := ""
	var bv := -999.0
	for k in odds:
		var o: Dictionary = odds[k]
		var v: float = float(o.rpb) - wk_cost * float(o.W) - (0.9 if need > 0 and need < 1.0 else 0.0) * float(o.dot)
		if v > bv:
			bv = v
			best = str(k)
	return best

func _press(b: BaseButton) -> void:
	presses += 1
	seen[_label(b)] = seen.get(_label(b), 0) + 1
	if first_decision_presses < 0 and _label(b) in ["1", "2", "3", "4", "6", "BOWL"] and main.current_name == "match":
		first_decision_presses = presses
		print("DRIVE FIRST_DECISION taps=%d ms=%d" % [presses, Time.get_ticks_msec() - t0])
	if shots_dir != "" and main.current_name == "match" and _label(b) in ["1", "2", "3", "4", "6", "PLAY BALL", "BOWL", "HEADS", "BAT FIRST", "START OVER", "START INNINGS 2"]:
		if _label(b) in ["PLAY BALL", "HEADS", "BAT FIRST", "START INNINGS 2"] or presses % 9 == 0:
			_shot("press_" + _label(b).replace(" ", "_"))
	b.pressed.emit()

var perf_process: Array = []     # seconds of script/process time per frame (CPU side, excludes GPU) while the UI is being played
var perf_draws: Array = []       # draw calls per frame

func _process(_dt: float) -> void:
	if main == null or main.screen == null:
		return
	if presses > 0:
		perf_process.append(Performance.get_monitor(Performance.TIME_PROCESS))
		perf_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if Time.get_ticks_msec() - t0 > TIMEOUT_MS:
		print("DRIVE TIMEOUT presses=", presses, " screen=", main.current_name)
		get_tree().quit(2)
		return
	if main._busy:
		return
	var sc: Control = main.screen
	var name: String = main.current_name
	match name:
		"splash":
			return
		"menu":
			if done_matches >= target_matches:
				_finish()
				return
			if mode == "cup":
				Game.go("tournament")
			elif mode == "challenges":
				Game.go("challenges")
			elif mode == "daily":
				var mb: Array = []
				_visible_buttons(sc, mb)
				for b in mb:
					if _label(b) == "GO":          # the real GO button on the daily-challenge row
						_press(b)
						return
			else:
				Game.go("setup", {"mode": "quick"})
		"challenges":
			var cb: Array = []
			_visible_buttons(sc, cb)
			var plays: Array = []
			for b in cb:
				if _label(b) in ["PLAY", "REPLAY"]:
					plays.append(b)
			if not plays.is_empty():
				_press(plays[mini(done_matches, plays.size() - 1)])
		"tournament":
			var tb: Array = []
			_visible_buttons(sc, tb)
			var tstage: String = String(Game.profile.tournament.get("stage", ""))
			if tstage == "done" or done_matches >= target_matches:
				print("DRIVE CUP stage=", tstage, " user_matches=", done_matches)
				_finish()
				return
			for want in ["START THE CUP", "PLAY MATCH"]:
				for b in tb:
					if _label(b) == want:
						_press(b)
						return
		"setup":
			if mode == "cup" and sc.has_method("setup") and sc.get("mode") == "tournament":
				pass
			var btns: Array = []
			_visible_buttons(sc, btns)
			for b in btns:
				if _label(b) in ["START MATCH", "PLAY MATCH"] and sc.step == 2:
					_press(b)
					return
			for b in btns:
				if _label(b) == "NEXT":
					_press(b)
					return
		"match":
			var btns: Array = []
			var top: Node = sc.overlay if (sc.overlay != null and is_instance_valid(sc.overlay)) else sc
			_visible_buttons(top, btns)
			if btns.is_empty():
				return
			var pri := ["HEADS", "BAT FIRST", "PLAY BALL", "START OVER", "START INNINGS 2", "START INNINGS 3", "START INNINGS 4", "BAT AGAIN", "START SUPER OVER", "BOWL"]
			if fmt == "TEST" and not sc.busy and rng.randf() < 0.35:
				pri.append("SIM OVER")          # a Test is thousands of balls: the bot uses the same shortcut a person would
			for p in pri:
				for b in btns:
					if _label(b) == p:
						_press(b)
						return
			if sc.overlay != null and is_instance_valid(sc.overlay):
				# unknown overlay: try to close or continue
				for b in btns:
					if _label(b).begins_with("START") or _label(b) in ["RESUME", "CLOSE"]:
						_press(b)
						return
				return
			if sc.busy:
				return
			# batting intents
			var intents: Array = []
			for b in btns:
				if b is Tile and _label(b) in ["1", "2", "3", "4", "6"]:
					intents.append(b)
			if not intents.is_empty():
				if play_style == "player" and Game.cm != null:
					var want := _player_intent(Game.cm)
					for b in intents:
						if _label(b) == want:
							_press(b)
							return
				_press(intents[rng.randi() % intents.size()])
				return
			# random delivery tile occasionally
			var dls: Array = []
			for b in btns:
				if b is Tile:
					dls.append(b)
			if play_style == "player" and not dls.is_empty() and Game.cm != null:
				# a person picks the delivery with the best wicket chance for the runs it costs, as the tiles show it
				var best_t := ""
				var best_v := -999.0
				for o in Game.cm.delivery_odds("stumps", "none"):
					if o.ok:
						var v: float = 9.0 * float(o.W) - float(o.rpb)
						if v > best_v:
							best_v = v
							best_t = String(Pl.DELIVERY_LABEL[o.type])
				for b in dls:
					if _label(b) == best_t and rng.randf() < 0.85:
						_press(b)
						return
			if not dls.is_empty() and rng.randf() < 0.7:
				_press(dls[rng.randi() % dls.size()])
				return
		"result":
			if Game.cm == null or _in_result:
				return
			_in_result = true
			done_matches += 1
			# idempotence: counting the same finished match a second time must change nothing
			var snap := var_to_bytes([Game.profile.stats, Game.profile.history, Game.profile.ach, Game.profile.tournament, Game.profile.daily, Game.profile.stars])
			Game.complete_match()
			var snap2 := var_to_bytes([Game.profile.stats, Game.profile.history, Game.profile.ach, Game.profile.tournament, Game.profile.daily, Game.profile.stars])
			print("DRIVE IDEMPOTENT ", "ok" if snap == snap2 else "FAILED: second complete_match changed the profile")
			print("DRIVE MATCH DONE  presses=", presses, "  result=", Game.cm.s.result.get("text", "?"), "  ms=", Time.get_ticks_msec() - t0)
			print("DRIVE MEM objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				" orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), " static_mb=", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1))
			if OS.get_environment("ORPHANS") != "":
				Node.print_orphan_nodes()
			if shots_dir != "":
				await get_tree().create_timer(1.2).timeout
				_shot("result")
				for tab in ["SCORECARD", "ANALYSIS"]:
					var rb: Array = []
					_visible_buttons(main.screen, rb)
					for b in rb:
						if _label(b) == tab:
							b.pressed.emit()
					await get_tree().create_timer(0.8).timeout
					_shot("result_" + tab.to_lower())
			Game.cm = null
			_in_result = false
			Game.go("tournament" if mode == "cup" else "menu", {}, false)

func _pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[mini(int(q * b.size()), b.size() - 1)])

func _finish() -> void:
	print("DRIVE PERF frames=%d process_ms p50=%.2f p95=%.2f p99=%.2f max=%.2f | draw_calls p50=%d p95=%d max=%d (CPU-side only: software renderer, no GPU/device number)" % [
		perf_process.size(), _pct(perf_process, 0.5) * 1000.0, _pct(perf_process, 0.95) * 1000.0, _pct(perf_process, 0.99) * 1000.0, _pct(perf_process, 1.0) * 1000.0,
		int(_pct(perf_draws, 0.5)), int(_pct(perf_draws, 0.95)), int(_pct(perf_draws, 1.0))])
	print("DRIVE OK presses=", presses, " matches=", done_matches, " seen=", seen)
	print("DRIVE STATE stars=", Game.profile.stars, " daily=", Game.profile.daily, " matches_career=", Game.profile.stats.matches)
	if main.autotest:
		# CI emulator run: leave a marker so the next launch can verify the result survived a process restart.
		var f := FileAccess.open("user://autotest2", FileAccess.WRITE)
		if f:
			f.store_string(str(Game.profile.stats.matches))
		print("AUTOTEST phase1 PASS presses=", presses, " ms=", Time.get_ticks_msec() - t0)
	get_tree().quit(0)
