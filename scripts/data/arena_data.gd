class_name ArenaData
extends Resource

@export var id: String = "the_circle"
@export var display_name: String = "The Circle"
@export var half_extent: float = 10.0
@export var spawn_a: Vector3 = Vector3(-6, 0, 0)
@export var spawn_b: Vector3 = Vector3(6, 0, 0)
@export var yaw_a: float = 0.0
@export var yaw_b: float = PI
@export var pillar_points: PackedVector2Array = PackedVector2Array()
@export var pillar_radius: float = 0.55
