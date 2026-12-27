class_name PlayerCard
extends RefCounted
## Modal player profile: role, style and every skill dimension (no single "overall" hides the detail).

static func _attr(name: String, v: int) -> Control:
	var col: Color = Tok.SUCCESS if v >= 72 else (Tok.GOLD if v >= 55 else (Tok.WARN if v >= 40 else Tok.DANGER))
	var h := UI.hbox([UI.label(name, 18, Tok.TEXT_2, "body"), UI.spacer(), UI.label(str(v), 19, Tok.TEXT, "bold", HORIZONTAL_ALIGNMENT_RIGHT)], 8)
	var v2 := UI.vbox([h, Frame.bar(v, col, 290.0, 6.0)], 1)
	v2.custom_minimum_size = Vector2(290, 0)
	v2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v2

static func _col(title: String, rows: Array, p: Dictionary) -> Control:
	var v := UI.vbox([UI.label(title, 15, Tok.GOLD, "bold")], 6)
	for r in rows:
		v.add_child(_attr(r[0], int(p.a[r[1]])))
	return v

static func open(host: Control, p: Dictionary, team: Dictionary) -> Control:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.06, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Tok.box(Tok.SURFACE, 16, Tok.GOLD_DARK, 2, 24, 18))
	cc.add_child(panel)
	var v := UI.vbox([], 12)
	panel.add_child(v)
	var head := UI.hbox([Crest.make(team, 54), UI.vbox([
		UI.label(String(p.name).to_upper(), 32, Tok.TEXT, "display"),
		UI.label("%s  ·  #%d  ·  age %d  ·  potential %d" % [Pl.role_name(p), int(p.no), int(p.get("age", 0)), int(p.get("pot", Pl.overall(p)))], 17, Tok.TEXT_2, "bold")], -2)], 14)
	var ov := UI.hbox([], 14)
	for k in [["BAT", Pl.bat_ovr(p)], ["BOWL", Pl.bowl_ovr(p)], ["FIELD", Pl.field_ovr(p)]]:
		ov.add_child(UI.vbox([UI.label(str(k[1]) if k[1] > 0 else "-", 34, Tok.GOLD, "display", HORIZONTAL_ALIGNMENT_CENTER),
			UI.label(k[0], 13, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER)], -4))
	head.add_child(ov)
	v.add_child(head)
	var tg: Array = Pl.tags(p)
	if not tg.is_empty():
		v.add_child(UI.label("  ·  ".join(tg), 20, Tok.GOLD_LIGHT, "bold"))
	v.add_child(UI.divider())
	var cols := GridContainer.new()
	cols.columns = 2
	cols.add_theme_constant_override("h_separation", 24)
	cols.add_theme_constant_override("v_separation", 14)
	cols.add_child(_col("BATTING", [["Technique", "technique"], ["Timing", "timing"], ["Power", "power"], ["Placement", "placement"], ["Running", "running"]], p))
	cols.add_child(_col("VERSUS", [["Pace", "vs_pace"], ["Spin", "vs_spin"], ["Short ball", "vs_short"], ["Yorkers", "vs_yorker"], ["Temperament", "temperament"]], p))
	if Pl.can_bowl(p):
		cols.add_child(_col("BOWLING", [["Pace", "pace"], ["Spin", "spin"], ["Accuracy", "accuracy"], ["Swing", "swing"], ["Variation", "variation"], ["Control", "control"]], p))
	cols.add_child(_col("FIELDING", [["Catching", "catching"], ["Throwing", "throwing"], ["Ground", "ground"], ["Agility", "agility"], ["Keeping", "keeping"]], p))
	v.add_child(cols)
	if Pl.can_bowl(p):
		var rep: Array = []
		for d in Pl.repertoire(p):
			rep.append(Pl.DELIVERY_LABEL[d])
		var sl := UI.label(Pl.style_text(p), 17, Tok.TEXT_2, "body")
		v.add_child(sl)
		var rl := UI.label("Deliveries: " + ", ".join(rep), 17, Tok.TEXT_2, "body")
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.custom_minimum_size = Vector2(600, 0)
		v.add_child(rl)
	var close := GButton.make("CLOSE", "primary", 24)
	close.custom_minimum_size = Vector2(0, 56)
	close.pressed.connect(func(): layer.queue_free())
	v.add_child(close)
	host.add_child(layer)
	return layer
