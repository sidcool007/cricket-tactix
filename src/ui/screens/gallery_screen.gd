extends Control
## Developer-only: reviewing the portrait component on every team (reached only through --shot=gallery, never from the UI).

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Tok.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := UI.vbox([], 6)
	var root := UI.margin(col, 20, 40, 20, 40)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var teams: Array = Game.world
	for ti in mini(6, teams.size()):
		var t: Dictionary = teams[ti]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		for pi in mini(6, t.squad.size()):
			row.add_child(Avatar.make(t.squad[pi], t, 104.0))
		col.add_child(row)
