extends SceneTree
## Dependency-free test runner.
##   godot --headless --path . --script res://tests/run_tests.gd
## Runs every test_*.gd in tests/ (methods named test_*). Exit code 1 on failure.

class T:
	var passed := 0
	var failed := 0
	var current := ""

	func ok(cond: bool, msg: String) -> void:
		if cond:
			passed += 1
		else:
			failed += 1
			print("  FAIL [%s] %s" % [current, msg])

	func eq(a, b, msg: String) -> void:
		ok(a == b, "%s (got %s, expected %s)" % [msg, str(a), str(b)])


func _init() -> void:
	var t := T.new()
	var dir := DirAccess.open("res://tests")
	var files: Array = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	var t0 := Time.get_ticks_msec()
	for f in files:
		var inst = load("res://tests/" + f).new()
		for m in inst.get_method_list():
			if m.name.begins_with("test_"):
				t.current = "%s::%s" % [f, m.name]
				print("RUN  " + t.current)
				inst.call(m.name, t)
	print("---- %d passed, %d failed (%.1fs)" % [t.passed, t.failed, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if t.failed > 0 else 0)
