class_name CCTracker
extends RefCounted

## Hard CC (stun, root, knockdown) shares one diminishing-returns chain.
## Slow is separate and does not grant immunity.

var stun: float = 0.0
var root: float = 0.0
var knockdown: float = 0.0
var slow_pct: float = 0.0
var slow_time: float = 0.0
var immunity: float = 0.0
var dr_count: int = 0
var dr_reset: float = 0.0
var mults: PackedFloat32Array = PackedFloat32Array([1.0, 0.5, 0.25])
var immunity_duration: float = 4.0
var dr_reset_time: float = 10.0

func configure(tuning: Tuning) -> void:
	mults = tuning.cc_dr_multipliers
	immunity_duration = tuning.cc_immunity_duration
	dr_reset_time = tuning.cc_dr_reset

func clear() -> void:
	stun = 0.0
	root = 0.0
	knockdown = 0.0
	slow_pct = 0.0
	slow_time = 0.0
	immunity = 0.0
	dr_count = 0
	dr_reset = 0.0

func apply_hard(kind: String, duration: float) -> float:
	if duration <= 0.0:
		return 0.0
	if immunity > 0.0:
		return 0.0
	if dr_reset <= 0.0:
		dr_count = 0
	if dr_count >= mults.size():
		immunity = immunity_duration
		return 0.0
	var applied := duration * float(mults[dr_count])
	dr_count += 1
	dr_reset = dr_reset_time
	if dr_count >= mults.size():
		immunity = immunity_duration
	_apply_kind(kind, applied)
	return applied

func apply_slow(pct: float, duration: float) -> void:
	if duration <= 0.0 or pct <= 0.0:
		return
	slow_pct = max(slow_pct, clampf(pct, 0.0, 0.9))
	slow_time = max(slow_time, duration)

func tick(dt: float) -> void:
	stun = max(0.0, stun - dt)
	root = max(0.0, root - dt)
	knockdown = max(0.0, knockdown - dt)
	var was_immune := immunity > 0.0
	immunity = max(0.0, immunity - dt)
	if was_immune and immunity <= 0.0:
		dr_count = 0
		dr_reset = 0.0
	dr_reset = max(0.0, dr_reset - dt)
	if dr_reset <= 0.0:
		dr_count = 0
	slow_time = max(0.0, slow_time - dt)
	if slow_time <= 0.0:
		slow_pct = 0.0

func hard_locked() -> bool:
	return stun > 0.0 or knockdown > 0.0

func rooted() -> bool:
	return root > 0.0

func speed_mult() -> float:
	if hard_locked() or rooted():
		return 0.0
	return 1.0 - slow_pct

func cleanse_hard(immunity_time: float) -> void:
	stun = 0.0
	root = 0.0
	knockdown = 0.0
	immunity = max(immunity, immunity_time)

func _apply_kind(kind: String, duration: float) -> void:
	match kind:
		"stun":
			stun = max(stun, duration)
		"root":
			root = max(root, duration)
		"knockdown":
			knockdown = max(knockdown, duration)
		_:
			stun = max(stun, duration)
