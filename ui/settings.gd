extends RefCounted
## Player settings, persisted to user://settings.cfg. Presentation only: nothing here touches the engine.

const PATH := "user://settings.cfg"
static var volume := 0.8        # master, 0..1
static var sfx_on := true
static var haptics := true
static var tutorial_seen := false
static var coach_default := false
static var _loaded := false


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		volume = clampf(float(c.get_value("audio", "volume", 0.8)), 0.0, 1.0)
		sfx_on = bool(c.get_value("audio", "sfx_on", true))
		haptics = bool(c.get_value("play", "haptics", true))
		tutorial_seen = bool(c.get_value("play", "tutorial_seen", false))
		coach_default = bool(c.get_value("play", "coach_default", false))


static func save_all() -> void:
	var c := ConfigFile.new()
	c.set_value("audio", "volume", volume)
	c.set_value("audio", "sfx_on", sfx_on)
	c.set_value("play", "haptics", haptics)
	c.set_value("play", "tutorial_seen", tutorial_seen)
	c.set_value("play", "coach_default", coach_default)
	c.save(PATH)


static func get_flag(k: String) -> bool:
	match k:
		"sfx_on": return sfx_on
		"haptics": return haptics
		_: return coach_default


static func set_flag(k: String, v: bool) -> void:
	match k:
		"sfx_on": sfx_on = v
		"haptics": haptics = v
		_: coach_default = v
