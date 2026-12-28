class_name FieldGeo
extends RefCounted
## The picture's geometry, kept apart from drawing so it can be tested: where a batter-relative (angle, distance) lands on screen and back.
## angle 0 = straight towards the bowler, negative = off side for a right-hander; r is 0 at the batter and 1 at the rope along that direction.

static func origin(c: Vector2, ph: float) -> Vector2:
	return c + Vector2(0, -ph)

static func dir(angle_deg: float, mirrored: bool) -> Vector2:
	var a := deg_to_rad(angle_deg)
	return Vector2(-sin(a) if mirrored else sin(a), cos(a))

static func reach(angle_deg: float, mirrored: bool, c: Vector2, rr: float, ph: float) -> float:
	var o := origin(c, ph) - c
	var d := dir(angle_deg, mirrored)
	var b := o.dot(d)
	return -b + sqrt(maxf(b * b - (o.length_squared() - rr * rr), 0.0))

static func to_point(angle_deg: float, r: float, mirrored: bool, c: Vector2, rr: float, ph: float) -> Vector2:
	return origin(c, ph) + dir(angle_deg, mirrored) * reach(angle_deg, mirrored, c, rr, ph) * r

static func from_point(p: Vector2, mirrored: bool, c: Vector2, rr: float, ph: float) -> Vector2:
	## Returns Vector2(angle in degrees, r).
	var v := p - origin(c, ph)
	var sx := -1.0 if mirrored else 1.0
	var a := rad_to_deg(atan2(v.x * sx, v.y))
	return Vector2(a, clampf(v.length() / maxf(reach(a, mirrored, c, rr, ph), 1.0), 0.08, 0.98))
