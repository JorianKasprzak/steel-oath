class_name FighterAvatar
extends Node3D

var team := 0
var body: MeshInstance3D
var head: MeshInstance3D
var sword: MeshInstance3D
var shield: MeshInstance3D
var bow: MeshInstance3D
var string_mesh: MeshInstance3D
var telegraph: MeshInstance3D
var bar: MeshInstance3D
var body_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var weapon_mat: StandardMaterial3D
var shield_mat: StandardMaterial3D
var bow_mat: StandardMaterial3D
var tele_mat: StandardMaterial3D
var bar_mat: StandardMaterial3D
var flash := 0.0
var base_body: Color
var roll := 0.0

func setup(team_index: int) -> void:
	team = team_index
	base_body = Palette.PLAYER if team == 0 else Palette.ENEMY
	_build()

func _build() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.35
	body = MeshInstance3D.new()
	body.mesh = capsule
	body.position = Vector3(0, 0.78, 0)
	body_mat = _mat(base_body)
	body.material_override = body_mat
	add_child(body)

	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	head = MeshInstance3D.new()
	head.mesh = sphere
	head.position = Vector3(0, 1.48, 0)
	head_mat = _mat(base_body.lightened(0.25))
	head.material_override = head_mat
	add_child(head)

	sword = _box(Vector3(0.08, 0.08, 1.15), Vector3(0.42, 1.05, -0.62), Color(0.86, 0.88, 0.93))
	weapon_mat = sword.material_override
	shield = _box(Vector3(0.1, 0.78, 0.55), Vector3(-0.34, 1.02, -0.28), Color(0.62, 0.7, 0.8))
	shield_mat = shield.material_override
	bow = _box(Vector3(0.08, 1.15, 0.08), Vector3(0.48, 1.12, -0.42), Color(0.55, 0.32, 0.16))
	bow_mat = bow.material_override
	string_mesh = _box(Vector3(0.025, 1.0, 0.025), Vector3(0.48, 1.12, -0.42), Color(0.92, 0.9, 0.82))

	var box := BoxMesh.new()
	box.size = Vector3(1.6, 0.08, 1.8)
	telegraph = MeshInstance3D.new()
	telegraph.mesh = box
	telegraph.position = Vector3(0, 1.0, -1.15)
	tele_mat = _mat(Palette.RED)
	tele_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tele_mat.albedo_color.a = 0.28
	tele_mat.emission_enabled = true
	tele_mat.emission = Palette.RED
	telegraph.material_override = tele_mat
	telegraph.visible = false
	add_child(telegraph)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.08)
	bar = MeshInstance3D.new()
	bar.mesh = quad
	bar.position = Vector3(0, 2.05, 0)
	bar_mat = _mat(Palette.HEALTH if team == 0 else Palette.HEALTH_ENEMY)
	bar.material_override = bar_mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)

func apply_state(f: FighterSim, dt: float) -> void:
	if body == null:
		return
	global_position = f.pos
	rotation = Vector3(0, f.yaw, 0)
	var attacking := f.action in ["light", "heavy", "ability", "charge", "tap"]
	var swing := clampf(f.phase_time * 8.0, 0.0, 1.0)
	if f.phase == "startup":
		sword.rotation.x = lerpf(0.4, -0.8, swing)
	elif f.phase == "active":
		sword.rotation.x = lerpf(-0.8, 1.1, swing)
	else:
		sword.rotation.x = lerpf(sword.rotation.x, 0.15, 0.2)
	sword.position = Vector3(0.42, 1.05, -0.55)
	if f.action == "charge":
		sword.rotation.x = -1.0
		shield.position = Vector3(-0.15, 1.1, -0.45)
	elif f.action == "block":
		shield.position = Vector3(-0.05, 1.15, -0.48)
		shield.rotation.y = 0.4
	else:
		shield.position = Vector3(-0.38, 1.05, -0.15)
		shield.rotation.y = 0.0
	var bow_on := f.weapon().kind == "bow"
	sword.visible = not bow_on
	shield.visible = not bow_on
	bow.visible = bow_on
	string_mesh.visible = bow_on
	if bow_on and f.action == "draw":
		var pull := clampf(f.charge_time / f.weapon().short_max_time, 0.0, 1.15)
		string_mesh.position = Vector3(0.48, 1.12, -0.42 + pull * 0.28)
	else:
		string_mesh.position = Vector3(0.48, 1.12, -0.42)
	var show_tele := f.phase == "startup" and str(f.swing.get("telegraph", "none")) in ["red", "gold"] and str(f.swing.get("kind", "")) == "strike"
	telegraph.visible = show_tele
	if show_tele:
		var gold := str(f.swing.get("telegraph", "")) == "gold"
		var tint := Palette.GOLD if gold else Palette.RED
		tele_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.33)
		tele_mat.emission = tint
		var reach := float(f.swing.get("range", 2.0))
		telegraph.position = Vector3(0, 1.0, -reach * 0.45)
		(telegraph.mesh as BoxMesh).size = Vector3(1.3 if not gold else 1.05, 0.1, max(0.8, reach * 0.7))
	if f.action == "dodge":
		roll = lerpf(roll, TAU, dt * (TAU / max(0.01, f.data.tuning.dodge_duration)))
		body.rotation.x = roll
		head.rotation.x = roll
	else:
		roll = 0.0
		body.rotation.x = 0.4 if attacking and f.phase != "recovery" else 0.0
		head.rotation.x = 0.0
	if flash > 0.0:
		flash = max(0.0, flash - dt)
	var blink := base_body.lerp(Color.WHITE, flash * 0.75)
	body_mat.albedo_color = blink
	head_mat.albedo_color = blink.lightened(0.18)
	var ratio := clampf(f.health / f.data.tuning.max_health, 0.0, 1.0)
	bar.scale = Vector3(max(0.05, ratio), 1, 1)
	bar.position.x = (ratio - 1.0) * 0.45
	bar.visible = f.health > 0.0 and f.health < f.data.tuning.max_health

func hit_flash() -> void:
	flash = 1.0

func _box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = _mat(color)
	add_child(node)
	return node

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat
