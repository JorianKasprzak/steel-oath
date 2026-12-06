class_name FighterAvatar
extends Node3D

## Skinned presentation of a fighter. Position and facing come from the sim.
## Clips are scrubbed from action / phase so they stay on the 60 Hz clock,
## including hitstop (the caller passes the slowed delta).

const SCALE := 0.68
## KayKit faces +Z. Godot / the sim face -Z at yaw 0.
const MODEL_YAW := PI
const SWORD_TIP := Vector3(0.0, 1.28, 0.0)

var team := 0
var flash := 0.0
var skeleton: Skeleton3D
var anim: AnimationPlayer
var sword: Node3D
var shield: Node3D
var bow: Node3D
var shield_mat: StandardMaterial3D
var telegraph: MeshInstance3D
var tele_mat: StandardMaterial3D
var bar: MeshInstance3D
var pulse: MeshInstance3D
var pulse_mat: StandardMaterial3D
var trail: MeshInstance3D
var trail_mesh: ImmediateMesh
var overlay: StandardMaterial3D
var sword_bone := -1
var _clip := ""
var _loop_t := 0.0
var _death_t := 0.0
var _cc_t := 0.0
var _cc_was := false
var _react := ""
var _react_t := 0.0
var _history: Array = []
var _tip_grip := Transform3D.IDENTITY

func setup(team_index: int) -> void:
	team = team_index
	_build_character()
	_build_markers()

func hit_flash() -> void:
	flash = 1.0

func react(kind: String) -> void:
	_react = kind
	_react_t = 0.2 if kind == "deflect" else 0.16

func apply_state(f: FighterSim, dt: float) -> void:
	global_position = f.pos
	rotation = Vector3(0.0, f.yaw, 0.0)
	if skeleton == null or anim == null:
		_fallback_pose(f)
		return
	_drive(f, dt)
	_weapons(f)
	_trail(f, dt)
	_markers(f, dt)
	_flash(dt)

func _build_character() -> void:
	var path := "res://assets/models/characters/knight.glb" if team == 0 else "res://assets/models/characters/barbarian.glb"
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed == null:
		_build_fallback()
		return
	var model := packed.instantiate()
	model.name = "Model"
	model.rotation.y = MODEL_YAW
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	model.add_child(anim)
	AnimBank.add_to(anim)
	if skeleton == null:
		return
	sword_bone = skeleton.find_bone("handslot.r")
	var shield_scene := "res://assets/models/weapons/shield.glb" if team == 0 else "res://assets/models/weapons/shield_round.glb"
	sword = _attach(skeleton, "handslot.r", "res://assets/models/weapons/sword.glb", Transform3D.IDENTITY)
	# Square / round shields are authored in the hand plane. A quarter-turn
	# on Y presents the face instead of the rim.
	var shield_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)), Vector3.ZERO)
	shield = _attach(skeleton, "handslot.l", shield_scene, shield_xf)
	# Bow mesh is long on Z. Stand it up in the hand and turn the string inward.
	var bow_xf := Transform3D(Basis.from_euler(Vector3(-PI * 0.5, PI * 0.5, 0.0)), Vector3(0.0, 0.02, -0.08))
	bow = _attach(skeleton, "handslot.l", "res://assets/models/weapons/bow.glb", bow_xf)
	_tip_grip = Transform3D.IDENTITY
	if sword:
		_tip_grip = sword.transform
	shield_mat = _first_material(shield)
	overlay = StandardMaterial3D.new()
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.albedo_color = Color(1, 1, 1, 0)
	overlay.emission_enabled = true
	overlay.emission = Color.WHITE
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = overlay
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _attach(skel: Skeleton3D, bone_name: String, scene_path: String, grip: Transform3D) -> Node3D:
	if not ResourceLoader.exists(scene_path):
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	att.name = bone_name + "_prop"
	skel.add_child(att)
	var prop := packed.instantiate() as Node3D
	prop.transform = grip
	att.add_child(prop)
	return prop

