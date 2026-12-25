class_name CommentaryView
extends RefCounted
## Ball-by-ball commentary for one innings, newest first, grouped by over. Built only from the engine's stored ball log:
## the same text the match screen showed, so it can never disagree with the scorecard.

static func over_groups(inn: Dictionary) -> Array:
	## [{over: 1-based, runs, wkts, balls: [log entries, newest first]}], newest over first. Pure data, unit-tested.
	var groups: Dictionary = {}
	var order: Array = []
	for e in inn.log:
		var ov: int = int(e.get("ov", -1)) + 1 if e.has("ov") else _over_from_label(String(e.label))
		if not groups.has(ov):
			groups[ov] = {"over": ov, "runs": 0, "wkts": 0, "balls": []}
			order.append(ov)
		var g: Dictionary = groups[ov]
		g.runs += int(e.runs)
		if bool(e.w):
			g.wkts += 1
		g.balls.push_front(e)
	order.reverse()
	var out: Array = []
	for ov in order:
		out.append(groups[ov])
	return out

static func _over_from_label(label: String) -> int:
	return int(label.split(".")[0]) + 1 if label.contains(".") else 1

static func build(m: CricketMatch, inn_i: int) -> Control:
	var inn: Dictionary = m.s.inn[inn_i]
	var col := UI.vbox([], 6)
	if inn.log.is_empty():
		col.add_child(UI.label("No balls bowled yet.", 20, Tok.TEXT_2, "body"))
		return col
	for g in over_groups(inn):
		var head := UI.hbox([UI.label("OVER %d" % g.over, 20, Tok.GOLD, "bold"), UI.spacer(),
			UI.label("%d run%s%s" % [g.runs, "" if g.runs == 1 else "s", ("  ·  %d wkt" % g.wkts) if g.wkts > 0 else ""], 19, Tok.TEXT_2, "bold")], 8)
		col.add_child(head)
		col.add_child(UI.divider())
		for e in g.balls:
			var chip := UI.label(String(e.sym).replace("0", "•"), 22, _sym_color(String(e.kind)), "display", HORIZONTAL_ALIGNMENT_CENTER)
			chip.custom_minimum_size = Vector2(54, 0)
			var lab := UI.label(String(e.label), 19, Tok.TEXT_2, "bold")
			lab.custom_minimum_size = Vector2(50, 0)
			var txt := UI.label(String(e.text), 19, Tok.TEXT, "body")
			txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			txt.custom_minimum_size = Vector2(300, 0)
			col.add_child(UI.hbox([lab, chip, txt], 8))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		col.add_child(gap)
	return col

static func _sym_color(kind: String) -> Color:
	match kind:
		"four": return Tok.GOLD
		"six": return Tok.SUCCESS
		"wicket": return Tok.DANGER
		"wide", "noball": return Tok.WARN
		_: return Tok.TEXT
