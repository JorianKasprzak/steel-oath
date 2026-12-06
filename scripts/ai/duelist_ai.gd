class_name DuelistAI
extends RefCounted

## Same command vocabulary as the player. No bonus stats.

var profile: AIProfile
var rng := RandomNumberGenerator.new()
var reacted_serial := -1
var think := 0.0
var pending: Array = []
var holding_block := false
var strafe := 1.0
var strafe_time := 0.0
var aim_height := 1.25

func _init(ai_profile: AIProfile, seed: int) -> void:
	profile = ai_profile
	rng.seed = seed
	strafe = 1.0 if rng.randf() > 0.5 else -1.0

func set_profile(ai_profile: AIProfile) -> void:
	profile = ai_profile

func commands(self_f: FighterSim, opp: FighterSim, dt: float) -> Array:
	think -= dt
	strafe_time -= dt
	if strafe_time <= 0.0:
		strafe = -strafe
		strafe_time = rng.randf_range(0.8, 1.6)
	_decay_pending(dt)
	_react(self_f, opp)
	var yaw := Space.yaw_toward(self_f.pos, opp.pos)
	var aim := _aim(self_f, opp)
	var move := _move_for(self_f, opp)
	var sprint := move.y > 0.6 and self_f.weapon().kind == "melee" and self_f.stamina > 30.0
	var out: Array = [{
		"type": "locomotion",
		"move": move,
		"look_yaw": yaw,
		"aim": aim,
		"sprint": sprint,
		"block": holding_block,
	}]
	var keep: Array = []
	for item in pending:
		if float(item["t"]) <= 0.0:
			_append_pending(out, item)
		else:
			keep.append(item)
	pending = keep
	if think <= 0.0 and _busy(self_f) == false and pending.is_empty():
		think = profile.think_interval
		_offense(self_f, opp, out)
	return out

func _busy(self_f: FighterSim) -> bool:
	return self_f.action in ["light", "heavy", "charge", "tap", "ability", "dodge", "hitstun", "cc", "swap", "shot", "draw", "dead"]

func _decay_pending(dt: float) -> void:
	for item in pending:
		item["t"] = float(item["t"]) - dt

func _append_pending(out: Array, item: Dictionary) -> void:
	match str(item["type"]):
		"dodge":
			holding_block = false
			if item.has("move"):
				out[0]["move"] = item["move"]
			out.append({"type": "dodge"})
		"block":
			holding_block = bool(item["held"])
			out.append({"type": "block_down" if holding_block else "block_up"})
		"attack_down":
			out.append({"type": "attack_down"})
		"attack_up":
			out.append({"type": "attack_up"})
		"ability":
			holding_block = false
			out.append({"type": "ability", "slot": int(item["slot"])})
		"swap":
			holding_block = false
			out.append({"type": "swap", "index": int(item["index"])})

func _react(self_f: FighterSim, opp: FighterSim) -> void:
	if opp.action not in ["light", "heavy", "ability"]:
		return
	if opp.phase != "startup":
		return
	if str(opp.swing.get("kind", "")) != "strike":
		return
	if opp.swing_serial == reacted_serial:
		return
	var until := opp.startup_remaining()
	if until <= 0.0:
		return
	reacted_serial = opp.swing_serial
	var unblock := bool(opp.swing.get("unblockable", false))
	var melee := self_f.weapon().can_block
	if unblock or not melee:
		if rng.randf() <= profile.dodge_chance:
			pending.append({"t": profile.reaction_time, "type": "dodge", "move": Vector2(strafe, -0.85)})
		return
	if rng.randf() <= profile.deflect_chance:
		var press_at := until - 0.07
		if press_at < profile.reaction_time * 0.4:
			press_at = 0.0
		pending.append({"t": press_at, "type": "block", "held": true})
		pending.append({"t": press_at + 0.32, "type": "block", "held": false})
		return
	if rng.randf() <= profile.block_chance:
		pending.append({"t": min(profile.reaction_time, until * 0.45), "type": "block", "held": true})
		pending.append({"t": profile.reaction_time + 0.45, "type": "block", "held": false})
	elif rng.randf() <= profile.dodge_chance:
		pending.append({"t": profile.reaction_time, "type": "dodge", "move": Vector2(strafe, -0.35)})