func _first_material(node: Node) -> StandardMaterial3D:
	if node == null:
		return null
	var mesh_node := node.find_child("*", true, false) as MeshInstance3D
	if mesh_node == null and node is MeshInstance3D:
		mesh_node = node
	if mesh_node == null or mesh_node.mesh == null:
		return null
	var mat := mesh_node.get_active_material(0)
	if mat == null:
		return null
	var copy := mat.duplicate() as StandardMaterial3D
	if copy == null:
		return null
	mesh_node.set_surface_override_material(0, copy)
	return copy

func _build_markers() -> void:
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.46
	disc.bottom_radius = 0.46
	disc.height = 0.025
	ring.mesh = disc
	ring.position.y = 0.02
	var tint := Palette.PLAYER if team == 0 else Palette.ENEMY
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.55)
	mat.emission_enabled = true
	mat.emission = tint * 0.45
	mat.roughness = 1.0
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	var box := BoxMesh.new()
	box.size = Vector3(1.4, 0.04, 1.2)
	telegraph = MeshInstance3D.new()
	telegraph.mesh = box
	telegraph.position = Vector3(0, 0.04, -1.1)
	tele_mat = StandardMaterial3D.new()
	tele_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tele_mat.albedo_color = Color(Palette.RED.r, Palette.RED.g, Palette.RED.b, 0.34)
	tele_mat.emission_enabled = true
	tele_mat.emission = Palette.RED
	tele_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	telegraph.material_override = tele_mat
	telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	telegraph.visible = false
	add_child(telegraph)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.86, 0.07)
	bar = MeshInstance3D.new()
	bar.mesh = quad
	bar.position = Vector3(0, 2.05, 0)
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Palette.HEALTH if team == 0 else Palette.HEALTH_ENEMY
	bar_mat.emission_enabled = true
	bar_mat.emission = bar_mat.albedo_color * 0.35
	bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bar.material_override = bar_mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)

	pulse = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	pulse.mesh = torus
	pulse.position.y = 0.08
	pulse_mat = StandardMaterial3D.new()
	pulse_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pulse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pulse_mat.albedo_color = Color(Palette.GOLD.r, Palette.GOLD.g, Palette.GOLD.b, 0.0)
	pulse_mat.emission_enabled = true
	pulse_mat.emission = Palette.GOLD
	pulse.material_override = pulse_mat
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.visible = false
	add_child(pulse)

	trail = MeshInstance3D.new()
	trail_mesh = ImmediateMesh.new()
	trail.mesh = trail_mesh
	var trail_mat := StandardMaterial3D.new()
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.vertex_color_use_as_albedo = true
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail_mat.emission_enabled = true
	trail_mat.emission = Color(1.0, 0.92, 0.7)
	trail_mat.emission_energy_multiplier = 1.6
	trail.material_override = trail_mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

func _drive(f: FighterSim, dt: float) -> void:
	if _react_t > 0.0:
		_react_t = max(0.0, _react_t - dt)
		var react_clip := "melee/Melee_Block_Hit"
		var u := 1.0 - (_react_t / 0.2)
		_play_at(react_clip, u * _length(react_clip) * 0.72, 0.05, dt)
		return
	if f.action != "cc":
		_cc_was = false
		_cc_t = 0.0
	if f.action != "dead":
		_death_t = 0.0
	var spec := _spec(f, dt)
	if bool(spec.get("loop", false)):
		if str(spec.anim) != _clip:
			_loop_t = 0.0
		_loop_t += dt * float(spec.get("speed", 1.0))
		var length := _length(str(spec.anim))
		if length > 0.001:
			_loop_t = fposmod(_loop_t, length)
		_play_at(str(spec.anim), _loop_t, float(spec.blend), dt)
	else:
		_play_at(str(spec.anim), float(spec.time), float(spec.blend), dt)

