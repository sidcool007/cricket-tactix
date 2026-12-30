## Headless test runner. Run: godot --headless --path perfect-heist -s res://tests/run_tests.gd
extends SceneTree

const Mission = preload("res://src/sim/mission.gd")
const MapGrid = preload("res://src/sim/map_grid.gd")
const Pathfinding = preload("res://src/sim/pathfinding.gd")
const Vision = preload("res://src/sim/vision.gd")
const Guard = preload("res://src/sim/guard.gd")
const Plan = preload("res://src/sim/plan.gd")
const PlanValidator = preload("res://src/sim/plan_validator.gd")
const Executor = preload("res://src/sim/executor.gd")
const Simulation = preload("res://src/sim/simulation.gd")
const Solver = preload("res://src/sim/solver.gd")
const Planner = preload("res://src/app/planner.gd")
const Preview = preload("res://src/app/preview.gd")

var passed := 0
var failed := 0

func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("  FAIL: ", name)

func small_mission(rows: Array, guards: Array = [], rules: Dictionary = {}):
	return Mission.from_dict({"id": "t", "map": rows, "guards": guards, "rules": rules})

func _init() -> void:
	_run()

func _run() -> void:
	test_pathfinding()
	test_vision()
	test_guard_patrol()
	test_detection_and_suspicion()
	test_contact()
	test_validator()
	test_determinism_and_replay()
	test_guard_states()
	test_noisemaker()
	test_cameras_doors_keys()
	test_missions()
	await test_app_layer()
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)

func test_pathfinding() -> void:
	print("pathfinding")
	var g = MapGrid.from_rows(["#####", "#S..#", "#.#.#", "#..X#", "#####"])
	var p = Pathfinding.path(g, g.entry, g.exit_cell)
	check(p != null and p.size() == 4, "shortest path length 4")
	check(Pathfinding.path(g, g.entry, g.exit_cell) == p, "path is deterministic")
	check(Pathfinding.path(g, g.entry, Vector2i(2, 2)) == null, "wall target unreachable")
	check(Pathfinding.path(g, g.entry, g.entry) == [], "same cell -> empty path")
	var closed = MapGrid.from_rows(["#####", "#S#.#", "#####"])
	check(Pathfinding.path(closed, Vector2i(1, 1), Vector2i(3, 1)) == null, "disconnected -> null")

func test_vision() -> void:
	print("vision")
	var g = MapGrid.from_rows(["#########", "#.......#", "#...#...#", "#.......#", "#########"])
	var o := Vector2i(1, 2)
	var east := Vector2i(1, 0)
	check(Vision.can_see(g, o, east, 5, Vector2i(3, 2)), "sees straight ahead")
	check(not Vision.can_see(g, o, east, 5, Vector2i(5, 2)), "wall blocks sight")
	check(not Vision.can_see(g, o, east, 5, Vector2i(0, 2)) , "cannot see behind")
	check(not Vision.can_see(g, o, east, 2, Vector2i(4, 2)), "range limit")
	check(Vision.can_see(g, o, east, 5, Vector2i(3, 1)), "cone includes diagonal-ish")
	check(not Vision.can_see(g, Vector2i(2, 1), Vector2i(1, 0), 5, Vector2i(2, 3)), "side not visible")
	check(Vision.can_see(g, o, east, 5, o), "own cell visible")
	# symmetry of the 'blocked by wall' rule in both directions
	check(Vision.line_of_sight(g, Vector2i(1, 1), Vector2i(7, 1)), "clear row has LOS")
	check(not Vision.line_of_sight(g, Vector2i(3, 2), Vector2i(5, 2)), "LOS blocked through wall cell")
	var vis = Vision.visible_cells(g, o, east, 5)
	check(vis.has(Vector2i(2, 2)) and not vis.has(Vector2i(5, 2)), "visible_cells consistent with can_see")
	for c in vis:
		check(Vision.can_see(g, o, east, 5, c), "overlay cell %s agrees" % c)

