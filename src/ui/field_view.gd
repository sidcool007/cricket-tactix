class_name FieldView
extends Control
## Top-down broadcast-style field. Reads authoritative state; plays already-resolved events.
## Batter-relative geometry: angle 0 = straight (towards bowler), negative = off side (right-hander).

signal anim_done
signal edited

var C := Vector2.ZERO
var R := 100.0
var PH := 17.0                 # pitch half length
var fielders: Array = []       # [{pos_name, angle, r, name, no}]
var striker: Dictionary = {}
var non: Dictionary = {}
var bowler: Dictionary = {}
var keeper: Dictionary = {}
var bat_c1 := Color.BLUE
var bat_c2 := Color.WHITE
var fld_c1 := Color.RED
var fld_c2 := Color.WHITE
var mirrored := false
var labels := true             # name tags for striker / bowler
var all_names := false         # field-placement mode: name under every fielder
var dim := 0.0
var anim: Dictionary = {}
var anim_t := 0.0
var _tween: Tween
var _bakes: Dictionary = {}    # size bucket -> SubViewport holding the scenery drawn ONCE for that size (it never changes otherwise)
var _baked: TextureRect
var flash := 0.0               # six/boundary glow
var shake := 0.0
var highlight := -1
var edit_mode := false         # the captain is placing fielders: tap a fielder, then tap where he should stand

class StaticLayer extends Control:
	var fv: FieldView
	var snap_size := Vector2.ZERO      # the geometry this copy of the scenery was made for
	var snap_c := Vector2.ZERO
	var snap_r := 100.0
	var snap_ph := 17.0
	func _draw() -> void:
		fv.draw_static(self, snap_size, snap_c, snap_r, snap_ph)

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Drawing the static scenery as ~1,800 separate canvas commands every frame was 93% of this screen's draw calls (measured: 1946 per frame
	# with it, 137 without). It is baked into a texture at twice the layout size (sharp on dense phone screens) and shown as one quad.
	# The field changes size when the bowler picker opens and closes, so each size is baked once and kept (at most four).
	_baked = TextureRect.new()
	_baked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_baked.show_behind_parent = true
	_baked.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_baked.stretch_mode = TextureRect.STRETCH_SCALE
	_baked.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_baked)
	resized.connect(_geo)
	_geo()

func _geo() -> void:
	C = size * 0.5
	R = minf(size.x * 0.5, size.y * 0.5) * 0.90
	PH = R * 0.17
	if _baked and size.x >= 1.0 and size.y >= 1.0:
		_show_bake()
	queue_redraw()

func _show_bake() -> void:
	var key := "%d,%d" % [roundi(size.x / 8.0), roundi(size.y / 8.0)]     # sizes within about 2% share one texture (stretched, not visible)
	if not _bakes.has(key):
		if _bakes.size() >= 4:
			var oldest: String = _bakes.keys()[0]
			_bakes[oldest].queue_free()
			_bakes.erase(oldest)
		var px := Vector2i(maxi(int(size.x), 1), maxi(int(size.y), 1))
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.size = px * 2
		vp.size_2d_override = px
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var layer := StaticLayer.new()
		layer.fv = self
		layer.snap_size = size
		layer.snap_c = C
		layer.snap_r = R
		layer.snap_ph = PH
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		vp.add_child(layer)
		add_child(vp)
		_bakes[key] = vp
	_baked.texture = _bakes[key].get_texture()

# ----------------------------------------------------------------------------------- geometry
func origin() -> Vector2:
	return FieldGeo.origin(C, PH)

func dir(angle_deg: float) -> Vector2:
	return FieldGeo.dir(angle_deg, mirrored)

func reach(angle_deg: float) -> float:
	## distance from origin to the rope along this direction
	return FieldGeo.reach(angle_deg, mirrored, C, R, PH)

func fpos(angle_deg: float, r: float) -> Vector2:
	return FieldGeo.to_point(angle_deg, r, mirrored, C, R, PH)

