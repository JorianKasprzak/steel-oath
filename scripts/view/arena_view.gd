extends Node3D

## Courtyard built from KayKit dungeon pieces. Collision stays on the same
## wall line and pillar radius the camera already used, so the sim is unchanged.

const DUNGEON := "res://assets/models/dungeon/%s.glb"

var _cache: Dictionary = {}

func build(data: GameData) -> void:
	for child in get_children():
		child.free()
	_ground_disc()
	_floor()
	_walls()
	_pillars(data)
	_dressing()
	_ring()
	_pad(data.arena.spawn_a, Palette.PLAYER)
	_pad(data.arena.spawn_b, Palette.ENEMY)
	_collision_shell(data)

func _scene(name: String) -> PackedScene:
	if _cache.has(name):
		return _cache[name]
	var path := DUNGEON % name
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		packed = load(path)
	_cache[name] = packed
	return packed

func _place(name: String, at: Vector3, yaw: float = 0.0, scale: float = 1.0) -> Node3D:
	var packed := _scene(name)
	if packed == null:
		return null
	var node := packed.instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale
	add_child(node)
	return node

func _ground_disc() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(48, 0.2, 48)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.2, 0.17)
	mat.roughness = 1.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(0, -0.18, 0)
	add_child(node)

func _floor() -> void:
	# 4 m tiles. Centers from -14 to 14 cover the courtyard and a margin past the walls.
	for ix in range(-4, 4):
		for iz in range(-4, 4):
			var outer := absi(ix) >= 3 or absi(iz) >= 3
			var rocks := outer and (ix + iz) % 2 == 0
			var name := "floor_tile_large_rocks" if rocks else "floor_tile_large"
			_place(name, Vector3(ix * 4 + 2, -0.05, iz * 4 + 2))

func _walls() -> void:
	var along := [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]
	for i in along.size():
		var x: float = along[i]
		var north := "wall_cracked" if i == 2 else "wall"
		var south := "wall_broken" if i == 4 else "wall"
		_place(north, Vector3(x, 0.0, -11.6))
		_place(south, Vector3(x, 0.0, 11.6), PI)
		var east := "wall_pillar" if i == 1 or i == 4 else "wall"
		var west := "wall_cracked" if i == 3 else "wall"
		_place(east, Vector3(11.6, 0.0, x), PI * 0.5)
		_place(west, Vector3(-11.6, 0.0, x), -PI * 0.5)
	_place("wall_corner", Vector3(11.6, 0.0, -11.6), 0.0)
	_place("wall_corner", Vector3(11.6, 0.0, 11.6), PI * 0.5)
	_place("wall_corner", Vector3(-11.6, 0.0, 11.6), PI)
	_place("wall_corner", Vector3(-11.6, 0.0, -11.6), -PI * 0.5)

func _pillars(data: GameData) -> void:
	var arena := data.arena
	for i in arena.pillar_points.size():
		var p: Vector2 = arena.pillar_points[i]
		# Authored pillar is 1.5 m across and 4 m tall. Scale it to the sim radius.
		var scale := (arena.pillar_radius * 2.0) / 1.5
		_place("pillar", Vector3(p.x, 0.0, p.y), float(i) * 0.7, scale)

func _dressing() -> void:
	_place("barrel_large", Vector3(9.7, 0.0, 8.4), 0.4)
	_place("barrel_small", Vector3(10.15, 0.0, 7.55), 1.2)
	_place("barrel_small_stack", Vector3(-9.85, 0.0, -7.9), 0.8)
	_place("crates_stacked", Vector3(8.9, 0.0, -9.5), 0.3)
	_place("crates_stacked", Vector3(-8.6, 0.0, 9.4), 2.1)
	_place("chest", Vector3(-10.05, 0.0, 6.4), -0.4)
	_place("barrier_column", Vector3(10.35, 0.0, -6.2), PI * 0.5)
	_place("barrier_column", Vector3(-10.35, 0.0, 6.2), PI * 0.5)
	_place("banner_red", Vector3(0.0, 0.0, -11.05), 0.0)
	_place("banner_blue", Vector3(0.0, 0.0, 11.05), PI)
	_place("banner_shield_red", Vector3(11.05, 0.0, 0.0), PI * 0.5)
	for corner in [Vector3(9.4, 0.0, 9.4), Vector3(-9.4, 0.0, 9.4), Vector3(9.4, 0.0, -9.4), Vector3(-9.4, 0.0, -9.4)]:
		_place("torch_mounted", corner + Vector3(0, 1.35, 0), atan2(corner.x, corner.z))
		var light := OmniLight3D.new()
		light.position = corner + Vector3(0, 1.7, 0)
		light.light_color = Color(1.0, 0.62, 0.28)
		light.light_energy = 0.85
		light.omni_range = 6.5
		light.shadow_enabled = false
		add_child(light)

func _ring() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 6.2
	mesh.outer_radius = 6.48
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.36, 0.2)
	mat.emission_enabled = true
	mat.emission = Palette.GOLD * 0.18
	mat.metallic = 0.6
	mat.roughness = 0.45
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(0, 0.035, 0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _pad(at: Vector3, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.72
	mesh.bottom_radius = 0.78
	mesh.height = 0.03
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.45)
	mat.emission_enabled = true
	mat.emission = color * 0.25
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(at.x, 0.03, at.z)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _collision_shell(data: GameData) -> void:
	_solid_box(Vector3(28, 0.4, 28), Vector3(0, -0.2, 0))
	# Tall enough that the over-shoulder camera pulls in instead of entering the stone.
	for z in [-11.6, 11.6]:
		_solid_box(Vector3(24.5, 4.2, 1.05), Vector3(0, 2.1, z))
	for x in [-11.6, 11.6]:
		_solid_box(Vector3(1.05, 4.2, 24.5), Vector3(x, 2.1, 0))
	for i in data.arena.pillar_points.size():
		var p: Vector2 = data.arena.pillar_points[i]
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = data.arena.pillar_radius
		cyl.height = 3.2
		shape.shape = cyl
		shape.position.y = 1.6
		body.position = Vector3(p.x, 0, p.y)
		body.add_child(shape)
		add_child(body)

func _solid_box(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)
