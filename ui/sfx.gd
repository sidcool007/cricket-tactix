extends Node
## Original, procedurally synthesised sound effects (no third-party audio, so no licensing).
## Presentation only. Streams are generated once on first use.

const S = preload("res://ui/settings.gd")
const RATE := 22050
static var inst: Node
var _cache: Dictionary = {}
var _players: Array = []
var _next := 0


func _ready() -> void:
	inst = self
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


static func play(name: String) -> void:
	if inst != null:
		inst._play(name)


func _play(name: String) -> void:
	S.load_all()
	if not S.sfx_on or S.volume <= 0.0:
		return
	if not _cache.has(name):
		_cache[name] = _make(name)
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _cache[name]
	p.volume_db = linear_to_db(S.volume)
	p.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in samples.size():
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	return w


func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var secs := 0.12
	match name:
		"click": secs = 0.05
		"bat": secs = 0.16
		"four": secs = 1.1
		"six": secs = 1.7
		"wicket": secs = 0.7
		"win": secs = 1.4
	var n := int(secs * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var x := 0.0
		match name:
			"click":
				x = sin(TAU * 900.0 * t) * exp(-t * 90.0) * 0.5
			"bat":
				x = (rng.randf_range(-1, 1) * exp(-t * 60.0) * 0.7 + sin(TAU * 210.0 * t) * exp(-t * 28.0) * 0.6)
			"four", "six", "win":
				# crowd: low-passed noise swelling then fading
				var r := rng.randf_range(-1, 1)
				lp += (r - lp) * 0.18
				var swell := minf(t / 0.25, 1.0) * exp(-maxf(t - (secs * 0.35), 0.0) * (2.2 if name != "six" else 1.6))
				x = lp * swell * (1.6 if name == "six" else 1.3)
				if name == "win":
					x += sin(TAU * 440.0 * t) * 0.08 * swell + sin(TAU * 660.0 * t) * 0.06 * swell
			"wicket":
				x = sin(TAU * 95.0 * t) * exp(-t * 7.0) * 0.7
				if t > 0.04 and t < 0.4:
					x += rng.randf_range(-1, 1) * exp(-(t - 0.04) * 14.0) * 0.35 * (0.5 + 0.5 * sin(TAU * 38.0 * t))
		out[i] = x
	return _wav(out)