# ----------------------------------------------------------------------------------- state
func refresh(m: CricketMatch) -> void:
	var inn := m.cur()
	var bt: Dictionary = m.s.teams[inn.bat]
	var wt: Dictionary = m.s.teams[inn.bowl]
	bat_c1 = Color(bt.c1)
	bat_c2 = Color(bt.c2)
	fld_c1 = Color(wt.c1)
	fld_c2 = Color(wt.c2)
	if bat_c1.is_equal_approx(fld_c1) or bat_c1.get_luminance() > 0.8 and fld_c1.get_luminance() > 0.8:
		fld_c1 = Color(wt.c2)
		fld_c2 = Color(wt.c1)
	striker = bt.xi[inn.striker]
	non = bt.xi[inn.non]
	keeper = wt.xi[wt.keeper]
	bowler = wt.xi[inn.bowler] if inn.bowler >= 0 else {}
	mirrored = striker.hand == "L"
	fielders = []
	for f in m.fielders(inn):
		var p: Dictionary = wt.xi[f.xi]
		fielders.append({"pos_name": f.pos_name, "angle": f.angle, "r": f.r, "name": p.name, "no": p.no, "xi": f.xi})
	queue_redraw()

func set_edit(on: bool) -> void:
	edit_mode = on
	all_names = false
	highlight = -1
	queue_redraw()

func custom_positions() -> Array:
	var out: Array = []
	for f in fielders:
		out.append([String(f.pos_name), float(f.angle), float(f.r)])
	return out

func outside_now() -> int:
	var n := 0
	for f in fielders:
		if float(f.r) > Field.CIRCLE:
			n += 1
	return n

func _gui_input(ev: InputEvent) -> void:
	if not edit_mode:
		return
	var pt := Vector2.ZERO
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		pt = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		pt = ev.position
	else:
		return
	var rad := clampf(R * 0.052, 10.0, 24.0)
	var hit := _nearest(pt)
	if hit >= 0 and fpos(fielders[hit].angle, fielders[hit].r).distance_to(pt) <= rad * 2.2:
		highlight = hit
		queue_redraw()
		accept_event()
		return
	if highlight < 0 or highlight >= fielders.size():
		return
	var ar := FieldGeo.from_point(pt, mirrored, C, R, PH)
	fielders[highlight].angle = ar.x
	fielders[highlight].r = ar.y
	fielders[highlight].pos_name = Field.name_for(ar.x, ar.y)
	edited.emit()
	queue_redraw()
	accept_event()

func preview_field(m: CricketMatch, preset: String) -> void:
	refresh(m)
	var inn := m.cur()
	var wt: Dictionary = m.s.teams[inn.bowl]
	fielders = []
	for f in m.fielders(inn, preset):
		var p: Dictionary = wt.xi[f.xi]
		fielders.append({"pos_name": f.pos_name, "angle": f.angle, "r": f.r, "name": p.name, "no": p.no, "xi": f.xi})
	queue_redraw()

