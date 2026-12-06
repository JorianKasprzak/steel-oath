class_name AnimBank
extends RefCounted

## Shared KayKit clips. Tracks already target Rig_Medium/Skeleton3D, so both
## fighters can play one library. Loaded once, on first avatar setup.

const FILES := {
	"general": "res://assets/models/anims/general.glb",
	"move": "res://assets/models/anims/move_basic.glb",
	"move2": "res://assets/models/anims/move_advanced.glb",
	"melee": "res://assets/models/anims/melee.glb",
	"ranged": "res://assets/models/anims/ranged.glb",
}

static var _libs: Dictionary = {}
static var _ready := false

static func add_to(player: AnimationPlayer) -> void:
	_ensure()
	for key in _libs.keys():
		if player.has_animation_library(str(key)):
			continue
		player.add_animation_library(str(key), _libs[key])

static func _ensure() -> void:
	if _ready:
		return
	_ready = true
	for key in FILES.keys():
		var path: String = FILES[key]
		if not ResourceLoader.exists(path):
			push_error("Missing animation library %s" % path)
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("Animation library did not import %s" % path)
			continue
		var inst := packed.instantiate()
		var source := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var copy := AnimationLibrary.new()
		if source != null:
			var src_lib := source.get_animation_library("")
			for anim_name in src_lib.get_animation_list():
				if anim_name == "T-Pose" or anim_name.begins_with("Skeletons_") or anim_name.begins_with("EXPERIMENTAL"):
					continue
				var anim := (src_lib.get_animation(anim_name) as Animation).duplicate(true) as Animation
				if _loops(anim_name):
					anim.loop_mode = Animation.LOOP_LINEAR
				copy.add_animation(anim_name, anim)
		_libs[key] = copy
		inst.free()

static func _loops(anim_name: String) -> bool:
	if anim_name.begins_with("Idle") or anim_name.begins_with("Walking") or anim_name.begins_with("Running"):
		return true
	return anim_name in ["Melee_Blocking", "Ranged_Bow_Idle", "Ranged_Bow_Aiming_Idle", "Crouching", "Sneaking"]
