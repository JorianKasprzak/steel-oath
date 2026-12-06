extends Node3D

var yaw := -PI * 0.5
var pitch := -0.16
var distance := 3.55
var sensitivity := 0.0022

@onready var camera: Camera3D = $Camera3D

func add_look(relative: Vector2) -> void:
	yaw -= relative.x * sensitivity
	pitch = clampf(pitch - relative.y * sensitivity, -0.8, 0.55)

func aim_direction() -> Vector3:
	return -camera.global_transform.basis.z

func follow(target: Vector3, ads: bool, delta: float) -> void:
	var wanted := 3.35 if ads else 4.6
	distance = lerpf(distance, wanted, 1.0 - exp(-12.0 * delta))
	global_position = target + Vector3(0, 1.45, 0)
	rotation = Vector3(pitch, yaw, 0)
	camera.position = Vector3(0.82, 0.32, distance)
	camera.fov = lerpf(camera.fov, 55.0 if ads else 66.0, 1.0 - exp(-10.0 * delta))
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