# ----------------------------------------------------------------------------------- static layer
func draw_static(c: CanvasItem, _sz: Vector2, _c: Vector2, _r: float, _ph: float) -> void:
	## Draws the scenery for a field of size _sz (centre _c, radius _r, half pitch _ph). Takes its geometry as arguments so a baked copy never depends on the live size.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# stands: deep gradient, corner floodlight pools and a thin ring of crowd
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(_sz.x, 0), _sz, Vector2(0, _sz.y)]),
		PackedColorArray([Color("0A1016"), Color("0A1016"), Color("0A1016"), Color("0A1016")]))
	var crowd_cols := [Color("2A3A4A"), Color("34475A"), Color("4A3434"), Color("324A40"), Color("5A5A40"), Color("3E3E5A"), Color("6E6248"), Color("465A6C")]
	var n := int(PI * _r * _r * 1.6 / 22.0)
	for i in n:
		var p := Vector2(rng.randf() * _sz.x, rng.randf() * _sz.y)
		var dd := p.distance_to(_c)
		if dd < _r * 1.10 or dd > _r * 1.45:
			continue
		var col: Color = crowd_cols[rng.randi() % crowd_cols.size()]
		var fade := 1.0 - (dd - _r * 1.10) / (_r * 0.35)
		c.draw_circle(p, 1.5 + rng.randf() * 1.0, Color(col.lightened(rng.randf() * 0.12), 0.35 + 0.45 * fade))
	for i in 40:
		var a2 := rng.randf() * TAU
		c.draw_circle(_c + Vector2(cos(a2), sin(a2)) * _r * (1.14 + rng.randf() * 0.25), 1.2, Color(1, 0.95, 0.8, 0.5))
	# seat tiers (dark arcs)
	for k in 3:
		c.draw_arc(_c, _r * (1.20 + k * 0.17), 0, TAU, 96, Color(0, 0, 0, 0.18), _r * 0.05, true)
	# boards
	c.draw_arc(_c, _r * 1.075, 0, TAU, 128, Color("0E2A55"), _r * 0.075, true)
	c.draw_arc(_c, _r * 1.075, 0, TAU, 128, Color(Tok.GOLD, 0.45), 2.0, true)
	var bf := Tok.font("display")
	for i in 8:
		var a := TAU * i / 8.0 + 0.3
		var pos := _c + Vector2(cos(a), sin(a)) * _r * 1.075
		c.draw_set_transform(pos, a + PI * 0.5, Vector2.ONE)
		var fs := int(maxf(_r * 0.05, 9.0))
		c.draw_string(bf, Vector2(-fs * 3.4, fs * 0.33), "CRICKET TACTIX", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Tok.GOLD, 0.9))
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# grass: concentric mowing bands
	var g1 := Color("2C8A4F")
	var g2 := Color("257A45")
	c.draw_circle(_c, _r * 1.0, g1)
	for i in 14:
		var rr := _r * (1.0 - i / 14.0)
		c.draw_circle(_c, rr, g1 if i % 2 == 0 else g2)
	# vignette
	for i in 6:
		c.draw_arc(_c, _r * (0.98 - i * 0.015), 0, TAU, 96, Color(0, 0, 0, 0.05), _r * 0.03, true)
	# 30-yard circle (dashed)
	var prev := fpos(0, Field.CIRCLE)
	for i in range(1, 121):
		var ang := i * 3.0
		var p2 := fpos(ang, Field.CIRCLE)
		if i % 2 == 0:
			c.draw_line(prev, p2, Color(1, 1, 1, 0.55), 1.6, true)
		prev = p2
	# rope
	c.draw_arc(_c, _r, 0, TAU, 128, Color("F2F4F7"), 3.0, true)
	c.draw_arc(_c, _r - 3.0, 0, TAU, 128, Color(0, 0, 0, 0.18), 2.0, true)
	# pitch
	var pw := _r * 0.085
	var pr := Rect2(_c.x - pw * 0.5, _c.y - _ph - _r * 0.03, pw, _ph * 2 + _r * 0.06)
	c.draw_rect(pr, Color("C9A96E"))
	c.draw_rect(Rect2(pr.position, Vector2(pw, pr.size.y * 0.12)), Color("B8955A"))
	c.draw_rect(Rect2(pr.position + Vector2(0, pr.size.y * 0.88), Vector2(pw, pr.size.y * 0.12)), Color("B8955A"))
	# creases
	for sgn in [-1, 1]:
		var y: float = _c.y + sgn * _ph
		c.draw_line(Vector2(_c.x - pw * 0.8, y + (sgn * -_r * 0.045 if false else 0.0)), Vector2(_c.x + pw * 0.8, y), Color(1, 1, 1, 0.9), 1.6)
		var yp: float = y - sgn * _r * 0.05
		c.draw_line(Vector2(_c.x - pw * 0.8, yp), Vector2(_c.x + pw * 0.8, yp), Color(1, 1, 1, 0.9), 1.6)
		for k in [-1, 0, 1]:
			c.draw_line(Vector2(_c.x + k * pw * 0.14, y), Vector2(_c.x + k * pw * 0.14, y + sgn * _r * 0.025), Color("F2E7C9"), 2.0)

# ----------------------------------------------------------------------------------- drawing
func _disc(p: Vector2, rad: float, c1: Color, c2: Color, no: int, ring: Color = Color(0, 0, 0, 0), scale_: float = 1.0) -> void:
	var r := rad * scale_
	draw_circle(p + Vector2(r * 0.25, r * 0.45), r * 0.95, Color(0, 0, 0, 0.28))
	if ring.a > 0.0:
		draw_circle(p, r + 3.0, ring)
	draw_circle(p, r, c2.darkened(0.1))
	draw_circle(p, r * 0.84, c1)
	var f := Tok.font("display")
	if no < 0:
		return
	var fs := maxi(int(r * 1.15), UI.FIELD_FONT)
	var tc := Tok.readable_on(c1)
	var s := str(no)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, p + Vector2(-w * 0.5, fs * 0.33), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc)

