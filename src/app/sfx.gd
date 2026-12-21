extends Node
## Original procedural audio (synthesised at start-up, no licensed samples). See docs/ASSET_REGISTER.md.

const RATE := 22050
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _crowd: AudioStreamPlayer
var _next := 0
var master := 0.9
var sfx := 0.9
var crowd := 0.5
var muted := false
var ready_flag := false

func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_crowd = AudioStreamPlayer.new()
	add_child(_crowd)

func build_all() -> void:
	## Called from the splash screen; yields between sounds so the UI stays responsive.
	var defs := ["click", "bat", "four", "six", "wicket", "cheer", "groan", "coin", "win", "whoosh", "tick", "crowd"]
	for d in defs:
		_streams[d] = _make(d)
		await get_tree().process_frame
	ready_flag = true

func apply(settings: Dictionary) -> void:
	master = settings.get("master", 0.9)
	sfx = settings.get("sfx", 0.9)
	crowd = settings.get("crowd", 0.5)
	muted = settings.get("mute", false)
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	if _crowd:
		_crowd.volume_db = linear_to_db(maxf(crowd * 0.5, 0.0001))

func play(name: String, vol: float = 1.0) -> void:
	if muted or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.volume_db = linear_to_db(maxf(sfx * vol, 0.0001))
	p.play()

func crowd_start() -> void:
	if _crowd and _streams.has("crowd") and not _crowd.playing:
		_crowd.stream = _streams["crowd"]
		_crowd.volume_db = linear_to_db(maxf(crowd * 0.5, 0.0001))
		_crowd.play()

func crowd_stop() -> void:
	if _crowd:
		_crowd.stop()

func crowd_swell(amount: float = 1.0) -> void:
	if _crowd and _crowd.playing:
		var base := linear_to_db(maxf(crowd * 0.5, 0.0001))
		var tw := create_tween()
		tw.tween_property(_crowd, "volume_db", base + 6.0 * amount, 0.25)
		tw.tween_property(_crowd, "volume_db", base, 1.6)

# ----------------------------------------------------------------------------------- synthesis
func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _noise_burst(dur: float, decay: float, lp: float = 0.5) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += (rng.randf_range(-1, 1) - y) * lp
		out[i] = y * exp(-t * decay)
	return out

func _tone(f: float, dur: float, decay: float, shape: String = "sine", amp: float = 1.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var ph := fmod(t * f, 1.0)
		var v := sin(TAU * ph)
		if shape == "tri":
			v = 4.0 * absf(ph - 0.5) - 1.0
		elif shape == "sq":
			v = 1.0 if ph < 0.5 else -1.0
			v *= 0.5
		out[i] = v * exp(-t * decay) * amp * minf(1.0, t * 400.0)
	return out

func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset: int = 0, gain: float = 1.0) -> PackedFloat32Array:
	var n := maxi(a.size(), b.size() + offset)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in a.size():
		out[i] = a[i]
	for i in b.size():
		out[i + offset] += b[i] * gain
	return out

func _make(name: String) -> AudioStreamWAV:
	match name:
		"click": return _wav(_tone(1500.0, 0.05, 70.0, "sine", 0.5))
		"tick": return _wav(_tone(900.0, 0.03, 90.0, "sine", 0.4))
		"bat":
			var s := _mix(_noise_burst(0.09, 55.0, 0.55), _tone(170.0, 0.12, 30.0, "sine", 0.9))
			return _wav(s)
		"four":
			var s := _mix(_noise_burst(0.1, 45.0, 0.5), _tone(150.0, 0.14, 28.0, "sine", 1.0))
			s = _mix(s, _noise_burst(0.9, 3.2, 0.12), 2000, 0.35)
			return _wav(s)
		"six":
			var s := _mix(_noise_burst(0.12, 38.0, 0.5), _tone(130.0, 0.16, 24.0, "sine", 1.0))
			s = _mix(s, _noise_burst(1.7, 1.8, 0.10), 1500, 0.55)
			s = _mix(s, _tone(520.0, 0.5, 4.0, "tri", 0.12), 4000)
			return _wav(s)
		"wicket":
			var s := _noise_burst(0.05, 80.0, 0.7)
			for k in 6:
				s = _mix(s, _noise_burst(0.04, 90.0, 0.8), 400 + k * 690 + (k * k * 53) % 300, 0.8)
			s = _mix(s, _tone(95.0, 0.3, 14.0, "sine", 0.8), 0)
			s = _mix(s, _noise_burst(1.1, 2.6, 0.05), 3000, 0.4)
			return _wav(s)
		"cheer": return _wav(_swell(1.6, 0.18))
		"groan": return _wav(_swell(1.2, 0.06))
		"coin":
			var s := _tone(2900.0, 0.9, 5.0, "sine", 0.5)
			s = _mix(s, _tone(4300.0, 0.7, 7.0, "sine", 0.25))
			s = _mix(s, _tone(2400.0, 0.5, 8.0, "sine", 0.3), 3000)
			return _wav(s)
		"whoosh":
			var n := int(0.35 * RATE)
			var out := PackedFloat32Array()
			out.resize(n)
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			var y := 0.0
			for i in n:
				var t := float(i) / n
				y += (rng.randf_range(-1, 1) - y) * (0.05 + 0.5 * t)
				out[i] = y * sin(PI * t) * 0.8
			return _wav(out)
		"win":
			var s := PackedFloat32Array()
			var notes := [523.25, 659.25, 783.99, 1046.5]
			for k in notes.size():
				s = _mix(s, _tone(notes[k], 0.55, 3.5, "tri", 0.45), k * 3300)
			s = _mix(s, _tone(1046.5, 1.2, 2.0, "sine", 0.3), 4 * 3300)
			s = _mix(s, _swell(2.0, 0.15), 6000, 0.7)
			return _wav(s)
		"crowd": return _wav(_ambience(3.0), true)
	return _wav(PackedFloat32Array([0.0]))

func _swell(dur: float, bright: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var y := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / n
		y += (rng.randf_range(-1, 1) - y) * bright
		y2 += (y - y2) * 0.35
		var env := pow(sin(PI * minf(t * 1.0, 1.0)), 0.7) * (1.0 - t * 0.3)
		out[i] = (y2 * 1.8) * env * 0.8
	return out

func _ambience(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var y := 0.0
	var y2 := 0.0
	for i in n:
		y += (rng.randf_range(-1, 1) - y) * 0.09
		y2 += (y - y2) * 0.4
		var t := float(i) / n
		var m := 0.75 + 0.25 * sin(TAU * t * 3.0)  # integer cycles => seamless loop
		out[i] = y2 * 1.1 * m * 0.5
	# crossfade ends for a click-free loop
	var xf := 1200
	for i in xf:
		var a := float(i) / xf
		out[i] = out[i] * a + out[n - xf + i] * (1.0 - a) * 0.0
	return out
