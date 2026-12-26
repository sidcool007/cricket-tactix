extends SceneTree
## Changes settings through the same Game API the Settings screen uses and saves (used by tests/journeys.sh J7).
func _initialize() -> void:
	await process_frame
	var G = root.get_node("Game")
	G.set_setting("mute", true)
	G.set_setting("master", 0.35)
	quit()