func _tag(p: Vector2, txt: String, col: Color) -> void:
	var f := Tok.font("bold")
	var fs := int(clampf(R * 0.062, float(UI.FIELD_FONT), 20.0))
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(p.x - w * 0.5 - 6, p.y - fs * 0.5, w + 12, fs + 6)
	draw_rect(r, Color(0.04, 0.07, 0.1, 0.82))
	draw_rect(Rect2(r.position, Vector2(3, r.size.y)), col)
	draw_string(f, Vector2(r.position.x + 7, r.position.y + fs), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Tok.TEXT)

func _draw() -> void:
	if fielders.is_empty() and striker.is_empty():
		return
	var off := Vector2.ZERO
	var calm := bool(Game.setting("calm"))   # accessibility: no shake, softer flashes (presentation only)
	if shake > 0.0 and not calm:
		off = Vector2(sin(anim_t * 90.0), cos(anim_t * 70.0)) * shake * 5.0
	draw_set_transform(off, 0.0, Vector2.ONE)
	var rad := clampf(R * 0.052, 10.0, 24.0)
	var a := anim
	var t := anim_t
	var has := not a.is_empty()
	# boundary glow
	if flash > 0.0:
		draw_arc(C, R, 0, TAU, 128, Color(Tok.GOLD, (0.25 if calm else 0.7) * flash), 8.0, true)
	# fielders
	var chaser := -1
	var cpos := Vector2.ZERO
	if has:
		chaser = a.chaser
	for i in fielders.size():
		var f: Dictionary = fielders[i]
		var p := fpos(f.angle, f.r)
		if has and i == chaser:
			p = p.lerp(a.chase_to, a.chase_k)
		var ring := Color(Tok.GOLD, 0.9) if i == highlight else Color(0, 0, 0, 0)
		if p.distance_to(C) < R * 0.4 and not all_names:
			_disc(p, rad, fld_c1, fld_c2, -1, ring, 0.72)   # close catchers: no number, they crowd the crease
		else:
			_disc(p, rad, fld_c1, fld_c2, f.no, ring)
		if all_names:
			var nm := Pl.short_name({"name": f.name})
			_tag(p + Vector2(0, rad + 12), nm, fld_c2)
		elif i == highlight:
			_tag(p + Vector2(0, rad + 12), ("%s  ·  %s" % [f.name, f.pos_name]) if edit_mode else String(f.name), Tok.GOLD)
	# keeper
	if not keeper.is_empty():
		var kp := C + Vector2(0, -PH - R * 0.115)
		if has and a.get("keeper_move", false):
			kp = kp.lerp(C + Vector2(0, -PH), clampf((t - a.t_contact) * 2.0, 0.0, 1.0))
		_disc(kp, rad, fld_c1, fld_c2, keeper.no)
	# batters and bowler (positions are time-dependent)
	var s_pos := C + Vector2(R * 0.02, -PH + R * 0.01)
	var n_pos := C + Vector2(R * 0.02, PH - R * 0.01)
	var b_start := C + Vector2(R * 0.0, PH + R * 0.26)
	var b_cre := C + Vector2(R * 0.0, PH + R * 0.02)
	var bw_pos := b_cre
	if has:
		var k := clampf(t / a.t_run, 0.0, 1.0)
		bw_pos = b_start.lerp(b_cre, 1.0 - pow(1.0 - k, 2.0))
		if t > a.t_release:
			bw_pos += Vector2(0, R * 0.03) * clampf((t - a.t_release) * 3.0, 0.0, 1.0)
		# running between the wickets
		var rn: int = a.get("runs_run", 0)
		if rn > 0 and t > a.t_contact + 0.2:
			var u := clampf((t - a.t_contact - 0.2) / maxf(0.35 * rn, 0.01), 0.0, 1.0)
			var swap := (rn % 2 == 1)
			var legs := float(rn) * u
			var flip := int(floor(legs)) % 2 == 1
			var frac: float = legs - floor(legs)
			var from_s := s_pos if not flip else n_pos
			var to_s := n_pos if not flip else s_pos
			var sp := from_s.lerp(to_s, frac)
			var np2 := to_s.lerp(from_s, frac)
			s_pos = sp
			n_pos = np2
			if u >= 1.0 and not swap:
				s_pos = C + Vector2(R * 0.02, -PH + R * 0.01)
				n_pos = C + Vector2(R * 0.02, PH - R * 0.01)
	if not non.is_empty():
		_disc(n_pos, rad, bat_c1, bat_c2, non.no)
	if not bowler.is_empty():
		_disc(bw_pos, rad, fld_c1, fld_c2, bowler.no, Color(1, 1, 1, 0.35))
	var swing := 0.0
	if has:
		swing = clampf(1.0 - absf(t - a.t_contact) / 0.18, 0.0, 1.0)
	if not striker.is_empty():
		var rscale := 1.0 + swing * 0.18
		_disc(s_pos, rad, bat_c1, bat_c2, striker.no, Color(Tok.GOLD, 0.95), rscale)
		# facing marker
		var ax := s_pos + Vector2(rad + 6, 0) * (-1.0 if mirrored else 1.0)
		draw_colored_polygon(PackedVector2Array([ax + Vector2(-5 if mirrored else 5, 0) * 1.0, ax + Vector2(5 if mirrored else -5, -5), ax + Vector2(5 if mirrored else -5, 5)]), Tok.GOLD)
		if swing > 0.0:
			var sw := s_pos + dir(a.get("angle", 0.0)) * rad * 2.2
			draw_line(s_pos + dir(a.get("angle", 0.0)) * rad * 1.1, sw, Color(1, 1, 1, swing), 4.0, true)
	if labels and not has:
		if not striker.is_empty():
			_tag(s_pos + Vector2(0, -rad - 14), Pl.short_name(striker), Tok.GOLD)
		if not bowler.is_empty():
			_tag(bw_pos + Vector2(0, rad + 14), Pl.short_name(bowler), fld_c1)
	elif labels and has:
		if not striker.is_empty():
			_tag(Vector2(s_pos.x, minf(s_pos.y, C.y - PH) - rad - 14), Pl.short_name(striker), Tok.GOLD)
	if has:
		_draw_ball(a, t, rad)
		_draw_fx(a, t, rad)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Presentation-only hit effects. Everything here derives from the already-resolved event; it never feeds back.