func _spec(f: FighterSim, dt: float) -> Dictionary:
	var bow_on := f.weapon().kind == "bow"
	var idle := "ranged/Ranged_Bow_Idle" if bow_on else ("general/Idle_B" if team == 1 else "general/Idle_A")
	if bow_on and f.ads and f.action in ["idle", "move", "block"]:
		idle = "ranged/Ranged_Bow_Aiming_Idle"
	match f.action:
		"dead":
			_death_t += dt
			var length := _length("general/Death_A")
			return {"anim": "general/Death_A", "time": min(_death_t, length * 0.98), "blend": 0.08, "loop": false}
		"hitstun":
			return {"anim": "general/Hit_A", "time": _span_time("general/Hit_A", f.phase_time, f.hitstun_total, 0.0, 0.75), "blend": 0.06, "loop": false}
		"cc":
			if not _cc_was:
				_cc_was = true
				_cc_t = 0.0
			_cc_t += dt
			var knockdown := f.cc.knockdown > 0.0
			var clip := "general/Death_A" if knockdown else "general/Hit_B"
			var dur := maxf(_cc_t + (f.cc.knockdown if knockdown else f.cc.stun), 0.2)
			return {"anim": clip, "time": _span_time(clip, _cc_t, dur, 0.0, 0.62 if knockdown else 0.8), "blend": 0.06, "loop": false}
		"dodge":
			return {"anim": "move2/Dodge_Forward", "time": _span_time("move2/Dodge_Forward", f.phase_time, f.data.tuning.dodge_duration, 0.06, 0.94), "blend": 0.05, "loop": false}
		"block":
			if f.block_age < 0.18:
				return {"anim": "melee/Melee_Block", "time": _span_time("melee/Melee_Block", f.block_age, 0.18, 0.0, 0.55), "blend": 0.06, "loop": false}
			return {"anim": "melee/Melee_Blocking", "blend": 0.1, "loop": true, "speed": 1.0}
		"draw":
			var cap := maxf(0.2, f.weapon().short_max_time)
			var pull := clampf(f.charge_time / cap, 0.0, 1.0)
			if pull >= 0.98:
				return {"anim": "ranged/Ranged_Bow_Aiming_Idle", "blend": 0.1, "loop": true, "speed": 1.0}
			return {"anim": "ranged/Ranged_Bow_Draw", "time": pull * _length("ranged/Ranged_Bow_Draw") * 0.92, "blend": 0.08, "loop": false}
		"shot":
			return {"anim": "ranged/Ranged_Bow_Release", "time": _phase_time(f, "ranged/Ranged_Bow_Release", {"recovery": [0.0, 1.0]}), "blend": 0.05, "loop": false}
		"charge":
			var full := 0.7
			if f.weapon().heavy_id != "":
				full = max(0.2, f.data.attack(f.weapon().heavy_id).charge_full)
			var u := clampf(f.charge_time / full, 0.0, 1.0)
			return {"anim": "melee/Melee_Block", "time": u * _length("melee/Melee_Block") * 0.42, "blend": 0.08, "loop": false}
		"tap":
			return {"anim": "melee/Melee_1H_Attack_Slice_Horizontal", "time": _span_time("melee/Melee_1H_Attack_Slice_Horizontal", f.phase_time, f.data.tuning.tap_window, 0.0, 0.18), "blend": 0.06, "loop": false}
		"swap":
			return {"anim": "general/Use_Item", "time": _span_time("general/Use_Item", f.phase_time, f.data.tuning.swap_lock, 0.05, 0.7), "blend": 0.08, "loop": false}
		"light":
			return {"anim": _light_clip(f.combo_index), "time": _phase_time(f, _light_clip(f.combo_index), {}), "blend": 0.06, "loop": false}
		"heavy":
			return {"anim": "melee/Melee_Block_Attack", "time": _phase_time(f, "melee/Melee_Block_Attack", {}), "blend": 0.05, "loop": false}
		"ability":
			return _ability_spec(f)
		"move", "idle":
			return _locomotion(f, bow_on, idle)
		_:
			return {"anim": idle, "blend": 0.12, "loop": true, "speed": 1.0}

