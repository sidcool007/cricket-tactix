class_name ResumeBot
extends Node
## Developer-only (`--drive=resume`): launched after the app was killed mid-match. Proves the real app offers the interrupted match, restores
## it from disk, and reports checksums of what was on disk and what the match screen restored. Prints RESUME lines, then quits.

var main: Control
var _stage := 0
var _t0 := 0

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	Game.profile.settings["seen_help"] = true

func _process(_dt: float) -> void:
	if main == null or main.screen == null:
		return
	if Time.get_ticks_msec() - _t0 > 60000:
		print("RESUME FAIL timeout stage=%d screen=%s" % [_stage, main.current_name])
		get_tree().quit(2)
		return
	if _stage == 0 and main.current_name == "menu" and not main._busy:
		var disk := SaveStore.read("match")
		if disk.is_empty():
			print("RESUME NONE no resumable match on disk")
			get_tree().quit(1)
			return
		print("RESUME DISK phase=%s ball=%d sha=%s" % [disk.m.phase, int(disk.m.ball_counter), SaveStore.digest(disk.m)])
		var btn := _find(main.screen, "CONTINUE MATCH")
		if btn == null:
			print("RESUME FAIL the menu does not offer CONTINUE MATCH")
			get_tree().quit(3)
			return
		_stage = 1
		btn.pressed.emit()
	elif _stage == 1 and main.current_name == "match" and not main._busy and Game.cm != null:
		_stage = 2
		get_tree().create_timer(0.8).timeout.connect(func():
			print("RESUME RESTORED phase=%s ball=%d sha=%s screen=%s" % [Game.cm.s.phase, int(Game.cm.s.ball_counter), SaveStore.digest(Game.cm.s), main.current_name])
			var diffs: Array = []
			_diff("", SaveStore.read("match").m, Game.cm.s, diffs)
			for d in diffs.slice(0, 40):
				print("RESUME DIFF " + d)
			get_tree().quit(0))

func _find(n: Node, text: String) -> BaseButton:
	if n is BaseButton and n.is_visible_in_tree() and String(n.get("text")) == text:
		return n
	for c in n.get_children():
		var r := _find(c, text)
		if r != null:
			return r
	return null

func _diff(path: String, a: Variant, b: Variant, out: Array) -> void:
	if typeof(a) != typeof(b):
		out.append("%s type %s -> %s" % [path, type_string(typeof(a)), type_string(typeof(b))])
	elif typeof(a) == TYPE_DICTIONARY:
		for k in a:
			if not b.has(k):
				out.append("%s/%s removed" % [path, str(k)])
			else:
				_diff(path + "/" + str(k), a[k], b[k], out)
		for k in b:
			if not a.has(k):
				out.append("%s/%s added = %s" % [path, str(k), str(b[k]).left(40)])
	elif typeof(a) == TYPE_ARRAY:
		if a.size() != b.size():
			out.append("%s size %d -> %d" % [path, a.size(), b.size()])
		else:
			for i in a.size():
				_diff(path + "[" + str(i) + "]", a[i], b[i], out)
	elif a != b:
		out.append("%s %s -> %s" % [path, str(a).left(40), str(b).left(40)])