func _draw_fx(a: Dictionary, t: float, rad: float) -> void:
	# pitch dust where the ball bounces
	var t_bounce: float = a.t_release + (a.t_contact - a.t_release) * 0.62
	if t >= t_bounce and t < t_bounce + 0.35:
		var u := (t - t_bounce) / 0.35
		for k in 5:
			var ang := -PI * 0.5 + (k - 2) * 0.55
			draw_circle(a.p_pitch + Vector2(cos(ang), sin(ang)) * (4.0 + u * 14.0), 2.4 * (1.0 - u), Color(0.82, 0.72, 0.5, 0.55 * (1.0 - u)))
	if t < a.t_contact:
		return
	var big: int = a.get("big", 0)
	var u2: float = clampf((t - a.t_contact) / 0.4, 0.0, 1.0)
	var col := Tok.GOLD_LIGHT if big != 2 else Tok.GREEN_LIGHT
	if a.get("wicket", false):
		col = Tok.DANGER
	# bat impact: expanding ring and sparks
	if u2 < 1.0 and (big > 0 or a.get("wicket", false) or a.get("runs_run", 0) >= 2):
		var n := 10 if big > 0 else 6
		for k in n:
			var ang := TAU * k / n + 0.3
			var d := (6.0 + u2 * (46.0 if big > 0 else 26.0))
			draw_line(a.p_bat + Vector2(cos(ang), sin(ang)) * d * 0.6, a.p_bat + Vector2(cos(ang), sin(ang)) * d, Color(col, 1.0 - u2), 3.0 if big > 0 else 2.0, true)
		draw_arc(a.p_bat, 8.0 + u2 * 40.0, 0, TAU, 28, Color(col, 0.8 * (1.0 - u2)), 3.0, true)
	# boundary arrival: burst at the rope
	if big > 0 and a.get("show_after", false):
		var te: float = a.t_contact + a.t_after
		if t >= te and t < te + 0.5:
			var u3 := (t - te) / 0.5
			for k in 12:
				var ang2 := TAU * k / 12.0
				draw_line(a.p_end + Vector2(cos(ang2), sin(ang2)) * (8.0 + u3 * 30.0), a.p_end + Vector2(cos(ang2), sin(ang2)) * (14.0 + u3 * 44.0), Color(Tok.GOLD, 1.0 - u3), 3.0, true)
	# striker celebration pulse after a boundary or a wicket for the fielding side
	if big > 0 and t > a.t_contact + 0.25 and t < a.t_contact + 1.1:
		var u4: float = (t - a.t_contact - 0.25) / 0.85
		draw_arc(C + Vector2(R * 0.02, -PH + R * 0.01), rad * (1.6 + u4 * 1.8), 0, TAU, 28, Color(Tok.GOLD, 0.7 * (1.0 - u4)), 3.0, true)
	# wicket: red edge pulse
	if a.get("wicket", false) and t < a.t_contact + 0.8:
		var u5: float = (t - a.t_contact) / 0.8
		draw_arc(C, R * 1.0, 0, TAU, 96, Color(Tok.DANGER, 0.55 * (1.0 - u5)), 10.0, true)

