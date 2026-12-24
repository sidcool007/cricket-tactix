extends Node
## Audio manager (autoload "Sfx"). Plays the pre-rendered original sounds in assets/audio (made by tools/make_audio.py):
## one-shots, a looping crowd bed and an adaptive match score of three stems that cross-fade with pressure.
## Nothing here can affect the simulation. A missing file just makes play() a no-op.

const DIR := "res://assets/audio/"
const NAMES := ["click", "tick", "back", "toggle_on", "toggle_off", "confirm", "coin", "bat_soft", "bat_med", "bat_hard", "dot", "four", "six",
	"wicket", "wide", "noball", "appeal", "whoosh", "bounce", "toss", "levelup", "win", "lose", "heartbeat", "cheer", "groan", "gasp", "crowd"]
const ALIAS := {"bat": "bat_med"}
const STEMS := ["music_menu", "music_bed", "music_beat", "music_tension"]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _crowd: AudioStreamPlayer
var _music: Dictionary = {}          # stem name -> player
var _music_target: Dictionary = {}   # stem name -> target linear level (0..1)
var _mode := ""                      # "", "menu", "match"
var _duck := 0.0                     # extra dB of ducking, decays to 0
var master := 0.9
var sfx := 0.9
var crowd := 0.5
var music := 0.6
var muted := false
var ready_flag := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Safety net: three music stems, the crowd and a big hit can add up past full scale. A limiter on the master bus
	# makes hard clipping impossible whatever combines.
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -1.0
	lim.threshold_db = -4.0
	AudioServer.add_bus_effect(0, lim)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_crowd = AudioStreamPlayer.new()
	add_child(_crowd)
	for s in STEMS:
		var p := AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		_music[s] = p
		_music_target[s] = 0.0

func build_all() -> void:
	## Called from the splash screen. Files are small; yield between loads so the UI stays responsive.
	for n in NAMES + STEMS:
		var path: String = DIR + n + ".ogg"
		if ResourceLoader.exists(path):
			var st = load(path)
			if st is AudioStreamOggVorbis and (n == "crowd" or n.begins_with("music_")):
				st.loop = true
			_streams[n] = st
		await get_tree().process_frame
	ready_flag = true

func apply(settings: Dictionary) -> void:
	master = float(settings.get("master", 0.9))
	sfx = float(settings.get("sfx", 0.9))
	crowd = float(settings.get("crowd", 0.5))
	music = float(settings.get("music", 0.6))
	muted = bool(settings.get("mute", false))
	AudioServer.set_bus_mute(0, muted)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master, 0.0001)))
	if _crowd:
		_crowd.volume_db = linear_to_db(maxf(crowd * 0.5, 0.0001))
	_apply_music_levels()

func _notification(what: int) -> void:
	# Android: stop the sound when the app is backgrounded, restore it on return.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, true)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, muted)

# ------------------------------------------------------------------------------------------ one-shots
func play(name: String, vol: float = 1.0, pitch: float = 1.0) -> void:
	name = ALIAS.get(name, name)
	if muted or not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(maxf(sfx * vol, 0.0001))
	p.play()

## The bat sound for a shot: harder intents are louder and brighter. Random pitch keeps repeats from sounding identical.
func play_hit(intent: int) -> void:
	var n := "bat_soft" if intent <= 1 else ("bat_med" if intent <= 3 else "bat_hard")
	play(n, 1.0, randf_range(0.94, 1.06))

func duck(db: float = 5.0, secs: float = 1.4) -> void:
	_duck = db
	var tw := create_tween()
	tw.tween_property(self, "_duck", 0.0, secs).set_delay(0.25)
	tw.parallel().tween_callback(_apply_music_levels)

func _process(_d: float) -> void:
	if _mode != "" and _duck > 0.0:
		_apply_music_levels()

# ------------------------------------------------------------------------------------------ crowd bed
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

# ------------------------------------------------------------------------------------------ music
func _apply_music_levels() -> void:
	for s in STEMS:
		if not _music.has(s):      # apply() can run before _ready() (autoload order)
			continue
		var p: AudioStreamPlayer = _music[s]
		var lv: float = float(_music_target[s]) * music
		p.volume_db = linear_to_db(maxf(lv, 0.0001)) - _duck if lv > 0.001 else -60.0

func _fade_to(stem: String, level: float, secs: float = 1.2) -> void:
	_music_target[stem] = level
	var p: AudioStreamPlayer = _music[stem]
	if level > 0.0 and not p.playing and _streams.has(stem):
		p.stream = _streams[stem]
		p.volume_db = -60.0
		p.play()
	var lv: float = level * music
	var tw := create_tween()
	tw.tween_property(p, "volume_db", linear_to_db(maxf(lv, 0.0001)) - _duck if lv > 0.001 else -60.0, secs)
	if level <= 0.0:
		tw.tween_callback(func(): if float(_music_target[stem]) <= 0.0: p.stop())

func music_menu() -> void:
	if _mode == "menu":
		return
	_mode = "menu"
	for s in STEMS:
		_fade_to(s, 1.0 if s == "music_menu" else 0.0, 1.5)

func music_match() -> void:
	if _mode == "match":
		return
	_mode = "match"
	# stems must start together so they stay in phase
	for s in ["music_bed", "music_beat", "music_tension"]:
		var p: AudioStreamPlayer = _music[s]
		if _streams.has(s) and not p.playing:
			p.stream = _streams[s]
			p.volume_db = -60.0
			p.play()
	_fade_to("music_menu", 0.0, 1.0)
	music_intensity(0.2)

## intensity 0..1 (pressure, phase of the innings). Bed always plays; the beat joins from 0.25; tension from 0.6.
func music_intensity(x: float) -> void:
	if _mode != "match":
		return
	x = clampf(x, 0.0, 1.0)
	_fade_to("music_bed", 0.9 - 0.25 * smoothstep(0.6, 1.0, x), 1.5)
	_fade_to("music_beat", smoothstep(0.2, 0.45, x) * 0.85, 1.5)
	_fade_to("music_tension", smoothstep(0.55, 0.85, x) * 0.9, 1.5)

func music_stop(secs: float = 1.0) -> void:
	_mode = ""
	for s in STEMS:
		_fade_to(s, 0.0, secs)
