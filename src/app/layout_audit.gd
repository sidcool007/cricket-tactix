class_name LayoutAudit
extends RefCounted
## Developer-only "virtual phone" checks run on the LIVE scene tree of a rendered screen (see tests/shot.sh, tests/all.sh).
## It answers the questions a person would answer by holding the phone: is the text cut off, is a button covered by
## something, are two buttons on top of each other, is the target big enough, is anything off the screen.
## Output lines: AUDIT <tag> ERROR|WARN <rule> <detail>, then AUDIT <tag> DONE controls=N errors=E warns=W.
## It never changes the scene and has no effect in normal builds (only called from the --shot developer hook).

const MIN_TARGET := 82.0       # canvas px at the 720 px reference width (48 dp)
const MIN_FONT := 20

static func run(main: Control, tag: String) -> int:
	var root: Control = main.screen
	if root == null:
		print("AUDIT %s ERROR no-screen nothing to audit" % tag)
		return 1
	var vp := main.get_viewport().get_visible_rect()
	var errors: Array = []
	var warns: Array = []
	var scope := _modal_root(root)
	var all: Array = []
	_collect(scope, all)
	var targets: Array = []
	for c in all:
		if c is BaseButton and c.is_visible_in_tree():
			targets.append(c)       # disabled controls still occupy space and can overlap or be clipped
	# 1. text that does not fit its box
	for c in all:
		if c is Label and c.visible and c.is_visible_in_tree() and String(c.text).strip_edges() != "":
			_check_label(c, errors, warns, scope)
		elif c is Button and c.is_visible_in_tree() and String(c.text).strip_edges() != "":
			_check_button_text(c, errors)
	# 2. target size, 3. off-screen, 4. reachability by touch
	for t in targets:
		var r := _clipped_rect(t, scope)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue          # fully clipped by a scroll area: reachable by scrolling, nothing to judge here
		var full: Rect2 = t.get_global_rect()
		if t.is_visible_in_tree() and (full.size.y < MIN_TARGET or full.size.x < MIN_TARGET) and not _is_tab_or_compact(t):
			errors.append("target-size %s is %dx%d px (minimum %d)" % [_name(t), int(full.size.x), int(full.size.y), int(MIN_TARGET)])
		if not _inside_scroll(t) and (full.position.x < vp.position.x - 2.0 or full.end.x > vp.end.x + 2.0 or full.position.y < vp.position.y - 2.0 or full.end.y > vp.end.y + 2.0):
			errors.append("off-screen %s rect=%s viewport=%s" % [_name(t), str(full), str(vp)])
		if not t.disabled and _outside_handlers(t) == 0:
			errors.append("dead-button %s is visible and enabled but nothing outside the button itself is connected to it" % _name(t))
		if not t.disabled:
			var p := r.get_center()
			var top := _topmost_at(scope, p)
			if top != null and top != t and not t.is_ancestor_of(top) and not top.is_ancestor_of(t):
				errors.append("covered %s is under %s at %s" % [_name(t), _name(top), str(p)])
	# 5. two targets on top of each other
	for i in targets.size():
		for j in range(i + 1, targets.size()):
			var a: Control = targets[i]
			var b: Control = targets[j]
			if not a.is_visible_in_tree() or not b.is_visible_in_tree() or a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var ia := _clipped_rect(a, scope).intersection(_clipped_rect(b, scope))
			if ia.size.x * ia.size.y > 16.0:
				errors.append("overlap %s and %s overlap by %dx%d px" % [_name(a), _name(b), int(ia.size.x), int(ia.size.y)])
	for e in errors:
		print("AUDIT %s ERROR %s" % [tag, e])
	for w in warns:
		print("AUDIT %s WARN %s" % [tag, w])
	print("AUDIT %s DONE controls=%d errors=%d warns=%d scope=%s" % [tag, targets.size(), errors.size(), warns.size(), scope.name])
	return errors.size()

# ------------------------------------------------------------------------------------------------ helpers
static func _name(c: Control) -> String:
	var t := ""
	if c is Button:
		t = String(c.text)
	elif c.get("title") != null:
		t = String(c.get("title"))
	elif c is Label:
		t = String(c.text)
	return "%s'%s'" % [c.get_class() if c.get_script() == null else String(c.get_script().get_global_name()), t.replace("\n", " ").left(28)]

static func _is_tab_or_compact(t: Control) -> bool:
	return false    # no exemptions: tabs, chips and icon buttons are all expected to meet the target size

static func _collect(n: Node, out: Array) -> void:
	if n is Control:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

