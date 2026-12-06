class_name CancelTable
extends Resource

@export var from_action: PackedStringArray = PackedStringArray()
@export var from_phase: PackedStringArray = PackedStringArray()
@export var into_action: PackedStringArray = PackedStringArray()
@export var min_phase_time: PackedFloat32Array = PackedFloat32Array()
@export var max_phase_time: PackedFloat32Array = PackedFloat32Array()

func allows(from_a: String, phase: String, phase_time: float, into_a: String) -> bool:
	for i in from_action.size():
		if from_action[i] != from_a:
			continue
		if from_phase[i] != phase:
			continue
		if into_action[i] != into_a:
			continue
		var mn := float(min_phase_time[i])
		var mx := float(max_phase_time[i])
		if phase_time + 0.00001 >= mn and phase_time <= mx + 0.00001:
			return true
	return false

func rows() -> Array:
	var out: Array = []
	for i in from_action.size():
		out.append({
			"from": from_action[i],
			"phase": from_phase[i],
			"into": into_action[i],
			"min": float(min_phase_time[i]),
			"max": float(max_phase_time[i]),
		})
	return out