func _offense(self_f: FighterSim, opp: FighterSim, out: Array) -> void:
	if self_f.health <= 0.0 or opp.health <= 0.0:
		return
	var dist := Space.xz_distance(self_f.pos, opp.pos)
	var bow := self_f.weapon().kind == "bow"
	var los := HitQuery.los_clear(self_f.pos + Vector3(0, 1.4, 0), opp.pos + Vector3(0, 1.2, 0), self_f.data.arena.pillar_points, self_f.data.arena.pillar_radius)
	if bow:
		if dist < 5.2 and _ready(self_f, 2):
			out.append({"type": "ability", "slot": 2})
			return
		if dist < 4.2 and self_f.swap_cd <= 0.0:
			out.append({"type": "swap", "index": 0})
			return
		if dist > 7.0 and dist < 18.0 and los and self_f.action in ["idle", "move"]:
			if rng.randf() < 0.22 and _ready(self_f, 1):
				aim_height = 1.25
				out.append({"type": "ability", "slot": 1})
			elif rng.randf() < 0.18 and _ready(self_f, 0):
				out.append({"type": "ability", "slot": 0})
			else:
				aim_height = 1.58 if rng.randf() < profile.aim_head_chance else 1.22
				out.append({"type": "attack_down"})
				var hold := self_f.weapon().short_max_time + 0.05
				if profile.reaction_time > 0.35:
					hold = self_f.weapon().hip_max_time * 0.5
				pending.append({"t": hold, "type": "attack_up"})
		elif dist <= 7.0:
			pass
		return
	# Sword.
	if dist > 9.0 and self_f.swap_cd <= 0.0 and rng.randf() < 0.7:
		out.append({"type": "swap", "index": 1})
		return
	if dist > 3.4 and dist < 8.0 and _ready(self_f, 0):
		out.append({"type": "ability", "slot": 0})
		return
	if self_f.data.character_abilities_enabled() and dist > 6.5 and _ready_id(self_f, "closing_step"):
		out.append({"type": "ability", "slot": 3})
		return
	if dist <= 2.9 and self_f.action in ["idle", "move", "block"]:
		if self_f.stamina < 35.0 and _ready(self_f, 1):
			out.append({"type": "ability", "slot": 1})
			return
		if rng.randf() < 0.28 and _ready(self_f, 2):
			out.append({"type": "ability", "slot": 2})
			return
		if self_f.data.character_abilities_enabled() and rng.randf() < 0.12 and _ready_id(self_f, "iron_pulse"):
			out.append({"type": "ability", "slot": 4})
			return
		holding_block = false
		out.append({"type": "attack_down"})
		if rng.randf() < 0.22 and self_f.stamina > 25.0:
			pending.append({"t": 0.55, "type": "attack_up"})
		else:
			pending.append({"t": 0.07, "type": "attack_up"})

func _move_for(self_f: FighterSim, opp: FighterSim) -> Vector2:
	var dist := Space.xz_distance(self_f.pos, opp.pos)
	if self_f.action in ["hitstun", "cc", "dodge", "dead"]:
		return Vector2.ZERO
	if self_f.weapon().kind == "bow":
		var preferred := profile.preferred_bow_range
		if dist < preferred - 2.5:
			return Vector2(strafe * 0.85, -1.0)
		if dist > preferred + 2.0:
			return Vector2(strafe * 0.4, 0.9)
		return Vector2(strafe, 0.0)
	if dist > 2.55:
		return Vector2(strafe * 0.15, 1.0)
	return Vector2(strafe * 0.7, 0.05)

func _aim(self_f: FighterSim, opp: FighterSim) -> Vector3:
	var origin := self_f.pos + Vector3(0, self_f.data.tuning.muzzle_height, 0)
	var target := opp.pos + Vector3(0, aim_height, 0)
	return (target - origin).normalized()

func _ready(self_f: FighterSim, slot: int) -> bool:
	var ab := self_f.ability_for_slot(slot)
	if ab == null:
		return false
	return self_f.cooldown_remaining(ab.id) <= 0.0 and self_f.stamina >= ab.stamina_cost

func _ready_id(self_f: FighterSim, ability_id: String) -> bool:
	var ab: AbilityData = self_f.data.ability(ability_id)
	return self_f.cooldown_remaining(ability_id) <= 0.0 and self_f.stamina >= ab.stamina_cost