func _locomotion(f: FighterSim, bow_on: bool, idle: String) -> Dictionary:
	var v := f.move_input
	if v.length() < 0.12 or f.action == "idle":
		return {"anim": idle, "blend": 0.16, "loop": true, "speed": 1.0}
	var sprinting := f.sprint and f.action == "move" and not f.ads
	var speed := 1.12 if sprinting else 0.92
	if abs(v.x) > abs(v.y) + 0.12:
		var side := "move2/Running_Strafe_Right" if v.x > 0.0 else "move2/Running_Strafe_Left"
		return {"anim": side, "blend": 0.12, "loop": true, "speed": speed}
	if v.y < -0.12:
		return {"anim": "move2/Walking_Backwards", "blend": 0.12, "loop": true, "speed": 0.9}
	if bow_on:
		return {"anim": "move2/Running_HoldingBow", "blend": 0.12, "loop": true, "speed": 0.72 if f.ads else speed}
	if sprinting:
		return {"anim": "move/Running_A", "blend": 0.12, "loop": true, "speed": speed}
	return {"anim": "move/Walking_A", "blend": 0.14, "loop": true, "speed": 0.95}

func _light_clip(index: int) -> String:
	match index:
		1:
			return "melee/Melee_1H_Attack_Slice_Diagonal"
		2:
			return "melee/Melee_1H_Attack_Chop"
		_:
			return "melee/Melee_1H_Attack_Slice_Horizontal"

func _ability_spec(f: FighterSim) -> Dictionary:
	var id := f.current_ability_id
	var total := float(f.swing.get("startup", 0.1)) + float(f.swing.get("active", 0.1)) + float(f.swing.get("recovery", 0.2))
	match id:
		"closing_step":
			var clip := _dodge_clip(f)
			return {"anim": clip, "time": _span_time(clip, f.action_time, total, 0.05, 0.92), "blend": 0.05, "loop": false}
		"aegis_rush":
			return {"anim": "melee/Melee_Block_Attack", "time": _phase_time(f, "melee/Melee_Block_Attack", {}), "blend": 0.05, "loop": false}
		"bulwark":
			return {"anim": "melee/Melee_Block", "time": _phase_time(f, "melee/Melee_Block", {"startup": [0.0, 0.35], "active": [0.35, 0.7], "recovery": [0.7, 1.0]}), "blend": 0.08, "loop": false}
		"hamstring":
			return {"anim": "melee/Melee_1H_Attack_Slice_Horizontal", "time": _phase_time(f, "melee/Melee_1H_Attack_Slice_Horizontal", {}), "blend": 0.06, "loop": false}
		"iron_pulse":
			return {"anim": "melee/Melee_Block", "time": _phase_time(f, "melee/Melee_Block", {"startup": [0.0, 0.25], "active": [0.25, 0.55], "recovery": [0.55, 0.85]}), "blend": 0.06, "loop": false}
		"rain_of_shafts":
			if f.phase == "startup":
				return {"anim": "ranged/Ranged_Bow_Draw_Up", "time": _phase_time(f, "ranged/Ranged_Bow_Draw_Up", {"startup": [0.05, 0.95]}), "blend": 0.06, "loop": false}
			return {"anim": "ranged/Ranged_Bow_Release_Up", "time": _phase_time(f, "ranged/Ranged_Bow_Release_Up", {"active": [0.0, 0.45], "recovery": [0.45, 1.0]}), "blend": 0.05, "loop": false}
		"venom_barb":
			if f.phase == "startup":
				return {"anim": "ranged/Ranged_Bow_Draw", "time": _phase_time(f, "ranged/Ranged_Bow_Draw", {"startup": [0.0, 0.9]}), "blend": 0.06, "loop": false}
			return {"anim": "ranged/Ranged_Bow_Release", "time": _phase_time(f, "ranged/Ranged_Bow_Release", {"active": [0.0, 0.4], "recovery": [0.4, 1.0]}), "blend": 0.05, "loop": false}
		"kite_shot":
			if f.phase == "recovery":
				return {"anim": "ranged/Ranged_Bow_Release", "time": _phase_time(f, "ranged/Ranged_Bow_Release", {"recovery": [0.05, 0.95]}), "blend": 0.05, "loop": false}
			return {"anim": "move2/Dodge_Backward", "time": _phase_time(f, "move2/Dodge_Backward", {"startup": [0.0, 0.25], "active": [0.25, 0.85]}), "blend": 0.05, "loop": false}
		_:
			return {"anim": "general/Idle_A", "blend": 0.1, "loop": true, "speed": 1.0}

func _dodge_clip(f: FighterSim) -> String:
	var local_x := Space.right(f.yaw).dot(f.dash_dir)
	var local_y := Space.forward(f.yaw).dot(f.dash_dir)
	if abs(local_x) > abs(local_y):
		return "move2/Dodge_Right" if local_x > 0.0 else "move2/Dodge_Left"
	return "move2/Dodge_Backward" if local_y < 0.0 else "move2/Dodge_Forward"

func _phase_time(f: FighterSim, clip: String, custom: Dictionary) -> float:
	var spans := {
		"startup": [0.0, 0.36],
		"active": [0.36, 0.58],
		"recovery": [0.58, 1.0],
	}
	for key in custom.keys():
		spans[key] = custom[key]
	var pair: Array = spans.get(f.phase, [0.0, 1.0])
	var dur := float(f.swing.get(f.phase, 0.2))
	if f.phase == "recovery" and dur <= 0.0:
		dur = float(f.swing.get("recovery", 0.2))
	return _span_time(clip, f.phase_time, dur, float(pair[0]), float(pair[1]))

func _span_time(clip: String, elapsed: float, duration: float, a: float, b: float) -> float:
	var u := clampf(elapsed / max(duration, 0.04), 0.0, 1.0)
	return lerpf(a, b, u) * _length(clip)

func _length(clip: String) -> float:
	if anim == null or not anim.has_animation(clip):
		return 1.0
	var parts := clip.split("/")
	if parts.size() != 2:
		return 1.0
	var lib := anim.get_animation_library(parts[0])
	if lib == null or not lib.has_animation(parts[1]):
		return 1.0
	return max(0.05, lib.get_animation(parts[1]).length)

func _play_at(clip: String, time_sec: float, blend: float, dt: float) -> void:
	if anim == null:
		return
	if not anim.has_animation(clip):
		clip = "general/Idle_A"
		if not anim.has_animation(clip):
			return
	if clip != _clip:
		_clip = clip
		anim.play(clip, blend)
	anim.speed_scale = 1.0
	if dt > 0.0:
		anim.advance(dt)
	var length := maxf(0.05, anim.current_animation_length)
	anim.seek(clampf(time_sec, 0.0, length - 0.001), true)

func _weapons(f: FighterSim) -> void:
	var bow_on := f.weapon().kind == "bow"
	if sword:
		sword.visible = not bow_on
	if shield:
		shield.visible = not bow_on
	if bow:
		bow.visible = bow_on
	if shield_mat:
		var bulwark := f.bulwark_time > 0.0 and not bow_on
		shield_mat.emission_enabled = bulwark
		shield_mat.emission = Color(0.45, 0.62, 1.0)
		shield_mat.emission_energy_multiplier = 0.85 if bulwark else 0.0

