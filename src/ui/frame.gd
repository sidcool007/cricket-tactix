class_name Frame
extends RefCounted
## Standard screen scaffold: dimmed stadium backdrop, header (back + title + right slot) and a body container.

static func build(host: Control, title: String, back: bool = true, art_seed: int = 3) -> Dictionary:
	var art := StadiumArt.new()
	art.seed_v = art_seed
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(art)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.06, 0.09, 0.80)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(shade)
	var root := UI.vbox([], 10)
	var mm := UI.margin(root, 20, 20, 20, 16)
	mm.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(mm)
	var head := UI.hbox([], 14)
	head.custom_minimum_size = Vector2(0, 54)
	if back:
		var b := GButton.make("BACK", "secondary", 22)
		b.custom_minimum_size = Vector2(110, 54)
		b.pressed.connect(func(): Game.back())
		head.add_child(b)
	var t := UI.label(title.to_upper(), 36, Tok.TEXT, "display")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(t)
	head.add_child(UI.spacer())
	root.add_child(head)
	var body := UI.vbox([], 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	return {"body": body, "head": head, "root": root}

static func chip(text: String, col: Color = Tok.GOLD) -> Label:
	var l := UI.label(text, 15, Color("10161C"), "bold", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_stylebox_override("normal", Tok.box(col, 5, Color(0, 0, 0, 0), 0, 0, 4))
	return l

static func bar(value: int, col: Color = Tok.GOLD, w: float = 120.0, h: float = 8.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(0, 0, w, h), Color(Tok.DIVIDER, 0.8))
		c.draw_rect(Rect2(0, 0, w * clampf(value / 100.0, 0.0, 1.0), h), col))
	return c
