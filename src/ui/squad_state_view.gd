class_name SquadStateView
extends RefCounted
## "Your squad today": each of the player's own players' TEMPORARY condition (match form, current confidence at the crease,
## bowler fatigue), kept separate from the stable skill ratings on the player card. Qualitative labels only: it never
## shows the engine's numbers or anything about the opposition.

static func form_label(f: float) -> String:
	if f >= 3.0:
		return "In form"
	if f <= -3.0:
		return "Out of form"
	return "Steady"

static func fatigue_label(balls_bowled: int, stamina: float) -> String:
	if balls_bowled <= 6:
		return "Fresh"
	var fat: float = 6.0 * (float(balls_bowled) / 24.0) * (1.15 - stamina / 100.0)
	if fat < 2.0:      # the engine takes this many rating points off the bowler: under 2 is not worth a warning
		return "Fresh"
	if fat < 4.0:
		return "Tiring"
	return "Tired"

static func rows(m: CricketMatch, side: int) -> Array:
	var out: Array = []
	var xi: Array = m.s.teams[side].xi
	for i in xi.size():
		var p: Dictionary = xi[i]
		var bat_inn: Dictionary = {}
		var bowl_inn: Dictionary = {}
		for inn in m.s.inn:
			if inn.synthetic:
				continue
			if inn.bat == side:
				bat_inn = inn
			if inn.bowl == side:
				bowl_inn = inn
		var bits: Array = [form_label(float(m.s.form[side][i]))]
		if not bat_inn.is_empty() and String(bat_inn.bc[i].state) == "in" and int(bat_inn.bc[i].balls) > 0:
			bits.append("settled" if float(bat_inn.bc[i].conf) >= 3.0 else "finding his feet")
		if Pl.can_bowl(p) and not bowl_inn.is_empty() and int(bowl_inn.wc[i].balls) > 0:
			bits.append("%s (%s ov)" % [fatigue_label(int(bowl_inn.wc[i].balls), float(p.a.stamina)), UI.overs_text(int(bowl_inn.wc[i].balls))])
		out.append({"name": Pl.short_name(p), "role": String(p.role), "text": "  ·  ".join(bits)})
	return out

static func build(m: CricketMatch, card_fn: Callable) -> Control:
	var v := UI.vbox([], 4)
	v.add_child(UI.label("YOUR SQUAD TODAY", 24, Tok.GOLD, "display"))
	var note := UI.label("Form and fatigue change during a match. The ratings on a player's card are stable skill.", 18, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	for r in rows(m, m.s.user):
		var nm := UI.label(r.name, 20, Tok.TEXT, "bold")
		nm.custom_minimum_size = Vector2(150, 0)
		nm.clip_text = true
		var tx := UI.label(r.text, 19, Tok.TEXT_2, "body")
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tx.clip_text = true
		tx.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(UI.hbox([nm, tx], 8))
	return card_fn.call(v)