func _trail(f: FighterSim, dt: float) -> void:
	var swinging := f.phase == "active" and f.action in ["light", "heavy", "ability"] and str(f.swing.get("kind", "")) == "strike"
	if swinging and skeleton != null and sword_bone >= 0 and sword != null and sword.visible:
		skeleton.force_update_all_bone_transforms()
		var tip: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(sword_bone) * _tip_grip * SWORD_TIP
		_history.append({"p": tip, "life": 0.22})
	var keep: Array = []
	for item in _history:
		item.life = float(item.life) - dt
		if float(item.life) > 0.0:
			keep.append(item)
	_history = keep
	if _history.size() > 14:
		_history = _history.slice(_history.size() - 14)
	_draw_ribbon(_history, 0.28, Color(1.0, 0.96, 0.75, 0.95), Color(1.0, 0.42, 0.08, 0.0))

func _draw_ribbon(points: Array, width: float, head: Color, tail: Color) -> void:
	trail_mesh.clear_surfaces()
	if points.size() < 2:
		return
	var cam := get_viewport().get_camera_3d()
	trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var p: Vector3 = points[i].p
		var life := clampf(float(points[i].life) / 0.22, 0.0, 1.0)
		var nxt: Vector3 = points[mini(i + 1, points.size() - 1)].p
		var prev: Vector3 = points[maxi(i - 1, 0)].p
		var dir := nxt - prev
		if dir.length_squared() < 0.00001:
			dir = Vector3.FORWARD
		dir = dir.normalized()
		var view := Vector3.UP
		if cam:
			view = (cam.global_position - p).normalized()
		var side := dir.cross(view).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		var w := width * lerpf(0.25, 1.0, float(i) / float(points.size() - 1)) * life
		var color := tail.lerp(head, life)
		trail_mesh.surface_set_color(color)
		trail_mesh.surface_add_vertex(to_local(p + side * w))
		trail_mesh.surface_set_color(color)
		trail_mesh.surface_add_vertex(to_local(p - side * w))
	trail_mesh.surface_end()

func _markers(f: FighterSim, _dt: float) -> void:
	var show_tele := f.phase == "startup" and str(f.swing.get("telegraph", "none")) in ["red", "gold"] and str(f.swing.get("kind", "")) == "strike"
	telegraph.visible = show_tele
	if show_tele:
		var gold := str(f.swing.get("telegraph", "")) == "gold"
		var tint := Palette.GOLD if gold else Palette.RED
		tele_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.38)
		tele_mat.emission = tint
		var reach := float(f.swing.get("range", 2.0))
		telegraph.position = Vector3(0, 0.045, -reach * 0.42)
		(telegraph.mesh as BoxMesh).size = Vector3(1.15 if not gold else 0.95, 0.035, max(0.7, reach * 0.62))
	var ratio := clampf(f.health / f.data.tuning.max_health, 0.0, 1.0)
	bar.scale = Vector3(max(0.05, ratio), 1, 1)
	bar.position = Vector3((ratio - 1.0) * 0.36, 2.54 * SCALE + 0.2, 0)
	bar.visible = f.health > 0.0 and f.health < f.data.tuning.max_health
	var show_pulse := f.action == "ability" and f.current_ability_id == "iron_pulse" and f.phase in ["startup", "active"]
	pulse.visible = show_pulse
	if show_pulse:
		var u := clampf(f.phase_time / max(0.05, float(f.swing.get(f.phase, 0.2))), 0.0, 1.0)
		pulse.scale = Vector3.ONE * lerpf(0.4, 1.35, u)
		pulse_mat.albedo_color.a = lerpf(0.7, 0.05, u)

func _flash(dt: float) -> void:
	if flash > 0.0:
		flash = max(0.0, flash - dt * 3.2)
	if overlay:
		overlay.albedo_color.a = flash * 0.72
		overlay.emission_energy_multiplier = flash * 2.2

func _fallback_pose(f: FighterSim) -> void:
	_markers(f, 0.0)

func _build_fallback() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.2
	var body := MeshInstance3D.new()
	body.mesh = capsule
	body.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Palette.PLAYER if team == 0 else Palette.ENEMY
	body.material_override = mat
	add_child(body)
