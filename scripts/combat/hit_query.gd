class_name HitQuery
extends RefCounted

static func sector_hits(origin: Vector3, yaw: float, reach: float, arc_deg: float, target: Vector3, target_radius: float) -> bool:
	var flat := Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	var dist := flat.length()
	if dist > reach + target_radius:
		return false
	if dist <= target_radius + 0.05:
		return true
	var fwd := Space.forward(yaw)
	var ang := rad_to_deg(fwd.angle_to(flat / dist))
	var pad := rad_to_deg(atan(target_radius / max(dist, 0.001)))
	return ang <= arc_deg * 0.5 + pad

static func segment_vs_sphere(a: Vector3, b: Vector3, center: Vector3, radius: float) -> bool:
	var closest := _closest_on_segment(a, b, center)
	return closest.distance_squared_to(center) <= radius * radius

static func segment_vs_capsule(a: Vector3, b: Vector3, base: Vector3, height: float, radius: float) -> bool:
	# Vertical capsule. Test the segment against the axis, then expand by radius.
	var a_axis := base
	var b_axis := base + Vector3(0, height, 0)
	var best := _segment_segment_distance(a, b, a_axis, b_axis)
	return best <= radius

## Returns "head", "body", or "" along the swept segment. Head wins when both overlap.
static func body_part(prev: Vector3, curr: Vector3, target_pos: Vector3, tuning: Tuning) -> String:
	var head := target_pos + Vector3(0, tuning.head_height, 0)
	if segment_vs_sphere(prev, curr, head, tuning.head_radius):
		return "head"
	var base := target_pos + Vector3(0, tuning.body_bottom, 0)
	if segment_vs_capsule(prev, curr, base, tuning.body_height, tuning.body_radius):
		return "body"
	return ""

static func hits_pillar(prev: Vector3, curr: Vector3, pillars: PackedVector2Array, radius: float) -> bool:
	for i in range(pillars.size()):
		var p: Vector2 = pillars[i]
		var foot := Vector3(p.x, 0.4, p.y)
		if segment_vs_capsule(prev, curr, foot, 3.0, radius):
			return true
	return false

static func los_clear(from: Vector3, to: Vector3, pillars: PackedVector2Array, radius: float) -> bool:
	return not hits_pillar(from, to, pillars, radius)

static func _closest_on_segment(a: Vector3, b: Vector3, point: Vector3) -> Vector3:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 0.0000001:
		return a
	var t := clampf((point - a).dot(ab) / denom, 0.0, 1.0)
	return a + ab * t

static func _segment_segment_distance(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	# Sampled distance. Fixed sample count keeps the test deterministic and cheap.
	var best := INF
	for i in range(9):
		var t := float(i) / 8.0
		var point := p1.lerp(q1, t)
		var closest := _closest_on_segment(p2, q2, point)
		best = min(best, point.distance_to(closest))
	return best
