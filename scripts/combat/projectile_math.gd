class_name ProjectileMath
extends RefCounted

## Analytic ballistic motion. The sim samples this at a fixed tick so drop is deterministic.

static func position_at(origin: Vector3, initial_velocity: Vector3, gravity: float, time: float) -> Vector3:
	var accel := Vector3(0, -gravity, 0)
	return origin + initial_velocity * time + accel * (0.5 * time * time)

static func velocity_at(initial_velocity: Vector3, gravity: float, time: float) -> Vector3:
	return initial_velocity + Vector3(0, -gravity, 0) * time

## Low-arc shot that passes through `target` at speed `speed` under constant gravity.
## Returns Vector3.ZERO when the target is out of range for that speed.
static func ballistic_velocity(origin: Vector3, target: Vector3, speed: float, gravity: float) -> Vector3:
	var diff := target - origin
	var dxz := Vector2(diff.x, diff.z).length()
	if dxz < 0.05:
		return Vector3(0, speed, 0)
	var dy := diff.y
	var v2 := speed * speed
	var disc := v2 * v2 - gravity * (gravity * dxz * dxz + 2.0 * dy * v2)
	if disc < 0.0:
		return Vector3.ZERO
	var theta := atan((v2 - sqrt(disc)) / (gravity * dxz))
	var dir_xz := Vector3(diff.x, 0, diff.z).normalized()
	return dir_xz * (cos(theta) * speed) + Vector3.UP * (sin(theta) * speed)

static func ground_aim(origin: Vector3, dir: Vector3, max_range: float) -> Vector3:
	var d := dir.normalized()
	if d.length_squared() < 0.0001:
		d = Vector3(0, 0, -1)
	if d.y >= -0.02:
		var flat := Vector3(d.x, 0, d.z)
		if flat.length_squared() < 0.0001:
			flat = Vector3(0, 0, -1)
		return origin + flat.normalized() * max_range
	var t := -origin.y / d.y
	t = clampf(t, 0.5, max_range)
	var point := origin + d * t
	point.y = 0.0
	return point
