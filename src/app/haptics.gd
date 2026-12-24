class_name Haptics
extends RefCounted
## Vibration patterns for key moments. Needs the Android VIBRATE permission (declared in the export preset; it is an
## install-time permission with no prompt). Every call is guarded: it never throws and does nothing when the setting is off.
## A pattern is a list of [milliseconds, amplitude 0..1]; amplitude 0 is a pause.

const PATTERNS := {
	"tap": [[12, 0.5]],
	"select": [[18, 0.6]],
	"dot": [[14, 0.35]],
	"run": [[22, 0.55]],
	"four": [[35, 0.8], [40, 0.0], [45, 1.0]],
	"six": [[45, 1.0], [50, 0.0], [45, 0.8], [50, 0.0], [90, 1.0]],
	"wicket": [[110, 1.0], [70, 0.0], [50, 0.7], [60, 0.0], [160, 0.9]],
	"milestone": [[30, 0.7], [60, 0.0], [30, 0.7], [60, 0.0], [120, 1.0]],
	"win": [[50, 0.9], [70, 0.0], [50, 0.9], [70, 0.0], [160, 1.0]],
	"lose": [[220, 0.5]],
	"error": [[30, 0.6], [50, 0.0], [30, 0.6]],
}
static var _token := 0

static func enabled() -> bool:
	return bool(Game.setting("vibrate")) and OS.has_feature("mobile")

static func play(name: String) -> void:
	if not enabled() or not PATTERNS.has(name):
		return
	_token += 1
	_run(PATTERNS[name], _token)

static func _run(pat: Array, tok: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for step in pat:
		if tok != _token or tree == null:
			return
		var ms: int = step[0]
		var amp: float = step[1]
		if amp > 0.0:
			Input.vibrate_handheld(ms, amp)
		await tree.create_timer(ms / 1000.0).timeout
