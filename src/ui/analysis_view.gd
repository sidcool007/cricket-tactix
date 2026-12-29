class_name AnalysisView
extends RefCounted
## Post-match analysis built ONLY from the stored per-ball log of a finished match. It never feeds back into the engine, shows
## no hidden probabilities, and labels everything as derived from this one match (small samples).

const PHASES := ["POWERPLAY", "MIDDLE", "DEATH"]

## Pure data: per innings, per phase, the numbers the tables show. Testable without any UI.
static func phase_table(inn: Dictionary) -> Array:
	var rows: Array = []
	for i in 3:
		rows.append({"balls": 0, "runs": 0, "dots": 0, "fours": 0, "sixes": 0, "wkts": 0, "recorded": 0})
	var overs: int = int(inn.rules.overs)
	var pp: int = int(inn.rules.powerplay_overs)
	var death_start: int = overs - maxi(1, int(ceil(overs * 0.2)))
	for e in inn.log:
		if not e.has("ov"):
			continue
		var ov: int = int(e.ov)
		var ph := 0 if ov < pp else (2 if (ov >= death_start and overs > 0) else 1)       # a Test has no death overs
		var r: Dictionary = rows[ph]
		r.recorded += 1
		r.runs += int(e.runs)
		if bool(e.lg):
			r.balls += 1
			if int(e.runs) == 0 and not bool(e.w):
				r.dots += 1
		if int(e.bt) == 4:
			r.fours += 1
		elif int(e.bt) == 6:
			r.sixes += 1
		if bool(e.w):
			r.wkts += 1
	return rows

static func wicket_kinds(inn: Dictionary) -> Dictionary:
	var out := {}
	for e in inn.log:
		var k: String = String(e.get("wk", ""))
		if k != "":
			out[k] = int(out.get(k, 0)) + 1
	return out

## Bowling mix for one fielding innings: per delivery type balls, runs, wickets, dots.
static func bowling_mix(inn: Dictionary) -> Dictionary:
	var out := {}
	for e in inn.log:
		if not e.has("dt") or not bool(e.lg):
			continue
		var k: String = String(e.dt)
		var row: Dictionary = out.get(k, {"balls": 0, "runs": 0, "wkts": 0, "dots": 0})
		row.balls += 1
		row.runs += int(e.runs)
		if bool(e.w):
			row.wkts += 1
		if int(e.runs) == 0 and not bool(e.w):
			row.dots += 1
		out[k] = row
	return out

static func _cell(t: String, w: int, col: Color = Tok.TEXT, align := HORIZONTAL_ALIGNMENT_RIGHT, bold := "body") -> Label:
	var l := UI.label(t, 20, col, bold, align)
	l.custom_minimum_size = Vector2(w, 0)
	return l

static func _row(cells: Array, widths: Array, head := false) -> Control:
	var h := UI.hbox([], 4)
	for i in cells.size():
		var c := _cell(str(cells[i]), int(widths[i]), Tok.GOLD if head else Tok.TEXT, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, "bold" if (head or i == 0) else "body")
		if i == 0:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
	return h

static func _kind_label(k: String) -> String:
	return k.replace("_", " ").capitalize()

## The full tab. `card_fn` wraps content in the result screen's card style.
static func build(m: CricketMatch, card_fn: Callable, only_inn: int = -1) -> Control:
	var out := UI.vbox([], 10)
	var user: int = m.s.user
	var any_log := false
	for n in m.s.inn:
		if not n.synthetic and not n.log.is_empty() and n.log[0].has("ov"):
			any_log = true
	var note := UI.label("Worked out from this match's ball-by-ball record only. One match is a small sample: read it as a description, not a verdict.", 18, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_child(note)
	out.add_child(SquadStateView.build(m, card_fn))
	if not any_log:
		out.add_child(card_fn.call(UI.label("This match was saved before ball-level analysis existed, so no phase or delivery breakdown is available.", 20, Tok.TEXT, "body")))
		return out
	for n in m.s.inn:
		if n.synthetic or n.log.is_empty() or (only_inn >= 0 and int(n.idx) != only_inn):
			continue
		var v := UI.vbox([], 4)
		var team: String = String(m.team(n.bat).abbr)
		v.add_child(UI.label("%s%s  ·  %d/%d" % [team, " (SUPER OVER)" if n.so else "", n.runs, n.wkts], 24, Tok.GOLD, "display"))
		var wd := [150, 70, 70, 80, 80, 70]
		v.add_child(_row(["PHASE", "RUNS", "BALLS", "RR", "DOT%", "W"], wd, true))
		var rows := phase_table(n)
		for i in 3:
			var r: Dictionary = rows[i]
			if r.recorded == 0:
				continue
			var rr := "-" if r.balls == 0 else "%.1f" % (6.0 * r.runs / r.balls)
			var dp := "-" if r.balls == 0 else "%d%%" % int(round(100.0 * r.dots / r.balls))
			v.add_child(_row([PHASES[i], r.runs, r.balls, rr, dp, r.wkts], wd))
		var bnd := 0
		for r in rows:
			bnd += r.fours + r.sixes
		var legal := 0
		for r in rows:
			legal += r.balls
		v.add_child(UI.label("%d boundaries (%s of balls faced)" % [bnd, ("%d%%" % int(round(100.0 * bnd / maxi(legal, 1))))], 19, Tok.TEXT_2, "body"))
		var wk := wicket_kinds(n)
		if not wk.is_empty():
			var parts: Array = []
			for k in wk:
				parts.append("%s %d" % [_kind_label(k), wk[k]])
			var wl := UI.label("Wickets: " + ", ".join(parts), 19, Tok.TEXT, "body")
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(wl)
		out.add_child(card_fn.call(v))
	# the user's own bowling mix, per innings they bowled
	for n in m.s.inn:
		if n.synthetic or n.bowl != user or n.log.is_empty() or (only_inn >= 0 and int(n.idx) != only_inn):
			continue
		var mix := bowling_mix(n)
		if mix.is_empty():
			continue
		var v2 := UI.vbox([], 4)
		v2.add_child(UI.label("YOUR BOWLING MIX", 24, Tok.GOLD, "display"))
		var wd2 := [210, 70, 70, 70, 90]
		v2.add_child(_row(["DELIVERY", "BALLS", "RUNS", "W", "DOT%"], wd2, true))
		var keys := mix.keys()
		keys.sort_custom(func(a, b): return mix[a].balls > mix[b].balls)
		for k in keys:
			var r: Dictionary = mix[k]
			v2.add_child(_row([str(Pl.DELIVERY_LABEL.get(k, k)), r.balls, r.runs, r.wkts, "%d%%" % int(round(100.0 * r.dots / maxi(r.balls, 1)))], wd2))
		out.add_child(card_fn.call(v2))
	return out
