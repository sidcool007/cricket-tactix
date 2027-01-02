extends Control
## Root: owns the active screen, transitions, toasts, safe-area handling and Android lifecycle.

var current_name := ""
var current_args: Dictionary = {}
var holder: MarginContainer
var backdrop: Floodlit
var screen: Control = null
var _toast_box: VBoxContainer
var _busy := false
var autotest := false   # CI only: user://autotest (created via run-as on a debuggable build) makes the app drive itself

func _ready() -> void:
	theme = Tok.make_theme()
	Game.main = self
	var bg := ColorRect.new()
	bg.color = Tok.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var bd := Floodlit.new()
	backdrop = bd
	bd.scene = "soft"
	bd.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bd)
	holder = MarginContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_TOP_WIDE)   # full width, so long messages wrap instead of running off the screen
	_toast_box.offset_left = 36
	_toast_box.offset_right = -36
	_toast_box.offset_top = 196                              # below the scoreboard, over the field
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.z_index = 100
	add_child(_toast_box)
	Game.toast.connect(_toast)
	get_tree().root.size_changed.connect(_apply_safe_area)
	get_tree().set_auto_accept_quit(false)
	_apply_safe_area()
	var dev := _dev_args()
	if FileAccess.file_exists("user://autotest"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://autotest"))
		autotest = true
		dev = {"drive": "1", "matches": "1", "scale": "6"}
	elif FileAccess.file_exists("user://autotest2"):
		var want := FileAccess.get_file_as_string("user://autotest2").to_int()
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://autotest2"))
		if Game.profile.stats.matches >= maxi(want, 1):
			print("AUTOTEST phase2 PASS matches=", Game.profile.stats.matches)
		else:
			print("AUTOTEST FAIL phase2: career has ", Game.profile.stats.matches, " matches, expected ", want)
	if dev.has("pacing"):
		Sfx.ready_flag = true
		PacingProbe.run(self, int(dev.pacing))
	elif dev.has("shot"):
		_dev_shot(dev)
	else:
		show_screen("splash" if dev.has("drive") else "studio")
		if dev.has("drive"):
			Game.set_setting("anim", int(dev.get("anim", "0")))
			Engine.time_scale = float(dev.get("scale", "4"))
			if String(dev.drive) == "resume":
				var rb := ResumeBot.new()
				rb.main = self
				add_child(rb)
				return
			if String(dev.drive) == "chaos":
				var chaos := ChaosBot.new()
				chaos.main = self
				chaos.limit = int(dev.get("matches", "3000"))
				add_child(chaos)
				return
			var bot := DriveBot.new()
			bot.main = self
			bot.target_matches = int(dev.get("matches", "1"))
			bot.shots_dir = String(dev.get("shots", ""))
			if dev.has("assist"):
				Game.profile.settings["assist"] = String(dev.assist) == "1"
			bot.play_style = String(dev.get("style", "random"))
			if dev.has("format") and Rules.FORMATS.has(String(dev.format)):        # drive a match of another format (T5, T10, T20, H100, ODI, TEST)
				Game.profile.settings["format"] = String(dev.format)
				Game.profile.settings["overs"] = int(Rules.make(String(dev.format)).overs)
				bot.fmt = String(dev.format)
			bot.mode = String(dev.drive) if String(dev.drive) in ["cup", "challenges", "daily"] else "quick"
			add_child(bot)

func _dev_args() -> Dictionary:
	## Developer-only screenshot hook: godot -- --shot=menu --out=/path.png --wait=1.0 --args='{"k":1}'
	var d := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			d[kv[0]] = kv[1]
	return d

func _dev_shot(dev: Dictionary) -> void:
	Sfx.ready_flag = true
	var args: Dictionary = JSON.parse_string(dev.get("args", "{}"))
	if dev.has("devsetup"):
		DevSetup.run(dev.devsetup, args)
		if not DevSetup.summary.is_empty():
			args = DevSetup.summary
	Game.go(dev.shot, args, false)
	await get_tree().create_timer(float(dev.get("wait", "1.0"))).timeout
	if dev.has("after"):
		await DevSetup.after(dev.after, self)
	# settle before judging the layout: a slow (software-rendered) machine can still be fading the screen in or sizing labels after a fixed wait
	var guard := 0
	while _busy and guard < 600:
		guard += 1
		await get_tree().process_frame
	for _i in 6:
		await get_tree().process_frame
	if dev.has("audit"):
		print("DRAWCALLS %s %d" % [dev.audit, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
		LayoutAudit.run(self, String(dev.audit))
	get_viewport().get_texture().get_image().save_png(dev.out)
	print("saved ", dev.out)
	get_tree().quit()

const MIN_TOP := 40.0
const MIN_BOTTOM := 56.0

func _apply_safe_area() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var vp := get_viewport().get_visible_rect().size
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if safe.size.x > 0 and win.x > 0 and (safe.size.x < win.x or safe.size.y < win.y):
		var k := vp.x / float(win.x)
		l = safe.position.x * k
		t = safe.position.y * k
		r = (win.x - safe.end.x) * k
		b = (win.y - safe.end.y) * k
	# Guaranteed breathing room for status bar, gesture bar and 3-button/collapsible navigation, even when the OS reports no safe area.
	t = maxf(t, MIN_TOP)
	b = maxf(b, MIN_BOTTOM)
	for side in [["margin_left", l], ["margin_top", t], ["margin_right", r], ["margin_bottom", b]]:
		holder.add_theme_constant_override(side[0], int(maxf(side[1], 0.0)))

func show_screen(name: String, args: Dictionary = {}) -> void:
	if _busy:
		return
	_busy = true
	current_name = name
	current_args = args
	backdrop.visible = name != "studio"      # the studio card paints its own full-screen background
	if screen != null:
		var old := screen
		var tw := create_tween()
		tw.tween_property(old, "modulate:a", 0.0, 0.12)
		await tw.finished
		old.queue_free()
	var s: Control = load(Game.SCREENS[name]).new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.modulate.a = 0.0
	holder.add_child(s)
	screen = s
	if s.has_method("setup"):
		s.setup(args)
	var tw2 := create_tween()
	tw2.tween_property(s, "modulate:a", 1.0, 0.18)
	_busy = false

func _toast(text: String, kind: String) -> void:
	var p := PanelContainer.new()
	var col := Tok.GOLD if kind == "gold" else (Tok.DANGER if kind == "error" else (Tok.SUCCESS if kind == "good" else Tok.TEXT_2))
	p.add_theme_stylebox_override("panel", Tok.box(Tok.ELEVATED, 10, col, 2, 8, 12))
	var l := UI.label(text, 22, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(480, 0)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.add_child(p)
	p.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

var _last_back_ms := -10000

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if screen and screen.has_method("on_back"):
				screen.on_back()
			elif current_name == "menu" and Game.stack_empty():
				# Android convention: Back on the home screen exits, after a second press so it is never an accident.
				var now := Time.get_ticks_msec()
				if now - _last_back_ms < 2000:
					print("APP_EXIT back_twice_on_menu")      # logged so CI can tell a deliberate exit from a crash
					get_tree().quit()
				else:
					_last_back_ms = now
					Game.notify("Press back again to exit")
			else:
				Game.back()
		NOTIFICATION_WM_CLOSE_REQUEST:
			if Game.cm and not Game.cm.is_over():
				Game.save_match()
			print("APP_EXIT close_request")
			get_tree().quit()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if Game.cm and not Game.cm.is_over() and current_name == "match":
				Game.save_match()
				if screen and screen.has_method("on_app_pause"):
					screen.on_app_pause()