func _draw_ball(a: Dictionary, t: float, rad: float) -> void:
	var br := maxf(R * 0.026, 5.5)   # readable at phone size
	var pos := Vector2.ZERO
	var h := 0.0
	var vis := false
	var trail: Array = []
	if t >= a.t_release and t < a.t_contact:
		var s: float = (t - a.t_release) / (a.t_contact - a.t_release)
		var bounce := 0.62
		if s < bounce:
			var u: float = s / bounce
			pos = a.p_rel.lerp(a.p_pitch, u)
			h = 0.9 * (1.0 - u * u) + 0.05
		else:
			var u2: float = (s - bounce) / (1.0 - bounce)
			pos = a.p_pitch.lerp(a.p_bat, u2)
			h = 0.45 * sin(PI * u2 * 0.7) + 0.02
		vis = true
		for k in 4:
			var sk := maxf(s - (k + 1) * 0.04, 0.0)
			var tp: Vector2 = a.p_rel.lerp(a.p_pitch, minf(sk / bounce, 1.0)) if sk < bounce else a.p_pitch.lerp(a.p_bat, (sk - bounce) / (1.0 - bounce))
			trail.append(tp)
	elif t >= a.t_contact and a.show_after:
		var u3 := clampf((t - a.t_contact) / a.t_after, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u3, 2.2)
		pos = a.p_bat.lerp(a.p_end, e)
		if a.aerial:
			h = sin(PI * u3) * a.arc + 0.05
		vis = true
		var nk := 14 if a.get("big", 0) > 0 else 5
		for k in nk:
			var uk := maxf(u3 - (k + 1) * 0.025, 0.0)
			trail.append(a.p_bat.lerp(a.p_end, 1.0 - pow(1.0 - uk, 2.2)))
		if u3 >= 1.0 and a.get("fade_end", false):
			vis = false
	elif t < a.t_release:
		return
	if not vis:
		return
	if a.get("big", 0) > 0 and t >= a.t_contact and trail.size() > 1:
		# tapering ribbon behind a boundary shot: reads as speed and shows the line of the shot
		var rc: Color = Game.trail_color() if a.big == 1 else Tok.GREEN_LIGHT
		var prev: Vector2 = pos
		for i in trail.size():
			var f := 1.0 - float(i) / trail.size()
			draw_line(prev, trail[i], Color(rc, 0.75 * f), maxf(br * 1.8 * f, 1.0), true)
			prev = trail[i]
	else:
		for i in trail.size():
			draw_circle(trail[i], br * (1.0 - i * 0.14), Color(1, 1, 1, 0.38 - i * 0.07))
	draw_circle(pos + Vector2(h * R * 0.05, h * R * 0.09 + br * 0.4), br * 0.9, Color(0, 0, 0, 0.3))
	var bp := pos - Vector2(0, h * R * 0.07)
	draw_circle(bp, br * (1.0 + h * 0.5) + 3.0, Color(1, 1, 1, 0.28))   # halo so the ball never disappears into the stripes
	draw_circle(bp, br * (1.0 + h * 0.5), Color("D32F2F"))
	draw_arc(bp, br * (1.0 + h * 0.5) * 0.7, 0.4, 2.7, 8, Color(1, 1, 1, 0.8), 1.0)
	# wicket / impact effects
	if t >= a.t_contact and a.get("hit_stumps", false):
		var u4 := clampf((t - a.t_contact) / 0.5, 0.0, 1.0)
		var sp: Vector2 = a.p_stumps
		for k in 3:
			var ang := (k - 1) * 0.5 + (u4 * (k - 1) * 0.9)
			var sd := Vector2(sin(ang), -cos(ang)) * (8.0 + u4 * 16.0)
			draw_line(sp, sp + sd * (1.0 if a.stump_end_top else -1.0), Color(0.96, 0.9, 0.78, 1.0 - u4 * 0.5), 3.0)
		draw_arc(sp, 10.0 + u4 * 30.0, 0, TAU, 24, Color(Tok.DANGER, 1.0 - u4), 3.0)

