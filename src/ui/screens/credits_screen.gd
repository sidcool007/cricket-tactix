extends Control
## About, credits and privacy. Text only; everything here is a plain statement of what the app does.

func setup(_a: Dictionary) -> void:
	var f := Frame.build(self, "About", true, 2)
	var col := UI.vbox([], 12)
	f.body.add_child(UI.scroll(col))
	var head := UI.vbox([UI.label(Brand.GAME.to_upper(), 44, Tok.GOLD_LIGHT, "display", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label(Brand.TAGLINE, 16, Tok.TEXT_2, "bold", HORIZONTAL_ALIGNMENT_CENTER),
		UI.label("Version " + Brand.version(), 17, Tok.TEXT_2, "body", HORIZONTAL_ALIGNMENT_CENTER)], 2)
	col.add_child(UI.panel(head, Color(Tok.SURFACE, 0.95), 18, 14, Tok.GOLD_DARK))
	var made := _block("MADE BY", Brand.STUDIO + "\n" + Brand.COPYRIGHT)
	var fox := FoxMark.new()
	fox.outline = 1.0
	fox.fill = 1.0
	fox.custom_minimum_size = Vector2(84, 80)
	fox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var made_row := UI.hbox([fox, made], 12)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(made_row)
	col.add_child(_block("PRIVACY", "Cricket Tactix works fully offline. It has no ads, no accounts, no analytics, no tracking and no purchases, and it never sends data anywhere.\nYour career, settings and any saved match stay on this device. Reset career data in Settings erases them."))
	col.add_child(_block("PERMISSIONS", "Vibration only, for haptic feedback on boundaries and wickets. It can be switched off in Settings. There is no internet permission."))
	col.add_child(_block("CONTENT", "All teams, players, venues and crests are fictional and made for this game. Sounds and music were composed and synthesised by the studio for this game. Fonts: Barlow, SIL Open Font License 1.1."))
	col.add_child(_block("ENGINE", "Built with the Godot Engine (MIT License), godotengine.org. Every ball is resolved by a deterministic match engine; animation and sound only present results that are already decided."))

func _block(title: String, body: String) -> Control:
	var l := UI.label(body, 18, Tok.TEXT, "body")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return UI.panel(UI.vbox([UI.label(title, 16, Tok.GOLD, "bold"), l], 4), Color(Tok.SURFACE, 0.95), 14)
