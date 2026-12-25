class_name ScorecardView
extends RefCounted
## Builds a readable scorecard (batting, extras, fall of wickets, bowling) for one innings.

static func _row(cells: Array, widths: Array, color: Color = Tok.TEXT, font: String = "body", size: int = 20, aligns: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for k in cells.size():
		var al: int = HORIZONTAL_ALIGNMENT_LEFT if k == 0 or (aligns.size() > k and aligns[k] == "l") else HORIZONTAL_ALIGNMENT_RIGHT
		var l := UI.label(String(cells[k]), size, color, font, al)
		l.clip_text = true
		if widths[k] > 0:
			l.custom_minimum_size = Vector2(widths[k], 0)
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
	return h

static func innings_title(m: CricketMatch, idx: int) -> String:
	var n: Dictionary = m.s.inn[idx]
	var t: String = m.s.teams[n.bat].name
	if n.so:
		t += " (Super Over)"
	return t

static func build(m: CricketMatch, idx: int) -> Control:
	var n: Dictionary = m.s.inn[idx]
	var xi_b: Array = m.s.teams[n.bat].xi
	var xi_w: Array = m.s.teams[n.bowl].xi
	var v := UI.vbox([], 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ttl := UI.label(innings_title(m, idx).to_upper(), 26, Tok.TEXT, "display")
	ttl.clip_text = true
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := UI.hbox([ttl,
		UI.label("%d/%d" % [n.runs, n.wkts], 36, Tok.GOLD, "display"), UI.label("(%s ov)" % m.over_text(n.balls), 20, Tok.TEXT_2, "bold")], 10)
	v.add_child(head)
	v.add_child(UI.divider())
	var W := [0, 40, 40, 36, 36, 62]
	v.add_child(_row(["BATTING", "R", "B", "4s", "6s", "SR"], W, Tok.TEXT_2, "bold", 16))
	var dnb: Array = []
	for i in 11:
		var bc: Dictionary = n.bc[i]
		var p: Dictionary = xi_b[i]
		if bc.state == "yet" and bc.balls == 0:
			dnb.append(Pl.short_name(p))
			continue
		var nm: String = Pl.short_name(p) + ("*" if bc.state == "in" else "")
		if p.role == "WK": nm += " †"
		var how: String = "not out" if bc.state == "in" else String(bc.how)
		var nl := UI.label(nm, 21, Tok.TEXT, "bold")
		var hl := UI.label(how, 15, Tok.TEXT_2 if bc.state != "in" else Tok.SUCCESS, "body")
		for l in [nl, hl]:
			l.clip_text = true                       # long names are trimmed inside the row; they must never widen the card
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cell := UI.vbox([nl, hl], -3)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(0, 0)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		r.add_child(cell)
		for k in [[str(bc.runs), 40, Tok.TEXT, "display", 26], [str(bc.balls), 40, Tok.TEXT_2, "body", 20], [str(bc.fours), 36, Tok.TEXT_2, "body", 20],
				[str(bc.sixes), 36, Tok.TEXT_2, "body", 20], [UI.sr(bc.runs, bc.balls), 62, Tok.TEXT_2, "body", 20]]:
			var l := UI.label(k[0], k[4], k[2], k[3], HORIZONTAL_ALIGNMENT_RIGHT)
			l.custom_minimum_size = Vector2(k[1], 0)
			r.add_child(l)
		v.add_child(r)
	var ex: Dictionary = n.extras
	var ext: int = ex.w + ex.nb + ex.b + ex.lb + ex.pre
	var et := "Extras  %d" % ext
	var parts: Array = []
	if ex.b: parts.append("b %d" % ex.b)
	if ex.lb: parts.append("lb %d" % ex.lb)
	if ex.w: parts.append("w %d" % ex.w)
	if ex.nb: parts.append("nb %d" % ex.nb)
	if ex.pre: parts.append("earlier %d" % ex.pre)
	if not parts.is_empty():
		et += "   (" + ", ".join(parts) + ")"
	v.add_child(UI.label(et, 19, Tok.TEXT_2, "bold"))
	if not dnb.is_empty():
		var dl := UI.label("Did not bat: " + ", ".join(dnb), 16, Tok.TEXT_2)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(300, 0)
		v.add_child(dl)
	if not n.fow.is_empty():
		var f: Array = []
		for w in n.fow:
			f.append("%d-%d (%s, %s ov)" % [w.runs, w.wkts, Pl.short_name(xi_b[w.i]), w.over])
		var fl := UI.label("Fall of wickets: " + ", ".join(f), 15, Tok.TEXT_2)
		fl.custom_minimum_size = Vector2(300, 0)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(fl)
	v.add_child(UI.spacer(false, 6))
	var WB := [0, 46, 34, 44, 34, 58]
	v.add_child(_row(["BOWLING", "O", "M", "R", "W", "ECON"], WB, Tok.TEXT_2, "bold", 16))
	for i in 11:
		var wc: Dictionary = n.wc[i]
		if wc.balls == 0 and wc.runs == 0:
			continue
		v.add_child(_row([Pl.short_name(xi_w[i]), UI.overs_text(wc.balls), str(wc.maidens), str(wc.runs), str(wc.wkts), UI.econ(wc.runs, wc.balls)],
			WB, Tok.TEXT, "bold", 20))
	return v
