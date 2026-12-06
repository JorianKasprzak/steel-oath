class_name Space
extends RefCounted

## Yaw matches Godot's Basis(Vector3.UP, yaw): yaw 0 looks down -Z.

static func forward(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)

static func right(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(1, 0, 0)

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func yaw_toward(from: Vector3, to: Vector3) -> float:
	var d := flat(to - from)
	if d.length_squared() < 0.000001:
		return 0.0
	# forward(yaw) = (-sin yaw, 0, -cos yaw)
	return atan2(-d.x, -d.z)

static func xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
