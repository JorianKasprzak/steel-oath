extends Node3D

var yaw := -PI * 0.5
var pitch := -0.16
var distance := 3.55
var sensitivity := 0.0022
var trauma := 0.0
var _shake_t := 0.0

@onready var camera: Camera3D = $Camera3D

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func decay_trauma(delta: float) -> void:
	trauma = max(0.0, trauma - delta * 2.6)
	_shake_t += delta

func add_look(relative: Vector2) -> void:
	yaw -= relative.x * sensitivity
	pitch = clampf(pitch - relative.y * sensitivity, -0.8, 0.55)

func aim_direction() -> Vector3:
	return -camera.global_transform.basis.z

func follow(target: Vector3, ads: bool, delta: float) -> void:
	var wanted := 3.7 if ads else 5.25
	distance = lerpf(distance, wanted, 1.0 - exp(-12.0 * delta))
	global_position = target + Vector3(0, 1.45, 0)
	rotation = Vector3(pitch, yaw, 0)
	camera.position = Vector3(0.95, 0.38, distance)
	camera.fov = lerpf(camera.fov, 52.0 if ads else 64.0, 1.0 - exp(-10.0 * delta))
	var mag := trauma * trauma
	var ox := sin(_shake_t * 48.0) * 0.18 * mag
	var oy := cos(_shake_t * 37.0) * 0.11 * mag
	camera.position.x += ox
	camera.position.y += oy
	camera.rotation = Vector3(oy * 0.4, 0.0, -ox * 0.28)
	_pull_in()

func _pull_in() -> void:
	var world := get_world_3d()
	if world == null:
		return
	var from := global_position
	var to := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var stop: Vector3 = hit.position
	var dist := from.distance_to(stop) - 0.28
	camera.position.z = clampf(dist, 2.3, distance)
