## Main screen: mission select -> plan -> watch execution -> debrief. All state changes go through Planner/Executor.
extends Control

const Mission = preload("res://src/sim/mission.gd")
const Planner = preload("res://src/app/planner.gd")
const Preview = preload("res://src/app/preview.gd")
const Board = preload("res://src/ui/board.gd")

const MISSIONS := ["m1_gallery", "m2_back_office", "m3_vault", "m4_loading_dock"]
const PREVIEW_MAX := 60

enum Mode { PLAN, RUN, RESULT }

var mission
var planner
var board
var mode := Mode.PLAN
var result: Dictionary = {}
var run_tick := 0.0
var speed := 2.0
var paused := false

var mission_pick: OptionButton
var briefing: RichTextLabel
var tick_slider: HSlider
var tick_label: Label
var plan_list: ItemList
var message: Label
var detail: RichTextLabel
var plan_box: Control
var run_box: Control
var cam_pick: OptionButton
var pending_throw := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	board = Board.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size = Vector2(640, 400)
	board.cell_clicked.connect(_on_cell_clicked)
	root.add_child(board)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(400, 0)
	side.add_theme_constant_override("separation", 6)
	root.add_child(side)

	mission_pick = OptionButton.new()
	for id in MISSIONS:
		mission_pick.add_item(id)
	mission_pick.item_selected.connect(func(i): load_mission(MISSIONS[i]))
	side.add_child(mission_pick)
	briefing = RichTextLabel.new()
	briefing.fit_content = true
	briefing.bbcode_enabled = true
	side.add_child(briefing)

	plan_box = VBoxContainer.new()
	side.add_child(plan_box)
	var scrub := HBoxContainer.new()
	plan_box.add_child(scrub)
	scrub.add_child(_label("Study patrols, tick"))
	tick_slider = HSlider.new()
	tick_slider.min_value = 0
	tick_slider.max_value = PREVIEW_MAX
	tick_slider.step = 1
	tick_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tick_slider.value_changed.connect(func(_v): _refresh_preview())
	scrub.add_child(tick_slider)
	tick_label = _label("0")
	scrub.add_child(tick_label)
	plan_box.add_child(_label("Tap the map to add a move. Actions:"))
	var row1 := HBoxContainer.new()
	plan_box.add_child(row1)
	row1.add_child(_btn("Wait 1", func(): _add({"type": "wait", "ticks": 1})))
	row1.add_child(_btn("Wait 3", func(): _add({"type": "wait", "ticks": 3})))
	row1.add_child(_btn("Take target", func(): _add({"type": "acquire"})))
	row1.add_child(_btn("Keycard", func(): _add({"type": "pickup"})))
	var row2 := HBoxContainer.new()
	plan_box.add_child(row2)
	cam_pick = OptionButton.new()
	row2.add_child(cam_pick)
	row2.add_child(_btn("Disable cam", _add_disable))
	row2.add_child(_btn("Throw noise", func(): pending_throw = true; message.text = "Tap a floor cell within throwing range to throw the noisemaker."))
	row2.add_child(_btn("Exit", func(): _add({"type": "exit"})))
	var row3 := HBoxContainer.new()
	plan_box.add_child(row3)
	row3.add_child(_btn("Undo", func(): planner.undo(); _refresh_plan()))
	row3.add_child(_btn("Clear", func(): planner.clear(); _refresh_plan()))
	var go := _btn("EXECUTE PLAN", _execute)
	go.name = "ExecuteButton"
	row3.add_child(go)
	plan_list = ItemList.new()
	plan_list.custom_minimum_size = Vector2(0, 150)
	plan_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plan_box.add_child(plan_list)

	run_box = HBoxContainer.new()
	side.add_child(run_box)
	run_box.add_child(_btn("Pause/Play", func(): paused = not paused))
	run_box.add_child(_btn("Step", _step_once))
	run_box.add_child(_btn("1x", func(): speed = 1.0))
	run_box.add_child(_btn("4x", func(): speed = 4.0))
	run_box.add_child(_btn("Replay", _execute))
	run_box.add_child(_btn("Edit plan", _edit_plan))

	message = _label("")
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(message)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size = Vector2(0, 160)
	side.add_child(detail)
	load_mission(MISSIONS[0])

func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l

func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(cb)
	return b