static func _modal_root(screen: Control) -> Control:
	## If a modal layer is open (full-screen, stops mouse, contains buttons), audit only that layer: everything beneath it is
	## deliberately unreachable. Otherwise audit the whole screen.
	var kids := screen.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var k = kids[i]
		if not (k is Control) or not k.visible:
			continue
		var ov = screen.get("overlay")
		if ov != null and is_instance_valid(ov) and ov == k:
			return k
		if k.mouse_filter == Control.MOUSE_FILTER_STOP and k.get_global_rect().size.x >= screen.get_global_rect().size.x - 4.0 and k.get_global_rect().size.y >= screen.get_global_rect().size.y - 4.0:
			var has_btn := false
			var stack := [k]
			while not stack.is_empty() and not has_btn:
				var n: Node = stack.pop_back()
				if n is BaseButton:
					has_btn = true
				stack.append_array(n.get_children())
			if has_btn:
				return k
	return screen

static func _inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

static func _clipped_rect(c: Control, scope: Control) -> Rect2:
	var r: Rect2 = c.get_global_rect()
	var p := c.get_parent()
	while p != null:
		if p is Control and (p is ScrollContainer or p.clip_contents):
			r = r.intersection(p.get_global_rect())
		if p == scope:
			break
		p = p.get_parent()
	return r

static func _z_of(c: CanvasItem) -> int:
	var z := 0
	var n: Node = c
	while n is CanvasItem:
		z += n.z_index
		if not n.z_as_relative:
			break
		n = n.get_parent()
	return z

static func _topmost_at(scope: Control, p: Vector2) -> Control:
	## Emulates Godot's mouse routing: the last-drawn visible control under the point whose mouse filter is not IGNORE.
	var best: Control = null
	var best_key := Vector2i(-100000, -1)
	var idx := 0
	var stack: Array = [scope]
	var order: Array = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		order.append(n)
		var kids := n.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append(kids[i])
	for n in order:
		idx += 1
		if not (n is Control) or not n.is_visible_in_tree() or n.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not _clipped_rect(n, scope).has_point(p):
			continue
		var key := Vector2i(_z_of(n), idx)
		if key.x > best_key.x or (key.x == best_key.x and key.y > best_key.y):
			best = n
			best_key = key
	return best

static func _check_label(l: Label, errors: Array, warns: Array, scope: Control) -> void:
	var r := _clipped_rect(l, scope)
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	var fs := l.get_theme_font_size("font_size")
	if fs < MIN_FONT and not (l.get_parent() is Control and String(l.get_parent().name).begins_with("Field")):
		errors.append("font-floor %s uses %d px (floor %d)" % [_name(l), fs, MIN_FONT])
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
		var total := l.get_line_count()
		var shown := l.get_visible_line_count()
		if shown < total:
			if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				warns.append("text-ellipsised %s shows %d of %d lines (graceful)" % [_name(l), shown, total])
			else:
				errors.append("text-truncated %s shows %d of %d lines" % [_name(l), shown, total])
		return
	var font := l.get_theme_font("font")
	var w := _widest_line(font, l.text, fs)
	if w > l.size.x + 1.5 and l.get_global_rect().size.x < 4000.0:
		if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			warns.append("text-ellipsised %s needs %d px but its box is %d px (shown with an ellipsis)" % [_name(l), int(w), int(l.size.x)])
		else:
			errors.append("text-clipped %s needs %d px but its box is %d px" % [_name(l), int(w), int(l.size.x)])

static func _check_button_text(b: Button, errors: Array) -> void:
	var fs := b.get_theme_font_size("font_size")
	var font := b.get_theme_font("font")
	var w := _widest_line(font, b.text, fs)
	if w > b.size.x - 8.0 and b.autowrap_mode == TextServer.AUTOWRAP_OFF:
		errors.append("button-text-clipped %s needs %d px but the button is %d px wide" % [_name(b), int(w), int(b.size.x)])

static func _widest_line(font: Font, text: String, fs: int) -> float:
	var w := 0.0
	for ln in text.split("\n"):
		w = maxf(w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w

static func _outside_handlers(b: BaseButton) -> int:
	## Handlers on pressed/toggled that were added by a screen. GButton, Tile and MenuCard each connect ONE built-in pressed handler
	## (click sound / press feedback); that does nothing for the player, so it is subtracted. The planted-button self-test
	## (dev hook "deadprobe") fails if this baseline ever stops being right.
	var gname := ""
	if b.get_script() != null:
		gname = String(b.get_script().get_global_name())
	var builtin := 1 if gname in ["GButton", "Tile", "MenuCard"] else 0
	return maxi(b.get_signal_connection_list("pressed").size() - builtin, 0) + b.get_signal_connection_list("toggled").size()
