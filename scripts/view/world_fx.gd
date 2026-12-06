extends Node3D

var camera: Camera3D
var layer: CanvasLayer
var floaters: Array = []
var arrows: Array = []
var sparks: Array = []
var rings: Array = []
var arrow_scene: PackedScene
var numbers_enabled := true
var _rng := RandomNumberGenerator.new()

func setup(cam: Camera3D) -> void:
	camera = cam
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	if ResourceLoader.exists("res://assets/models/weapons/arrow.glb"):
		arrow_scene = load("res://assets/models/weapons/arrow.glb")
	_rng.seed = 7

func spawn_number(text: String, world: Vector3, color: Color) -> void:
	if not numbers_enabled:
		return
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.02, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	world += Vector3(_rng.randf_range(-0.45, 0.45), _rng.randf_range(0.0, 0.25), _rng.randf_range(-0.3, 0.3))
	label.position = _project(world)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)
	floaters.append({"label": label, "pos": world, "life": 0.85, "vy": 16.0, "xoff": _rng.randf_range(-56.0, 56.0)})

func impact(world: Vector3, kind: String) -> void:
	match kind:
		"heavy", "head":
			_burst(world, Color(1.0, 0.78, 0.32), 16, 2.2, 5.5)
			_ring(world, Palette.GOLD, 1.35)
		"deflect":
			_burst(world, Color(1.0, 0.86, 0.4), 18, 2.4, 6.0)
			_ring(world, Palette.GOLD, 1.6)
		"block":
			_burst(world, Color(0.75, 0.86, 1.0), 12, 1.6, 4.2)
			_ring(world, Color(0.7, 0.82, 1.0), 0.85)
		"break":
			_burst(world, Palette.RED, 16, 2.0, 5.0)
			_ring(world, Palette.RED, 1.4)
		"arrow":
			_burst(world, Color(0.95, 0.9, 0.75), 8, 1.2, 3.2)
		"whoosh":
			_burst(world + Vector3(0, 0.8, 0), Color(0.9, 0.93, 1.0, 0.8), 8, 3.5, 5.5, 0.18, 0.0)
		_:
			_burst(world, Color(1.0, 0.93, 0.78), 11, 1.8, 4.4)

func whoosh(world: Vector3) -> void:
	impact(world, "whoosh")

func sync_arrows(projectiles: Array) -> void:
	while arrows.size() < projectiles.size():
		arrows.append(_make_arrow())
	for i in arrows.size():
		var node: Node3D = arrows[i]
		if i >= projectiles.size():
			node.visible = false
			node.set_meta("hist", [])
			continue
		var p = projectiles[i]
		node.visible = true
		node.global_position = p.pos
		var vel: Vector3 = ProjectileMath.velocity_at(p.initial_velocity, p.gravity, p.age)
		if vel.length_squared() > 0.01:
			node.look_at(p.pos + vel.normalized(), Vector3.UP)
		var gold := str(p.telegraph) == "gold"
		var mat := node.get_meta("tint", null) as StandardMaterial3D
		if mat:
			mat.emission = Palette.GOLD if gold else Color(0.85, 0.7, 0.4)
			mat.emission_energy_multiplier = 1.4 if gold else 0.3
		var hist: Array = node.get_meta("hist", [])
		hist.append(p.pos)
		if hist.size() > 7:
			hist.pop_front()
		node.set_meta("hist", hist)
		_draw_arrow_trail(node, hist, gold)