func load_mission(id: String) -> void:
	mission = Mission.load_file("res://missions/%s.json" % id)
	mission_pick.select(MISSIONS.find(id))
	planner = Planner.new(mission)
	board.set_mission(mission)
	board.threshold = mission.suspicion_threshold
	briefing.text = "[b]%s[/b]  (difficulty %d)\n%s\n[i]Goal: %s[/i]" % [mission.data["name"], mission.data["difficulty"], mission.data["briefing"], mission.data["learning_outcome"]]
	cam_pick.clear()
	for cd in mission.data.get("cameras", []):
		cam_pick.add_item(cd["id"])
	cam_pick.visible = cam_pick.item_count > 0
	_edit_plan()

func _edit_plan() -> void:
	mode = Mode.PLAN
	result = {}
	plan_box.visible = true
	run_box.visible = false
	detail.text = ""
	message.text = "Plan phase. Drag the slider to study guard patrols and camera sweeps."
	tick_slider.value = 0
	_refresh_plan()

func _add(a: Dictionary) -> void:
	if mode != Mode.PLAN:
		return
	var err: String = planner.try_append(a)
	message.text = err if err != "" else ""
	_refresh_plan()

func _add_disable() -> void:
	if cam_pick.item_count > 0:
		_add({"type": "disable", "camera": cam_pick.get_item_text(cam_pick.selected)})

func _on_cell_clicked(cell: Vector2i) -> void:
	if mode == Mode.PLAN:
		var kind := "throw" if pending_throw else "move_to"
		pending_throw = false
		_add({"type": kind, "cell": [cell.x, cell.y]})

func _refresh_plan() -> void:
	plan_list.clear()
	for i in planner.actions.size():
		plan_list.add_item("%d. %s" % [i + 1, Planner.describe(planner.actions[i])])
	var cells: Array = [mission.grid.entry]
	for a in planner.actions:
		if a["type"] == "move_to":
			cells.append(Vector2i(a["cell"][0], a["cell"][1]))
	board.plan_cells = cells
	board.show_player = true
	_refresh_preview()
	var hint: String = planner.completion_hint()
	if message.text == "" and hint != "":
		message.text = "To finish: " + hint
	elif message.text == "" and hint == "":
		message.text = "Plan is complete. Press EXECUTE PLAN."

func _refresh_preview() -> void:
	if mode != Mode.PLAN:
		return
	var t := int(tick_slider.value)
	tick_label.text = str(t)
	var snap: Dictionary = Preview.snapshot(mission, t)
	snap["player"] = planner.virtual_pos()
	board.view = snap
	board.queue_redraw()

func _execute() -> void:
	if not planner.is_complete():
		message.text = planner.completion_hint()
		return
	result = planner.run()
	if not result["valid"]:
		message.text = "\n".join(result["errors"])
		return
	mode = Mode.RUN
	plan_box.visible = false
	run_box.visible = true
	run_tick = 0.0
	paused = false
	detail.text = ""
	message.text = "Executing..."
	board.plan_cells = board.plan_cells
	_show_trace(0)

func _step_once() -> void:
	if mode == Mode.RUN:
		paused = true
		_advance_to(minf(run_tick + 1.0, float(result["trace"].size() - 1)))

func _process(delta: float) -> void:
	if mode == Mode.RUN and not paused:
		_advance_to(minf(run_tick + delta * speed * 4.0, float(result["trace"].size() - 1)))

func _advance_to(t: float) -> void:
	run_tick = minf(t, float(result["trace"].size() - 1))
	_show_trace(int(run_tick))
	if int(run_tick) >= result["trace"].size() - 1:
		_finish()

func _show_trace(i: int) -> void:
	var snap: Dictionary = result["trace"][i]
	board.view = snap
	board.show_player = true
	board.queue_redraw()

func _finish() -> void:
	mode = Mode.RESULT
	var d: Dictionary = result["debrief"]
	var ok: bool = result["outcome"] == "success"
	message.text = "MISSION SUCCESS" if ok else "MISSION FAILED"
	var t := "[b]%s[/b] in %d ticks\n" % ["Success" if ok else "Failure", result["ticks"]]
	for s in d["succeeded"]:
		t += "[color=#7CFC9A]+ %s[/color]\n" % s
	for f in d["failed"]:
		t += "[color=#ff6b6b]- %s[/color]\n" % f
	if d["first_mistake"] != "":
		t += "[b]First critical mistake:[/b] %s\n" % d["first_mistake"]
	if not d["timeline"].is_empty():
		t += "[b]Detection timeline:[/b]\n  " + "\n  ".join(d["timeline"]) + "\n"
	if d["suggestion"] != "":
		t += "[i]%s[/i]" % d["suggestion"]
	detail.text = t