# ----------------------------------------------------------------------------------- animation
static var debug_freeze := -1.0   # dev screenshots only: hold the animation at this fraction of its length

func play(ev: Dictionary, speed: float) -> void:
	## Presents an ALREADY RESOLVED event. Nothing here can change the result.
	if _tween and _tween.is_running():
		_tween.kill()
	anim = _build(ev)
	flash = 0.0
	shake = 0.0
	if debug_freeze >= 0.0:
		if OS.get_environment("FORCEBIG") != "":
			anim["big"] = int(OS.get_environment("FORCEBIG"))
			anim["aerial"] = true
		anim_t = anim.dur * debug_freeze
		_set_t(anim_t)
		return
	if speed <= 0.0:
		anim_t = anim.dur
		anim = {}
		queue_redraw()
		anim_done.emit.call_deferred()
		return
	anim_t = 0.0
	_tween = create_tween()
	# Hit-stop: a brief freeze on the moment of contact for sixes, fours and wickets. Presentation only.
	var hold := 0.0
	if anim.get("wicket", false):
		hold = 0.16
	elif int(anim.get("big", 0)) == 2:
		hold = 0.13
	elif int(anim.get("big", 0)) == 1:
		hold = 0.08
	if hold > 0.0 and anim.t_contact < anim.dur:
		var tc: float = anim.t_contact + 0.02
		_tween.tween_method(_set_t, 0.0, tc, tc / speed)
		_tween.tween_interval(hold)
		_tween.tween_method(_set_t, tc, anim.dur, (anim.dur - tc) / speed)
	else:
		_tween.tween_method(_set_t, 0.0, anim.dur, anim.dur / speed)
	_tween.tween_callback(_finish)

func skip() -> void:
	if _tween and _tween.is_running():
		_tween.kill()
		_finish()

func _set_t(v: float) -> void:
	anim_t = v
	var a := anim
	if a.is_empty():
		return
	if a.get("big", 0) > 0 and v > a.t_contact:
		var u: float = (v - a.t_contact) / maxf(a.t_after, 0.01)
		flash = clampf(1.0 - u, 0.0, 1.0) if a.big == 1 else clampf(sin(PI * clampf(u * 1.3, 0.0, 1.0)), 0.0, 1.0)
	if a.get("wicket", false) and v > a.t_contact and v < a.t_contact + 0.45:
		shake = 1.0 - (v - a.t_contact) / 0.45
	else:
		shake = 0.0
	queue_redraw()

func _finish() -> void:
	anim = {}
	flash = 0.0
	shake = 0.0
	queue_redraw()
	anim_done.emit()

