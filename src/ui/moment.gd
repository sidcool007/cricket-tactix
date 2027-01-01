class_name Moment
extends Control
## A big-moment banner for the match screen: a slanted team-colour band slides across the ground, the headline slams in, a second line names who and how.
## Purely presentational: it is built from an event the engine has already resolved, never changes state, and frees itself (skipping or speeding up play cannot leave it behind).

var title := ""
var sub := ""
var band_col := Color("D8B45A")
var text_col := Color.WHITE
var edge_col := Color.WHITE
var title_size := 92
var _t := 0.0                 # 0..1 progress of the band sliding in, then out
var _k := 0.0                 # title scale (overshoot)
var _a := 0.0                 # overall alpha

static func show_on(host: Control, title_text: String, sub_text: String, band: Color, text: Color, title_px: int = 92, hold: float = 0.7, shake_target: Control = null, shake: float = 0.0) -> Moment:
	var mo := Moment.new()
	mo.title = title_text
	mo.sub = sub_text
	mo.band_col = band
	mo.text_col = text
	mo.edge_col = band.lightened(0.45)
	mo.title_size = title_px
	mo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mo.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(mo)
	var tw := mo.create_tween()
	tw.tween_property(mo, "_t", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mo, "_a", 1.0, 0.08)
	tw.parallel().tween_property(mo, "_k", 1.0, 0.24).from(0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(mo, "_a", 0.0, 0.22)
	tw.tween_callback(mo.queue_free)
	if shake_target != null and shake > 0.0:
		var home := shake_target.position
		var st := mo.create_tween()
		for i in 6:
			var amp := shake * (1.0 - float(i) / 6.0)
			st.tween_property(shake_target, "position", home + Vector2(randf_range(-amp, amp), randf_range(-amp, amp)), 0.035)
		st.tween_property(shake_target, "position", home, 0.04)
	return mo

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if _a <= 0.01:
		return
	var w := size.x
	var h := size.y
	var bh := clampf(h * 0.40, 120.0, 190.0)
	var cy := h * 0.42
	var x0 := -w * (1.0 - _t)                       # the band slides in from the left
	var slant := bh * 0.35
	var pts := PackedVector2Array([Vector2(x0 - slant, cy - bh * 0.5), Vector2(x0 + w + slant, cy - bh * 0.5), Vector2(x0 + w - slant, cy + bh * 0.5), Vector2(x0 - slant * 3.0, cy + bh * 0.5)])
	draw_colored_polygon(pts, Color(band_col, 0.9 * _a))
	# edge lines top and bottom: broadcast-graphics trim
	draw_line(pts[0], pts[1], Color(edge_col, _a), 4.0, true)
	draw_line(pts[3], pts[2], Color(edge_col, _a * 0.7), 2.0, true)
	var f := Tok.font("display")
	var fs := int(float(title_size) * lerpf(0.9, 1.0, _k))
	var tw_ := f.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var ty := cy + float(fs) * 0.18 - (14.0 if sub != "" else 0.0)
	var tx := (w - tw_) * 0.5 + x0 * 0.35
	draw_string_outline(f, Vector2(tx, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 10, Color(0, 0, 0, 0.55 * _a))
	draw_string(f, Vector2(tx, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(text_col, _a))
	if sub != "":
		var f2 := Tok.font("cond")
		var fs2 := 26
		var sw := f2.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, fs2).x
		draw_string(f2, Vector2((w - sw) * 0.5 + x0 * 0.35, ty + 40.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(text_col, 0.95 * _a))
