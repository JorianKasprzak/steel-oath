extends Node3D

var camera: Camera3D
var layer: CanvasLayer
var floaters: Array = []
var arrows: Array = []
var arrow_mesh: BoxMesh

func setup(cam: Camera3D) -> void:
	camera = cam
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	arrow_mesh = BoxMesh.new()
	arrow_mesh.size = Vector3(0.04, 0.04, 0.55)

func spawn_number(text: String, world: Vector3, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", color)
	label.position = _project(world)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	floaters.append({"label": label, "pos": world, "life": 0.85, "vy": 28.0})

func sync_arrows(projectiles: Array) -> void:
	while arrows.size() < projectiles.size():
		var node := MeshInstance3D.new()
		node.mesh = arrow_mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Palette.GOLD
		mat.emission_enabled = true
		mat.emission = Palette.GOLD
		node.material_override = mat
		add_child(node)
		arrows.append(node)
	for i in arrows.size():
		var node: MeshInstance3D = arrows[i]
		if i >= projectiles.size():
			node.visible = false
			continue
		var p = projectiles[i]
		node.visible = true
		node.global_position = p.pos
		var vel: Vector3 = ProjectileMath.velocity_at(p.initial_velocity, p.gravity, p.age)
		if vel.length_squared() > 0.01:
			node.look_at(p.pos + vel.normalized(), Vector3.UP)
		var mat := node.material_override as StandardMaterial3D
		var gold := str(p.telegraph) == "gold"
		var tint := Palette.GOLD if gold else Palette.RED
		mat.albedo_color = tint
		mat.emission = tint

func tick(dt: float) -> void:
	var keep: Array = []
	for floater in floaters:
		floater.life -= dt
		floater.pos.y += floater.vy * dt
		floater.vy = max(8.0, float(floater.vy) - 30.0 * dt)
		var label: Label = floater.label
		if floater.life <= 0.0:
			label.queue_free()
			continue
		var projected := _project(floater.pos)
		projected.y = clampf(projected.y, 130.0, 640.0)
		label.position = projected
		label.modulate.a = clampf(floater.life / 0.4, 0.0, 1.0)
		keep.append(floater)
	floaters = keep

func _project(world: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(world):
		return Vector2(-200, -200)
	return camera.unproject_position(world)