func _build(ev: Dictionary) -> Dictionary:
	var a := {}
	var T_run := 0.45
	var T_fl := 0.45
	a["t_run"] = T_run
	a["t_release"] = T_run
	a["t_contact"] = T_run + T_fl
	var line_off: float = {"off": -R * 0.025, "leg": R * 0.03, "stumps": 0.0}.get(ev.line, 0.0)
	var wide: bool = ev.extra == "wide"
	if wide:
		line_off = R * 0.16 * (1 if ev.line == "leg" else -1)
	var blen: float = {"yorker": 0.015, "full": 0.07, "good": 0.13, "short": 0.23, "bouncer": 0.31, "slower": 0.11, "stock": 0.12,
		"topspinner": 0.12, "googly": 0.11, "flipper": 0.07, "slider": 0.09, "arm_ball": 0.1}.get(ev.dtype, 0.12)
	var yb: float = C.y - PH
	var yw: float = C.y + PH
	a["p_rel"] = Vector2(C.x + line_off * 0.3, yw - R * 0.02)
	a["p_pitch"] = Vector2(C.x + line_off, yb + R * (blen + 0.04))
	a["p_bat"] = Vector2(C.x + line_off + R * 0.01, yb + R * 0.035)
	a["angle"] = ev.angle
	a["keeper_move"] = false
	a["runs_run"] = 0
	a["show_after"] = true
	a["aerial"] = false
	a["arc"] = 0.0
	a["big"] = 0
	a["chaser"] = -1
	a["chase_to"] = Vector2.ZERO
	a["chase_k"] = 0.0
	a["wicket"] = false
	a["fade_end"] = false
	var after := 0.6
	var end_p: Vector2 = a.p_bat
	var kind: String = ev.kind
	var d: float = ev.dist
	if wide:
		a["t_after"] = 0.5
		a["show_after"] = true
		end_p = a.p_bat + Vector2(line_off * 1.5, -R * 0.2)
		a["p_end"] = end_p
		a["dur"] = a.t_contact + 0.5 + 0.4
		return a
	var wk: Dictionary = ev.wicket
	if not wk.is_empty():
		a["wicket"] = true
		match wk.kind:
			"bowled", "lbw", "hit_wicket":
				a["hit_stumps"] = wk.kind != "lbw"
				a["p_stumps"] = Vector2(C.x, yb - R * 0.005)
				a["stump_end_top"] = true
				end_p = Vector2(C.x, yb - R * 0.12)
				after = 0.55
				a["aerial"] = false
			"caught_behind", "stumped":
				a["keeper_move"] = true
				end_p = Vector2(C.x + R * 0.01, yb - R * 0.115)
				after = 0.45
				if wk.kind == "stumped":
					a["hit_stumps"] = true
					a["p_stumps"] = Vector2(C.x, yb - R * 0.005)
					a["stump_end_top"] = true
			"caught":
				var target := fpos(wk.get("angle_f", ev.angle), d)
				end_p = target
				var best := -1
				var bd := 1e9
				for i in fielders.size():
					var dd: float = fpos(fielders[i].angle, fielders[i].r).distance_to(target)
					if dd < bd:
						bd = dd
						best = i
				a["chaser"] = best
				a["chase_to"] = target
				a["chase_k"] = 1.0
				a["aerial"] = true
				a["arc"] = 2.2
				after = 0.95
				a["fade_end"] = false
			"run_out":
				end_p = origin() + Vector2(0, R * 0.02)
				a["hit_stumps"] = true
				a["p_stumps"] = Vector2(C.x, yw)
				a["stump_end_top"] = false
				a["runs_run"] = 1
				var tgt := fpos(ev.angle, clampf(d, 0.3, 0.7))
				end_p = Vector2(C.x, yw)
				a["p_bat"] = a.p_bat
				after = 1.1
		a["t_after"] = after
		a["p_end"] = end_p
		a["dur"] = a.t_contact + after + 0.55
		return a
	var target2 := fpos(ev.angle, d)
	match kind:
		"four":
			after = 0.95
			a["big"] = 1
			target2 = fpos(ev.angle, 1.02)
			a["chaser"] = _nearest(target2)
			a["chase_to"] = target2
			a["chase_k"] = 0.85
		"six":
			after = 1.25
			a["big"] = 2
			a["aerial"] = true
			a["arc"] = 3.4
			target2 = fpos(ev.angle, 1.22)
			a["chaser"] = _nearest(target2)
			a["chase_to"] = target2
			a["chase_k"] = 0.45
		"run":
			after = 0.8
			a["runs_run"] = int(ev.bat_runs)
			a["chaser"] = _nearest(target2)
			a["chase_to"] = target2
			a["chase_k"] = 1.0
		_:
			after = 0.45
			a["chaser"] = _nearest(target2)
			a["chase_to"] = target2
			a["chase_k"] = 1.0
			if ev.bye > 0 or ev.legbye > 0:
				a["runs_run"] = 1
				target2 = Vector2(C.x, yb - R * 0.2)
	a["t_after"] = after
	a["p_end"] = target2
	a["dur"] = a.t_contact + after + 0.35
	return a

func _nearest(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for i in fielders.size():
		var dd: float = fpos(fielders[i].angle, fielders[i].r).distance_to(p)
		if dd < bd:
			bd = dd
			best = i
	return best

