extends Control
## Edit team and player names. The built-in teams are fictional; this is where a player types in the names they want, on their own device.
## COPY puts every name on the clipboard as a small text file, PASTE reads one back (checked first: a bad paste changes nothing).

var team_i := 0
var name_edit: LineEdit
var abbr_edit: LineEdit
var player_edits: Array = []      # [player id, LineEdit]
var _base: Array

func setup(a: Dictionary) -> void:
	team_i = clampi(int(a.get("team", 0)), 0, 7)
	_base = Content.world()
	var f := Frame.build(self, "Edit Names", true, 5)
	var col := UI.vbox([], 8)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	f.body.add_child(col)
	var t: Dictionary = Game.world[team_i]
	var d: Dictionary = _base[team_i]
	var crest := Crest.make(t, 46)
	crest.custom_minimum_size = Vector2(52, 64)
	var head := UI.hbox([crest], 10)
	var fields := UI.vbox([], 4)
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit = _edit(String(t.name), "Team name (%s)" % d.name, Roster.MAX_TEAM)
	abbr_edit = _edit(String(t.abbr), "Code (%s)" % d.abbr, 4)
	fields.add_child(UI.label("TEAM NAME AND 2 TO 4 LETTER CODE", 16, Tok.GOLD, "bold"))
	var row := UI.hbox([name_edit, abbr_edit], 6)
	abbr_edit.custom_minimum_size = Vector2(120, 0)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.add_child(row)
	head.add_child(fields)
	col.add_child(head)
	var list := UI.vbox([], 4)
	player_edits.clear()
	for i in t.squad.size():
		var p: Dictionary = t.squad[i]
		var dp: Dictionary = d.squad[i]
		var le := _edit(String(p.name), String(dp.name), Roster.MAX_NAME)
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rc: Color = {"BAT": Tok.BLUE, "BOWL": Tok.DANGER, "AR": Tok.GREEN_LIGHT, "WK": Tok.WARN}[p.role]
		list.add_child(UI.hbox([Frame.chip(String(p.role), rc), le], 8))
		player_edits.append([String(p.id), le])
	col.add_child(UI.scroll(list))
	var note := UI.label("Names only: ratings and roles stay as they are. Blank goes back to the original name.", 18, Tok.TEXT_2, "body")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(300, 0)
	col.add_child(note)
	var io := UI.hbox([], 8)
	for it in [["COPY ALL", _copy], ["PASTE ALL", _paste], ["RESET TEAM", _reset_team]]:
		var b := GButton.make(it[0], "secondary", 20)
		b.custom_minimum_size = Vector2(0, UI.TOUCH)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(it[1])
		io.add_child(b)
	col.add_child(io)
	var save := GButton.make("SAVE", "primary", 30)
	save.custom_minimum_size = Vector2(0, 90)
	save.pressed.connect(_save)
	col.add_child(save)

func _edit(text: String, placeholder: String, max_len: int) -> LineEdit:
	var le := LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.max_length = max_len
	le.custom_minimum_size = Vector2(0, UI.TOUCH)
	le.add_theme_font_size_override("font_size", 24)
	le.select_all_on_focus = true
	return le

func current_overrides() -> Dictionary:
	## The overrides as they would be saved now: the saved ones, with this team's fields applied on top.
	var ov: Dictionary = Game.profile.get("roster", Roster.empty()).duplicate(true)
	if not ov.has("teams"): ov["teams"] = {}
	if not ov.has("players"): ov["players"] = {}
	var tid: String = String(_base[team_i].id)
	var te := {}
	var n := Roster.clean(name_edit.text, Roster.MAX_TEAM)
	if n != "" and n != String(_base[team_i].name):
		te["name"] = n
	var a := Roster.clean_abbr(abbr_edit.text)
	if a != "" and a != String(_base[team_i].abbr):
		te["abbr"] = a
	if te.is_empty():
		ov.teams.erase(tid)
	else:
		ov.teams[tid] = te
	for k in player_edits.size():
		var pid: String = player_edits[k][0]
		var pn := Roster.clean(player_edits[k][1].text, Roster.MAX_NAME)
		if pn != "" and pn != String(_base[team_i].squad[k].name):
			ov.players[pid] = {"name": pn}
		else:
			ov.players.erase(pid)
	return ov

func _save() -> void:
	Game.set_roster(current_overrides())
	Game.notify("Names saved.", "info")
	Game.back()

func _copy() -> void:
	DisplayServer.clipboard_set(Roster.to_text(Game.world))
	Game.notify("Copied. Paste it into a notes app, change the names, copy it again and tap PASTE ALL.", "info")

func _paste() -> void:
	var res := Roster.from_text(DisplayServer.clipboard_get(), _base)
	if not res.ok:
		Game.notify(String(res.error), "error")      # nothing was changed
		return
	var ov: Dictionary = Game.profile.get("roster", Roster.empty()).duplicate(true)
	for id in res.overrides.teams:
		ov.teams[id] = res.overrides.teams[id]
	for id in res.overrides.players:
		ov.players[id] = res.overrides.players[id]
	Game.set_roster(ov)
	Game.notify("Applied %d names%s." % [int(res.changed), (" (%d unknown entries skipped)" % int(res.ignored)) if int(res.ignored) > 0 else ""], "info")
	Game.go("roster", {"team": team_i}, false)

func _reset_team() -> void:
	var ov: Dictionary = Game.profile.get("roster", Roster.empty()).duplicate(true)
	var tid: String = String(_base[team_i].id)
	ov.teams.erase(tid)
	for p in _base[team_i].squad:
		ov.players.erase(String(p.id))
	Game.set_roster(ov)
	Game.go("roster", {"team": team_i}, false)