func test_guard_patrol() -> void:
	print("guard patrol")
	var m = small_mission(["######", "#S...#", "#....#", "######"],
		[{"id": "g", "patrol": [[1, 1], [4, 1], [4, 2], [1, 2]], "vision_range": 3}])
	var gs = m.make_guards()
	var g = gs[0]
	check(g.cells.size() == 8, "loop has 8 cells")
	check(g.facing == Vector2i(1, 0), "initial facing along first segment")
	for i in 8:
		g.advance(m.grid)
	check(g.pos == Vector2i(1, 1), "returns to start after one loop")
	check(g.facing == Vector2i(0, -1), "facing = last move direction")

func test_detection_and_suspicion() -> void:
	print("detection")
	# Corridor; guard faces east at far left looking along the corridor.
	var m2 = small_mission(["###########", "#.......S.X", "###########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s2 = Simulation.new(m2)
	# Stationary guard (single-cell patrol) facing east (default). Player stands 7 cells away.
	s2.step({"type": "wait"})
	check(s2.guards[0].suspicion == 1, "suspicion +1 when seen far away")
	s2.step({"type": "wait"})
	check(s2.guards[0].suspicion == 2, "suspicion accumulates")
	check(not s2.done, "not detected below threshold")
	s2.step({"type": "wait"})
	check(s2.done and s2.outcome == "failure" and s2.cause["reason"] == "detected", "detected at threshold")
	check(s2.cause["tick"] == 2, "detection tick recorded (3rd step = tick 2)")
	check(s2.cause["dist"] == 7, "detection distance recorded")
	# Decay: step out of sight? use a walled pocket.
	var m3 = small_mission(["#########", "#.......#", "#.#####.#", "#S..#...#", "#########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s3 = Simulation.new(m3)
	check(s3.guards[0].facing == Vector2i(1, 0), "guard default facing east")
	s3.step({"type": "wait"})
	check(s3.guards[0].suspicion == 0, "player out of sight: no suspicion")
	# Close range doubles gain
	var m4 = small_mission(["#######", "#..S..#", "#######"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 5}], {"suspicion_threshold": 3, "close_range": 2})
	var s4 = Simulation.new(m4)
	s4.step({"type": "wait"})
	check(s4.guards[0].suspicion == 2, "close range gives +2")
	s4.step({"type": "move", "dir": Vector2i(1, 0)})
	check(s4.done and s4.cause["reason"] == "detected", "second step crosses threshold")
	# Suspicion decays by 1 per unseen tick: step behind a wall after being seen once.
	var m5 = small_mission(["#########", "#...#####", "###.#####", "###S#####", "#########"],
		[{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], {"suspicion_threshold": 3})
	var s5 = Simulation.new(m5)
	check(s5.guards[0].facing == Vector2i(1, 0), "guard faces east")
	s5.guards[0].suspicion = 2
	s5.step({"type": "wait"})
	check(s5.guards[0].suspicion == 1, "suspicion decays by 1 when unseen")
	s5.step({"type": "wait"}); s5.step({"type": "wait"})
	check(s5.guards[0].suspicion == 0, "suspicion floors at 0")
	# Detection on the exit tick still fails the mission (terminal check order).
	var m6 = small_mission(["#######", "#T.X..#", "#######"], [{"id": "g", "patrol": [[5, 1], [5, 1]], "vision_range": 9}], {"suspicion_threshold": 1})
	var s6 = Simulation.new(m6)
	s6.target_acquired = true
	s6.player = Vector2i(3, 1)
	s6.guards[0].facing = Vector2i(-1, 0)
	s6.step({"type": "exit"})
	check(s6.outcome == "failure" and s6.cause["reason"] == "detected", "seen on exit tick = failure, not success")

func test_contact() -> void:
	print("contact")
	var m = small_mission(["#####", "#S..#", "#####"],
		[{"id": "g", "patrol": [[3, 1], [2, 1]], "vision_range": 0}], {})
	var s = Simulation.new(m)
	s.step({"type": "move", "dir": Vector2i(1, 0)}) # player to (2,1); guard moves 3->2 -> same cell
	check(s.done and s.cause["reason"] == "contact", "guard stepping onto player = contact")
	var m2 = small_mission(["#####", "#S..#", "#####"],
		[{"id": "g", "patrol": [[2, 1], [2, 1]], "vision_range": 0}], {})
	var s2 = Simulation.new(m2)
	s2.step({"type": "move", "dir": Vector2i(1, 0)})
	check(s2.done and s2.cause["reason"] == "contact", "player walking into guard = contact")

func test_validator() -> void:
	print("validator")
	var m = Mission.load_file("res://missions/m1_gallery.json")
	var V = PlanValidator
	check(V.validate(m, Plan.from_array([])).size() == 1, "empty plan rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [0, 0]}, {"type": "exit"}])).is_empty(), "wall target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "acquire"}])).is_empty(), "acquire off target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [1, 7]}, {"type": "exit"}])).is_empty(), "exit before target rejected")
	check(not V.validate(m, Plan.from_array([{"type": "move_to", "cell": [11, 3]}, {"type": "acquire"}])).is_empty(), "no termination rejected")
	check(not V.validate(m, Plan.from_array([{"type": "wait", "ticks": 0}])).is_empty(), "wait 0 rejected")
	check(not V.validate(m, Plan.from_array([{"type": "dance"}])).is_empty(), "unknown action rejected")
	var errs := V.validate(m, Plan.from_array([{"type": "acquire"}]))
	check(errs[0].contains("standing on the target"), "error explains why")
	var r := Executor.run(m, Plan.from_array([]))
	check(r["valid"] == false and r["outcome"] == "invalid", "executor refuses invalid plan")

func test_determinism_and_replay() -> void:
	print("determinism / replay")
	var m = Mission.load_file("res://missions/m1_gallery.json")
	var plan = Plan.from_array(m.data["reference_solutions"][0]["actions"])
	var a := Executor.run(m, plan)
	var b := Executor.run(m, plan)
	check(JSON.stringify(a["events"]) == JSON.stringify(b["events"]), "identical events across runs")
	check(str(a["trace"]) == str(b["trace"]), "identical trace across runs")
	check(a["trace"].size() == a["ticks"] + 1, "trace has initial + one snapshot per tick")
	check(a["trace"][0]["player"] == m.grid.entry, "trace starts at entry")
	check(a["trace"][a["trace"].size() - 1]["player"] == m.grid.exit_cell, "trace ends at exit")
	# clone equivalence
	var s = Simulation.new(m)
	s.step({"type": "wait"})
	var c = s.clone()
	s.step({"type": "wait"}); c.step({"type": "wait"})
	check(s.state_key() == c.state_key() and str(s.trace) == str(c.trace), "clone evolves identically")

func test_missions() -> void:
	for id in ["m1_gallery", "m2_back_office", "m3_vault", "m4_loading_dock"]:
		print("mission ", id)
		var m = Mission.load_file("res://missions/%s.json" % id)
		var g = m.grid
		check(g.entry != Vector2i(-1, -1) and g.exit_cell != Vector2i(-1, -1) and g.target != Vector2i(-1, -1), id + ": entry/exit/target present")
		check(not m.data["reference_solutions"].is_empty(), id + ": has reference solutions")
		for ref in m.data["reference_solutions"]:
			var r := Executor.run(m, Plan.from_array(ref["actions"]))
			check(r["valid"] and r["outcome"] == "success", "%s: reference '%s' succeeds" % [id, ref["name"]])
			check(r.get("ticks", -1) == int(ref["ticks"]), "%s: reference '%s' tick count stable" % [id, ref["name"]])
		for bad in m.data["known_failures"]:
			var r := Executor.run(m, Plan.from_array(bad["actions"]))
			check(r["valid"] and r["outcome"] == "failure" and r["cause"]["reason"] == bad["expect_reason"], "%s: known failure '%s' fails as '%s'" % [id, bad["name"], bad["expect_reason"]])
			check(not r["debrief"]["failed"].is_empty() and r["debrief"]["first_mistake"] != "", "%s: debrief explains '%s'" % [id, bad["name"]])
		# Automated search: solvable, no reference slower than... and every declared alternative approach is solvable.
		var any = Solver.solve(m)
		check(any["solved"], id + ": solver finds a solution")
		var fastest := 9999
		for ref in m.data["reference_solutions"]:
			fastest = mini(fastest, int(ref["ticks"]))
		check(any["solved"] and any["ticks"] <= fastest, id + ": solver fastest <= every reference")
		for b in m.data.get("alt_bans", []):
			var cells: Array = []
			for c in b["cells"]:
				cells.append(Vector2i(int(c[0]), int(c[1])))
			var expect: bool = b.get("expect_solvable", true)
			check(Solver.solve(m.without_equipment() if b.get("no_equipment", false) else m, cells)["solved"] == expect, "%s: '%s' solvable == %s" % [id, b["name"], expect])
	var odd := Executor.run(Mission.load_file("res://missions/m1_gallery.json"), Plan.from_array([{"type": "move_to", "cell": [1, 1]}, {"type": "move_to", "cell": [1, 7]}, {"type": "exit"}]))
	check(odd["outcome"] == "invalid", "exit without target is invalid, not merely 'different'")

func test_cameras_doors_keys() -> void:
	print("cameras / doors / keys")
	# Camera rotation is deterministic: hold 2, facings E then W.
	var rows := ["#########", "#S......#", "#########"]
	var cam := {"id": "c", "pos": [0, 1], "facings": [[1, 0], [-1, 0]], "hold": 2, "range": 8, "panel": [3, 1]}
	var m = Mission.from_dict({"id": "t", "map": rows, "cameras": [cam], "rules": {"suspicion_threshold": 99, "close_range": 0}})
	var s = Simulation.new(m)
	var seq := []
	for i in 6:
		s.step({"type": "wait"})
		seq.append(s.cameras[0].facing.x)
	check(seq == [1, -1, -1, 1, 1, -1], "camera rotation sequence %s" % [seq])
	# Seen by camera facing east, not seen while it faces west (behind it nothing to see; cone excludes behind).
	var s2 = Simulation.new(m)
	s2.step({"type": "wait"})
	check(s2.cameras[0].suspicion == 1, "camera sees player in its cone")
	s2.step({"type": "wait"}); s2.step({"type": "wait"})
	check(s2.cameras[0].suspicion == 0 and not s2.cameras[0].sees_player, "camera facing away: suspicion decays")
	# Detection by camera is attributed to the camera.
	var m2 = Mission.from_dict({"id": "t", "map": rows, "cameras": [{"id": "c", "pos": [0, 1], "facings": [[1, 0]], "hold": 2, "range": 8}], "rules": {"suspicion_threshold": 3, "close_range": 0}})
	var s3 = Simulation.new(m2)
	for i in 3:
		s3.step({"type": "wait"})
	check(s3.done and s3.cause["reason"] == "detected" and s3.cause["kind"] == "camera" and s3.cause["guard"] == "c", "camera detection reported with kind=camera")
	# Disable from panel.
	var s4 = Simulation.new(m)
	s4.player = Vector2i(3, 1)
	s4.step({"type": "disable", "camera": "c"})
	check(s4.cameras[0].disabled and s4.cameras[0].suspicion == 0, "camera disabled at panel")
	for i in 5:
		s4.step({"type": "wait"})
	check(not s4.done and s4.cameras[0].suspicion == 0, "disabled camera never detects")
	var s5 = Simulation.new(m)
	s5.step({"type": "disable", "camera": "c"})
	check(s5.done and s5.cause["reason"] == "disable_off_panel", "disable off panel fails")
	# Locked door / keycard.
	var km = Mission.from_dict({"id": "k", "map": ["#######", "#SK.L.#", "#######"], "rules": {}})
	check(km.grid.is_walkable(Vector2i(4, 1), true) and not km.grid.is_walkable(Vector2i(4, 1), false), "locked door passable only with key")
	check(Pathfinding.path(km.grid, Vector2i(1, 1), Vector2i(5, 1), false) == null, "no path through locked door without key")
	check(Pathfinding.path(km.grid, Vector2i(1, 1), Vector2i(5, 1), true).size() == 4, "path through locked door with key")
	var s6 = Simulation.new(km)
	s6.step({"type": "move", "dir": Vector2i(1, 0)})
	s6.step({"type": "pickup"})
	check(s6.has_key and s6.events.any(func(e): return e["type"] == "key_acquired"), "pickup grants key and logs event")
	s6.step({"type": "move", "dir": Vector2i(1, 0)}); s6.step({"type": "move", "dir": Vector2i(1, 0)})
	check(not s6.done and s6.player == Vector2i(4, 1), "can step onto locked door with key")
	var s7 = Simulation.new(km)
	s7.step({"type": "pickup"})
	check(s7.done and s7.cause["reason"] == "pickup_off_key", "pickup off key fails")
	# Doors block sight.
	var dm = Mission.from_dict({"id": "d", "map": ["#######", "#.D..S#", "#######"], "guards": [{"id": "g", "patrol": [[1, 1], [1, 1]], "vision_range": 9}], "rules": {}})
	var sd = Simulation.new(dm)
	sd.step({"type": "wait"})
	check(sd.guards[0].suspicion == 0, "closed door blocks line of sight")
	# Validator for new actions.
	var vm = Mission.load_file("res://missions/m2_back_office.json")
	var V = PlanValidator
	check(not V.validate(vm, Plan.from_array([{"type": "move_to", "cell": [12, 3]}, {"type": "exit"}])).is_empty(), "locked door cell rejected without key")
	check(V.validate(vm, Plan.from_array([{"type": "pickup"}])).size() >= 1, "pickup off key rejected")
	check(V.validate(vm, Plan.from_array([{"type": "disable", "camera": "nope"}])).size() >= 1, "unknown camera rejected")
	var e := V.validate(vm, Plan.from_array([{"type": "disable", "camera": "c1"}]))
	check(e.size() >= 1 and e[0].contains("panel"), "disable-off-panel error mentions panel")
	var ok := V.validate(vm, Plan.from_array([{"type": "move_to", "cell": [7, 1]}, {"type": "pickup"}, {"type": "move_to", "cell": [16, 3]}, {"type": "acquire"}, {"type": "move_to", "cell": [1, 6]}, {"type": "exit"}]))
	check(ok.is_empty(), "key makes locked door reachable in validation: %s" % [ok])

func test_app_layer() -> void:
	print("planner / preview / UI smoke")
	var m = Mission.load_file("res://missions/m2_back_office.json")
	var pl = Planner.new(m)
	check(pl.try_move_to(Vector2i(0, 0)) != "", "planner rejects wall")
	check(pl.actions.is_empty(), "rejected action leaves plan unchanged")
	check(pl.try_move_to(Vector2i(12, 3)) != "", "planner rejects locked door without key")
	check(pl.try_append({"type": "acquire"}) != "", "planner rejects acquire off target")
	check(pl.try_move_to(Vector2i(7, 1)) == "" and pl.try_append({"type": "pickup"}) == "", "planner accepts legal move + pickup")
	check(pl.has_key() and pl.virtual_pos() == Vector2i(7, 1), "planner tracks key and virtual position")
	check(pl.try_move_to(Vector2i(16, 3)) == "", "locked door becomes passable after pickup in planner")
	check(not pl.is_complete() and pl.completion_hint() != "", "incomplete plan reports what is missing")
	pl.undo(); pl.undo(); pl.undo()
	check(pl.actions.is_empty(), "undo removes actions")
	# Preview must agree with the authoritative simulation (same guard/camera positions at every tick).
	var ref = m.data["reference_solutions"][0]
	var res := Executor.run(m, Plan.from_array(ref["actions"]))
	var agree := true
	for t in [0, 5, 13, 29, res["ticks"]]:
		var snap: Dictionary = Preview.snapshot(m, t)
		var tr: Dictionary = res["trace"][t]
		for i in snap["guards"].size():
			agree = agree and snap["guards"][i]["pos"] == tr["guards"][i]["pos"] and snap["guards"][i]["facing"] == tr["guards"][i]["facing"]
		agree = agree and snap["cameras"][0]["facing"] == tr["cameras"][0]["facing"]
	check(agree, "Preview agrees with simulation trace")
	# UI smoke test: build the real scene, plan, execute, finish.
	var main = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.load_mission("m3_vault")
	for a in main.mission.data["reference_solutions"][0]["actions"]:
		check(main.planner.try_append(a) == "", "UI planner accepts reference step")
	main._refresh_plan()
	main._execute()
	check(main.mode == main.Mode.RUN, "UI enters RUN mode")
	main._advance_to(100000.0)
	check(main.mode == main.Mode.RESULT and main.message.text == "MISSION SUCCESS", "UI reaches success result")
	main.load_mission("m1_gallery")
	for a in main.mission.data["known_failures"][0]["actions"]:
		main.planner.try_append(a)
	main._execute(); main._advance_to(100000.0)
	check(main.message.text == "MISSION FAILED" and main.detail.text.contains("First critical mistake"), "UI shows failure debrief")
	main.queue_free()

func test_guard_states() -> void:
	print("guard state machine")
	var rows := ["#########", "#.......#", "#####.###", "#####.###", "#####S###", "#########"]
	# Guard patrols (1,1)<->(3,1), facing east. Player starts in a side alcove at (5,4).
	var m = small_mission(rows, [{"id": "g", "patrol": [[1, 1], [3, 1]], "vision_range": 6}], {"suspicion_threshold": 3, "close_range": 0})
	var s = Simulation.new(m)
	var g = s.guards[0]
	# Walk up to the corridor (5,1): guard must freeze while it sees us.
	s.step({"type": "wait"}); s.step({"type": "wait"})   # time it so the guard is walking east when we step out
	for d in [Vector2i(0, -1), Vector2i(0, -1)]:
		s.step({"type": "move", "dir": d})
	s.step({"type": "move", "dir": Vector2i(0, -1)})   # now at (5,1), in the guard's corridor
	check(g.sees_player, "setup: guard sees the player in the corridor (freeze test is not vacuous)")
	if g.sees_player:
		var p1 = g.pos
		s.step({"type": "wait"})
		check(g.pos == p1 or s.done, "guard freezes in place while it sees the player")
		check(g.state_name(3) in ["SUSPICIOUS", "ALERT"], "state is SUSPICIOUS while seen")
	# Fresh scenario for investigation: build suspicion 2, then hide.
	var s2 = Simulation.new(m)
	var g2 = s2.guards[0]
	g2.suspicion = 2
	g2.sees_player = true
	g2.last_seen = Vector2i(5, 1)
	s2.step({"type": "wait"})   # player at (5,4): unseen -> suspicion 1, lost sight -> investigation starts
	check(g2.is_investigating(), "guard starts investigating after losing sight with suspicion left")
	check(g2.state_name(3) == "INVESTIGATE", "state is INVESTIGATE")
	check(s2.events.any(func(e): return e["type"] == "investigating" and e["target"] == Vector2i(5, 1)), "investigation event logged with target")
	var ticks := 0
	var visited_target := false
	while g2.is_investigating() and ticks < 40 and not s2.done:
		s2.step({"type": "wait"})
		visited_target = visited_target or g2.pos == Vector2i(5, 1)
		ticks += 1
	check(not s2.done, "player stayed hidden: no detection")
	check(visited_target, "guard walked to the last seen cell")
	check(ticks < 40 and not g2.is_investigating(), "investigation terminates")
	check(g2.pos == g2.cells[g2.idx], "guard is back on its patrol loop")
	check(g2.state_name(3) == "PATROL", "state returns to PATROL")
	# Determinism of the whole thing.
	var a = Simulation.new(m); var b = Simulation.new(m)
	for i in 30:
		a.step({"type": "wait"}); b.step({"type": "wait"})
	check(str(a.trace) == str(b.trace), "guard state machine is deterministic")
	# Preview (no player) never triggers detours.
	var snap: Dictionary = Preview.snapshot(m, 10)
	check(snap["guards"][0]["state"] == "PATROL", "preview guards just patrol")

func test_noisemaker() -> void:
	print("noisemaker")
	var m = Mission.load_file("res://missions/m4_loading_dock.json")
	var V = PlanValidator
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [18, 5]}])).is_empty(), "throw out of range rejected")
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [0, 0]}])).is_empty(), "throw at wall rejected")
	check(not V.validate(m, Plan.from_array([{"type": "throw", "cell": [9, 1]}, {"type": "throw", "cell": [9, 1]}])).is_empty(), "second throw rejected (stock of 1)")
	var s = Simulation.new(m)
	s.player = Vector2i(7, 3)
	s.step({"type": "throw", "cell": Vector2i(9, 1)})
	check(s.noise_left == 0 and s.events.any(func(e): return e["type"] == "noise" and e["lured"] == ["g1"]), "noise lures the guard and consumes the item")
	check(s.guards[0].is_investigating(), "lured guard investigates")
	var s2 = Simulation.new(m.without_equipment())
	s2.step({"type": "throw", "cell": Vector2i(2, 1)})
	check(s2.done and s2.cause["reason"] == "illegal_throw", "runtime refuses throw with no stock")
