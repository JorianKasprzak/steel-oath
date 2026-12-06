extends Node3D

func build(data: GameData) -> void:
	for child in get_children():
		child.free()
	var arena := data.arena
	_body(BoxMesh.new(), Vector3(24, 0.5, 24), Vector3(0, -0.25, 0), Palette.FLOOR, true)
	_ring()
	var wall_h := 1.35
	var wall_y := wall_h * 0.5
	_body(BoxMesh.new(), Vector3(24, wall_h, 0.5), Vector3(0, wall_y, -11.2), Palette.WALL, true)
	_body(BoxMesh.new(), Vector3(24, wall_h, 0.5), Vector3(0, wall_y, 11.2), Palette.WALL, true)
	_body(BoxMesh.new(), Vector3(0.5, wall_h, 24), Vector3(-11.2, wall_y, 0), Palette.WALL, true)
	_body(BoxMesh.new(), Vector3(0.5, wall_h, 24), Vector3(11.2, wall_y, 0), Palette.WALL, true)
	for i in arena.pillar_points.size():
		var p: Vector2 = arena.pillar_points[i]
		var mesh := CylinderMesh.new()
		mesh.top_radius = arena.pillar_radius
		mesh.bottom_radius = arena.pillar_radius + 0.06
		mesh.height = 2.8
		_body(mesh, Vector3.ONE, Vector3(p.x, 1.4, p.y), Palette.STONE, true)
		var cap := CylinderMesh.new()
		cap.top_radius = arena.pillar_radius + 0.12
		cap.bottom_radius = arena.pillar_radius + 0.12
		cap.height = 0.18
		_body(cap, Vector3.ONE, Vector3(p.x, 2.85, p.y), Palette.GOLD, false)
	_pad(arena.spawn_a, Palette.PLAYER)
	_pad(arena.spawn_b, Palette.ENEMY)
	for corner in [Vector3(9.2, 0, 9.2), Vector3(-9.2, 0, 9.2), Vector3(9.2, 0, -9.2), Vector3(-9.2, 0, -9.2)]:
		_brazier(corner)

func _ring() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 6.15
	mesh.outer_radius = 6.55
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.GOLD
	mat.emission_enabled = true
	mat.emission = Palette.GOLD * 0.25
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(0, 0.03, 0)
	add_child(node)

func _pad(at: Vector3, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.85
	mesh.bottom_radius = 0.85
	mesh.height = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color * 0.35
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = Vector3(at.x, 0.04, at.z)
	add_child(node)

func _brazier(at: Vector3) -> void:
	var stand := CylinderMesh.new()
	stand.top_radius = 0.18
	stand.bottom_radius = 0.24
	stand.height = 0.7
	_body(stand, Vector3.ONE, at + Vector3(0, 0.35, 0), Palette.WOOD, false)
	var flame := SphereMesh.new()
	flame.radius = 0.22
	flame.height = 0.44
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.45, 0.1)
	mat.emission_energy_multiplier = 3.0
	var node := MeshInstance3D.new()
	node.mesh = flame
	node.material_override = mat
	node.position = at + Vector3(0, 0.85, 0)
	add_child(node)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.6, 0.25)
	light.light_energy = 0.6
	light.omni_range = 4.5
	light.position = node.position
	add_child(light)

func _body(mesh: Mesh, size: Vector3, at: Vector3, color: Color, solid: bool) -> void:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = mat
	visual.position = at
	add_child(visual)
	if not solid:
		return
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := mesh.create_trimesh_shape()
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)