func tick(dt: float) -> void:
	var keep: Array = []
	for floater in floaters:
		floater.life -= dt
		floater.pos.y += floater.vy * dt
		floater.vy = max(4.0, float(floater.vy) - 18.0 * dt)
		var label: Label = floater.label
		if floater.life <= 0.0:
			label.queue_free()
			continue
		var projected := _project(floater.pos)
		projected.x += float(floater.get("xoff", 0.0))
		projected.y = clampf(projected.y, 168.0, 560.0)
		label.position = projected
		label.modulate.a = clampf(floater.life / 0.35, 0.0, 1.0)
		keep.append(floater)
	floaters = keep
	var live_sparks: Array = []
	for spark in sparks:
		spark.life -= dt
		if spark.life <= 0.0:
			(spark.node as Node).queue_free()
			continue
		live_sparks.append(spark)
	sparks = live_sparks
	var live_rings: Array = []
	for ring in rings:
		ring.life -= dt
		var node: MeshInstance3D = ring.node
		if ring.life <= 0.0:
			node.queue_free()
			continue
		var u := 1.0 - clampf(ring.life / ring.full, 0.0, 1.0)
		var s := lerpf(0.25, ring.size, u)
		node.scale = Vector3(s, 1.0, s)
		var mat := node.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color.a = (1.0 - u) * 0.65
		live_rings.append(ring)
	rings = live_rings

func _make_arrow() -> Node3D:
	var root := Node3D.new()
	var mesh: MeshInstance3D
	if arrow_scene:
		var inst := arrow_scene.instantiate() as Node3D
		# Mesh is authored along +Z. look_at aims -Z, so turn the shaft around.
		inst.rotation.y = PI
		inst.name = "Mesh"
		root.add_child(inst)
		mesh = inst as MeshInstance3D if inst is MeshInstance3D else inst.find_child("*", true, false) as MeshInstance3D
	if mesh == null:
		mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 0.7)
		mesh.mesh = box
		mesh.name = "Mesh"
		root.add_child(mesh)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.78, 0.62)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.7, 0.4)
	mesh.material_override = mat
	root.set_meta("tint", mat)
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	trail.mesh = ImmediateMesh.new()
	var tmat := StandardMaterial3D.new()
	tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.vertex_color_use_as_albedo = true
	tmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = tmat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trail)
	add_child(root)
	return root

func _draw_arrow_trail(node: Node3D, hist: Array, gold: bool) -> void:
	var trail := node.get_node_or_null("Trail") as MeshInstance3D
	if trail == null:
		return
	var im := trail.mesh as ImmediateMesh
	im.clear_surfaces()
	if hist.size() < 2:
		return
	var head := Palette.GOLD if gold else Color(0.95, 0.9, 0.75, 0.7)
	var tail := Color(head.r, head.g, head.b, 0.0)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in hist.size():
		var p: Vector3 = hist[i]
		var nxt: Vector3 = hist[mini(i + 1, hist.size() - 1)]
		var prev: Vector3 = hist[maxi(i - 1, 0)]
		var dir := nxt - prev
		if dir.length_squared() < 0.00001:
			dir = Vector3.FORWARD
		var side := dir.normalized().cross(Vector3.UP).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		var u := float(i) / float(hist.size() - 1)
		var color := tail.lerp(head, u)
		var w := lerpf(0.01, 0.045, u)
		im.surface_set_color(color)
		im.surface_add_vertex(trail.to_local(p + side * w))
		im.surface_set_color(color)
		im.surface_add_vertex(trail.to_local(p - side * w))
	im.surface_end()

func _burst(origin: Vector3, color: Color, amount: int, speed_a: float, speed_b: float, life: float = 0.32, gravity: float = -8.0) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.amount = amount
	particles.lifetime = life
	particles.direction = Vector3.UP
	particles.spread = 68.0
	particles.initial_velocity_min = speed_a
	particles.initial_velocity_max = speed_b
	particles.gravity = Vector3(0, gravity, 0)
	particles.scale_amount_min = 0.35
	particles.scale_amount_max = 0.9
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	particles.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	particles.material_override = mat
	particles.position = origin
	particles.emitting = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	sparks.append({"node": particles, "life": life + 0.05})

func _ring(origin: Vector3, color: Color, size: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.28
	mesh.outer_radius = 0.4
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = Vector3(origin.x, 0.06, origin.z)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.7)
	mat.emission_enabled = true
	mat.emission = color
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	rings.append({"node": node, "life": 0.28, "full": 0.28, "size": size})

func _project(world: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(world):
		return Vector2(-200, -200)
	return camera.unproject_position(world)
