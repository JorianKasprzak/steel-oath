class_name FighterSim
extends RefCounted

var data: GameData
var id: int = 0
var pos := Vector3.ZERO
var prev_pos := Vector3.ZERO
var yaw := 0.0
var look_yaw := 0.0
var aim_dir := Vector3(0, 0, -1)
var move_input := Vector2.ZERO
var sprint := false
var wants_block := false
var ads := false
var attack_held := false
var input_locked := false

var health := 1000.0
var stamina := 100.0
var posture := 100.0
var stamina_delay := 0.0
var posture_delay := 0.0
var weapon_index := 0
var swap_cd := 0.0
var breakaway_cd := 0.0

var action := "idle"
var phase := ""
var phase_time := 0.0
var action_time := 0.0
var charge_time := 0.0
var combo_index := 0
var swing: Dictionary = {}
var swing_hit := false
var swing_serial := 0
var current_ability_id := ""
var hyper_armor := false
var iframes := 0.0
var iframe_fresh := false
var block_age := -1.0
var block_started := false
var hitstun_total := 0.0
var dodge_dir := Vector3.FORWARD
var dash_dir := Vector3.FORWARD

var block_drain_mult := 1.0
var posture_bonus := 0.0
var bulwark_time := 0.0
var damage_buff := 0.0
var damage_buff_time := 0.0
var poison_dps := 0.0
var poison_time := 0.0

var cc := CCTracker.new()
var cooldowns: Dictionary = {}
var commands: Array = []
var events: Array = []
var attacks_started := 0
var shots_fired := 0
var rng := RandomNumberGenerator.new()
var acted := false

func _init(fighter_id: int, game_data: GameData) -> void:
	id = fighter_id
	data = game_data
	cc.configure(data.tuning)
	health = data.tuning.max_health
	stamina = data.tuning.max_stamina
	posture = data.tuning.max_posture
	rng.seed = 1000 + fighter_id * 17

func weapon() -> WeaponData:
	return data.weapon(data.kit.weapon_ids[weapon_index])

func ability_for_slot(slot: int) -> AbilityData:
	if slot >= 3:
		if not data.character_abilities_enabled():
			return null
		var list := data.kit.character_ability_ids
		var index := slot - 3
		if index < 0 or index >= list.size():
			return null
		return data.ability(list[index])
	var ids := weapon().ability_ids
	if slot < 0 or slot >= ids.size():
		return null
	return data.ability(ids[slot])

func cooldown_remaining(ability_id: String) -> float:
	return float(cooldowns.get(ability_id, 0.0))

func enqueue(cmd: Dictionary) -> void:
	commands.append(cmd)

func reset_for_round(spawn: Vector3, face_yaw: float, keep_weapon: bool) -> void:
	var kept := weapon_index
	pos = spawn
	prev_pos = spawn
	yaw = face_yaw
	look_yaw = face_yaw
	aim_dir = Space.forward(face_yaw)
	move_input = Vector2.ZERO
	sprint = false
	wants_block = false
	ads = false
	attack_held = false
	input_locked = false
	health = data.tuning.max_health
	stamina = data.tuning.max_stamina
	posture = data.tuning.max_posture
	stamina_delay = 0.0
	posture_delay = 0.0
	swap_cd = 0.0
	breakaway_cd = 0.0
	action = "idle"
	phase = ""
	phase_time = 0.0
	action_time = 0.0
	charge_time = 0.0
	combo_index = 0
	swing = {}
	swing_hit = false
	current_ability_id = ""
	hyper_armor = false
	iframes = 0.0
	iframe_fresh = false
	block_age = -1.0
	block_started = false
	hitstun_total = 0.0
	block_drain_mult = 1.0
	posture_bonus = 0.0
	bulwark_time = 0.0
	damage_buff = 0.0
	damage_buff_time = 0.0
	poison_dps = 0.0
	poison_time = 0.0
	cc.clear()
	cooldowns.clear()
	commands.clear()
	events.clear()
	weapon_index = kept if keep_weapon else 0

func tick(dt: float) -> void:
	block_started = false
	_handle_commands()
	_advance(dt)
	_move(dt)
	_tick_resources(dt)
	_update_hyper()
	if action == "cc" and not cc.hard_locked():
		_end_action()

func can_cancel_into(into: String) -> bool:
	if health <= 0.0 or action == "dead":
		return false
	if cc.hard_locked():
		return false
	if input_locked:
		return false
	if action in ["idle", "move"]:
		return true
	if action == "block":
		return into in ["tap", "draw", "dodge", "ability", "char_ability", "swap"]
	if action in ["hitstun", "cc", "dodge", "swap", "charge", "dead"]:
		return false
	return data.cancel.allows(action, phase, phase_time, into)

func startup_remaining() -> float:
	if phase != "startup":
		return 0.0
	return max(0.0, float(swing.get("startup", 0.0)) - phase_time)

func build_hit() -> Dictionary:
	return {
		"damage": float(swing.get("damage", 0.0)) * _outgoing_mult(),
		"block_drain": float(swing.get("block_drain", 0.0)),
		"posture": float(swing.get("posture", 0.0)),
		"hitstun": float(swing.get("hitstun", 0.0)),
		"unblockable": bool(swing.get("unblockable", false)),
		"heavy": bool(swing.get("heavy", false)),
		"root": float(swing.get("root", 0.0)),
		"slow_pct": float(swing.get("slow_pct", 0.0)),
		"slow_duration": float(swing.get("slow_duration", 0.0)),
		"stun": float(swing.get("stun", 0.0)),
		"poison_dps": float(swing.get("poison_dps", 0.0)),
		"poison_duration": float(swing.get("poison_duration", 0.0)),
		"knockdown": 0.0,
		"headshot": false,
		"attacker": id,
	}

func receive_hit(hit: Dictionary) -> Dictionary:
	var result := {"outcome": "none", "damage": 0.0, "chip": 0.0, "counter_stun": 0.0}
	if health <= 0.0 or action == "dead":
		result.outcome = "dead"
		return result
	if iframes > 0.0:
		result.outcome = "iframe"
		return result
	if action == "ability" and str(swing.get("kind", "")) == "counter" and phase == "active":
		result.outcome = "countered"
		result.counter_stun = float(swing.get("counter_stun", 0.85))
		_on_counter_success()
		return result
	var unblockable := bool(hit.get("unblockable", false))
	if action == "block" and weapon().can_block and not unblockable:
		if block_age >= 0.0 and block_age <= data.tuning.deflect_window:
			result.outcome = "deflect"
			stamina = max(0.0, stamina - data.tuning.deflect_stamina_cost)
			stamina_delay = data.tuning.stamina_regen_delay
			return result
		var drain := float(hit.get("block_drain", 10.0)) * block_drain_mult
		if stamina < drain:
			stamina = 0.0
			stamina_delay = data.tuning.stamina_regen_delay
			result.outcome = "guard_break"
			begin_hitstun(data.tuning.guard_break_stagger)
			return result
		stamina -= drain
		stamina_delay = data.tuning.stamina_regen_delay
		posture = max(0.0, posture - float(hit.get("posture", 0.0)))
		posture_delay = data.tuning.posture_regen_delay
		var chip_ratio := data.tuning.chip_heavy if bool(hit.get("heavy", false)) else data.tuning.chip_light
		var chip := float(hit.get("damage", 0.0)) * chip_ratio
		health -= chip
		result.chip = chip
		result.outcome = "block"
		check_posture_break()
		_check_death()
		return result
	var dmg := float(hit.get("damage", 0.0))
	health -= dmg
	result.damage = dmg
	result.outcome = "hit"
	_apply_hit_status(hit)
	posture = max(0.0, posture - float(hit.get("posture", 0.0)) * 0.35)
	if float(hit.get("posture", 0.0)) > 0.0:
		posture_delay = data.tuning.posture_regen_delay
	check_posture_break()
	_check_death()
	return result

func begin_hitstun(time: float) -> void:
	if health <= 0.0 or action == "dead":
		return
	action = "hitstun"
	phase = "stun"
	phase_time = 0.0
	hitstun_total = time
	swing_hit = true
	ads = false
	attack_held = false
	hyper_armor = false
	current_ability_id = ""

func begin_cc() -> void:
	if health <= 0.0 or action == "dead":
		return
	action = "cc"
	phase = "locked"
	phase_time = 0.0
	swing_hit = true
	ads = false
	attack_held = false
	hyper_armor = false
	current_ability_id = ""

func check_posture_break() -> void:
	if posture > 0.0 or health <= 0.0 or action == "dead":
		return
	posture = data.tuning.posture_break_reset
	var applied := cc.apply_hard("knockdown", data.tuning.posture_break_knockdown)
	if applied > 0.0:
		begin_cc()
		events.append({"type": "posture_break", "id": id})

func try_breakaway() -> bool:
	if not (cc.hard_locked() or cc.rooted()):
		return false
	if breakaway_cd > 0.0 or stamina < data.tuning.breakaway_cost:
		return false
	stamina -= data.tuning.breakaway_cost
	stamina_delay = data.tuning.stamina_regen_delay
	breakaway_cd = data.tuning.breakaway_lockout
	cc.cleanse_hard(data.tuning.breakaway_immunity)
	_end_action()
	events.append({"type": "breakaway", "id": id})
	return true

func _handle_commands() -> void:
	acted = false
	for cmd in commands:
		var kind := str(cmd.get("type", ""))
		if input_locked and kind != "locomotion":
			continue
		match kind:
			"locomotion":
				move_input = cmd.get("move", Vector2.ZERO)
				look_yaw = float(cmd.get("look_yaw", look_yaw))
				aim_dir = cmd.get("aim", aim_dir)
				sprint = bool(cmd.get("sprint", false))
				wants_block = bool(cmd.get("block", false))
			"attack_down":
				_on_attack_down()
			"attack_up":
				_on_attack_up()
			"block_down":
				wants_block = true
				_on_block_edge()
			"block_up":
				wants_block = false
			"dodge":
				_try_dodge()
			"ability":
				_try_ability(int(cmd.get("slot", 0)))
			"swap":
				_try_swap(int(cmd.get("index", 0)))
			"swap_other":
				_try_swap(1 - weapon_index)
	commands.clear()
	if input_locked:
		return
	if not acted:
		_refresh_block_hold()
	elif weapon().kind == "bow":
		ads = wants_block

func _on_attack_down() -> void:
	acted = true
	attack_held = true
	if weapon().kind == "bow":
		if action == "draw":
			return
		if can_cancel_into("draw"):
			_start_draw()
		return
	if action == "light" and phase == "recovery" and can_cancel_into("light"):
		if combo_index + 1 < weapon().max_combo:
			_start_light(combo_index + 1)
			return
	if can_cancel_into("tap"):
		_start_tap()

func _on_attack_up() -> void:
	acted = true
	attack_held = false
	if weapon().kind == "bow":
		if action == "draw":
			_release_shot()
		return
	if action == "tap":
		_start_light(0)
	elif action == "charge":
		_release_heavy()

func _on_block_edge() -> void:
	acted = true
	if weapon().kind == "bow":
		ads = true
		return
	if action != "block" and _can_enter_block(true):
		_enter_block()

func _refresh_block_hold() -> void:
	if weapon().kind == "bow":
		ads = wants_block
		return
	ads = false
	if action == "block" and not wants_block:
		_end_action()
		return
	if wants_block and action != "block" and _can_enter_block(false):
		_enter_block()

func _can_enter_block(from_edge: bool) -> bool:
	if not weapon().can_block or action == "block":
		return false
	if action in ["idle", "move", "tap"]:
		return true
	if not from_edge:
		return false
	if phase != "recovery":
		return false
	return data.cancel.allows(action, "recovery", phase_time, "dodge")

func _try_dodge() -> void:
	acted = true
	if cc.hard_locked() or cc.rooted():
		try_breakaway()
		return
	if not can_cancel_into("dodge"):
		return
	if stamina < data.tuning.dodge_cost:
		return
	stamina -= data.tuning.dodge_cost
	stamina_delay = data.tuning.stamina_regen_delay
	var wish := _wish()
	dodge_dir = wish.normalized() if wish.length() > 0.1 else -Space.forward(yaw)
	action = "dodge"
	phase = "travel"
	phase_time = 0.0
	iframes = data.tuning.dodge_iframes
	iframe_fresh = true
	ads = false
	attack_held = false
	swing = {}
	swing_hit = false
	hyper_armor = false
	current_ability_id = ""
	yaw = Space.yaw_toward(Vector3.ZERO, dodge_dir)

func _try_ability(slot: int) -> void:
	acted = true
	var ab := ability_for_slot(slot)
	if ab == null:
		return
	var into := "char_ability" if slot >= 3 else "ability"
	if not can_cancel_into(into):
		return
	if cooldown_remaining(ab.id) > 0.0 or stamina < ab.stamina_cost:
		return
	if cc.rooted() and ab.dash_distance > 0.0:
		return
	stamina -= ab.stamina_cost
	if ab.stamina_cost > 0.0:
		stamina_delay = data.tuning.stamina_regen_delay
	cooldowns[ab.id] = ab.cooldown
	_begin_ability(ab)
	attacks_started += 1

func _try_swap(index: int) -> void:
	acted = true
	var count := data.kit.weapon_ids.size()
	if index < 0 or index >= count or index == weapon_index:
		return
	if swap_cd > 0.0 or not can_cancel_into("swap"):
		return
	weapon_index = index
	swap_cd = data.tuning.swap_cooldown
	ads = false
	attack_held = false
	action = "swap"
	phase = "lock"
	phase_time = 0.0
	swing = {}
	swing_hit = false
	hyper_armor = false
	current_ability_id = ""
	events.append({"type": "swap", "id": id, "weapon": weapon().id})

func _start_tap() -> void:
	action = "tap"
	phase = "windup"
	phase_time = 0.0
	swing = {}
	swing_hit = false
	yaw = look_yaw

func _start_draw() -> void:
	action = "draw"
	phase = "charge"
	phase_time = 0.0
	charge_time = 0.0
	swing = {}
	swing_hit = false
	yaw = look_yaw

func _start_charge() -> void:
	var w := weapon()
	if w.heavy_id == "":
		_start_light(0)
		return
	var atk := data.attack(w.heavy_id)
	if stamina < atk.stamina_cost:
		_end_action()
		return
	stamina -= atk.stamina_cost
	stamina_delay = data.tuning.stamina_regen_delay
	action = "charge"
	phase = "charge"
	phase_time = 0.0
	charge_time = 0.0
	yaw = look_yaw
	swing = {}
	swing_hit = false

func _start_light(index: int) -> bool:
	var w := weapon()
	if index < 0 or index >= w.light_ids.size():
		return false
	var atk := data.attack(w.light_ids[index])
	if stamina < atk.stamina_cost:
		return false
	stamina -= atk.stamina_cost
	stamina_delay = data.tuning.stamina_regen_delay
	combo_index = index
	_begin_from_attack(atk, "light", atk.damage, atk.unblockable)
	attacks_started += 1
	return true

func _release_heavy() -> void:
	var w := weapon()
	if w.heavy_id == "":
		_end_action()
		return
	var atk := data.attack(w.heavy_id)
	var ratio := 1.0
	if atk.charge_full > 0.0:
		ratio = clampf(charge_time / atk.charge_full, 0.0, 1.0)
	var dmg := lerpf(atk.damage_min, atk.damage_full, ratio)
	var unblock := atk.unblockable or (atk.unblockable_at_full and ratio >= 0.999)
	_begin_from_attack(atk, "heavy", dmg, unblock)
	swing["heavy"] = true
	attacks_started += 1

func _release_shot() -> void:
	var w := weapon()
	var tier := DrawMath.tier(w, charge_time)
	var spread := w.ads_spread_deg if ads else w.hip_spread_deg
	var dir := aim_dir
	if dir.length_squared() < 0.0001:
		dir = Space.forward(yaw)
	dir = _apply_spread(dir.normalized(), spread)
	var origin := pos + Vector3(0, data.tuning.muzzle_height, 0) + dir * 0.35
	_emit_projectile(origin, dir * float(tier["speed"]), w.base_damage * float(tier["mult"]) * _outgoing_mult(), false, "red", 0.0, 0.0, w)
	stamina = max(0.0, stamina - data.tuning.bow_stamina)
	stamina_delay = data.tuning.stamina_regen_delay
	action = "shot"
	phase = "recovery"
	phase_time = 0.0
	swing = {"startup": 0.0, "active": 0.0, "recovery": w.shot_recovery, "kind": "shot", "telegraph": "none", "dash": 0.0}
	swing_hit = false
	shots_fired += 1
	attacks_started += 1

func _begin_from_attack(atk: AttackData, action_name: String, dmg: float, unblock: bool) -> void:
	yaw = look_yaw
	action = action_name
	phase = "startup"
	phase_time = 0.0
	action_time = 0.0
	swing_hit = false
	hyper_armor = false
	current_ability_id = ""
	swing_serial += 1
	var telegraph := "gold" if unblock else "red"
	swing = {
		"damage": dmg,
		"range": atk.range,
		"arc": atk.arc_deg,
		"block_drain": atk.block_drain,
		"posture": atk.posture_damage,
		"hitstun": atk.hitstun,
		"unblockable": unblock,
		"lunge": atk.lunge,
		"heavy": atk.heavy,
		"startup": atk.startup,
		"active": atk.active,
		"recovery": atk.recovery,
		"kind": "strike",
		"telegraph": telegraph,
		"root": 0.0,
		"slow_pct": 0.0,
		"slow_duration": 0.0,
		"stun": 0.0,
		"poison_dps": 0.0,
		"poison_duration": 0.0,
		"dash": 0.0,
		"counter_stun": 0.0,
		"damage_buff": 0.0,
		"buff_duration": 0.0,
	}

func _begin_ability(ab: AbilityData) -> void:
	yaw = look_yaw
	action = "ability"
	phase = "startup"
	phase_time = 0.0
	action_time = 0.0
	swing_hit = false
	hyper_armor = false
	current_ability_id = ab.id
	swing_serial += 1
	var wish := _wish()
	if ab.kind == "hop_shot":
		dash_dir = -Space.forward(yaw)
	elif wish.length() > 0.1:
		dash_dir = wish.normalized()
	else:
		dash_dir = Space.forward(yaw)
	swing = {
		"damage": ab.damage,
		"range": ab.range,
		"arc": ab.arc_deg,
		"block_drain": ab.block_drain,
		"posture": ab.posture_damage,
		"hitstun": ab.hitstun,
		"unblockable": ab.unblockable,
		"lunge": 0.0,
		"heavy": false,
		"startup": ab.startup,
		"active": ab.active,
		"recovery": ab.recovery,
		"kind": ab.kind,
		"telegraph": ab.telegraph,
		"root": ab.root_duration,
		"slow_pct": ab.slow_pct,
		"slow_duration": ab.slow_duration,
		"stun": ab.stun_duration,
		"poison_dps": ab.poison_dps,
		"poison_duration": ab.poison_duration,
		"dash": ab.dash_distance,
		"counter_stun": ab.counter_stun,
		"damage_buff": ab.damage_buff,
		"buff_duration": ab.buff_duration,
		"projectile_speed": ab.projectile_speed,
		"projectile_count": ab.projectile_count,
		"aoe_radius": ab.aoe_radius,
		"draw_multiplier": ab.draw_multiplier,
		"ability_id": ab.id,
	}
	if ab.iframe_time > 0.0:
		iframes = max(iframes, ab.iframe_time)
		iframe_fresh = true
	if ab.kind == "buff":
		block_drain_mult = ab.block_drain_mult
		posture_bonus = ab.posture_regen_bonus
		bulwark_time = ab.buff_duration
		if ab.damage_buff > 0.0:
			damage_buff = ab.damage_buff
			damage_buff_time = ab.buff_duration

func _advance(dt: float) -> void:
	match action:
		"tap":
			phase_time += dt
			if not attack_held:
				_start_light(0)
			elif phase_time >= data.tuning.tap_window:
				_start_charge()
		"charge":
			if attack_held:
				charge_time += dt
			var heavy := data.attack(weapon().heavy_id)
			if (not attack_held) or charge_time >= heavy.charge_full:
				_release_heavy()
		"draw":
			if attack_held:
				var cap := weapon().short_max_time + 0.35
				charge_time = min(charge_time + dt, cap)
		"light", "heavy", "ability", "shot":
			_advance_timed(dt)
		"dodge":
			phase_time += dt
			if phase_time >= data.tuning.dodge_duration:
				iframes = 0.0
				_end_action()
		"swap":
			phase_time += dt
			if phase_time >= data.tuning.swap_lock:
				_end_action()
		"hitstun":
			phase_time += dt
			if phase_time >= hitstun_total:
				_end_action()
		_:
			pass

func _advance_timed(dt: float) -> void:
	phase_time += dt
	action_time += dt
	var startup := float(swing.get("startup", 0.0))
	var active := float(swing.get("active", 0.0))
	var recovery := float(swing.get("recovery", 0.2))
	if phase == "startup" and phase_time >= startup:
		phase = "active"
		phase_time = phase_time - startup
		_on_enter_active()
	if phase == "active" and phase_time >= active:
		_on_leave_active()
		phase = "recovery"
		phase_time = phase_time - active
	if phase == "recovery" and phase_time >= recovery:
		_end_action()

func _on_enter_active() -> void:
	var kind := str(swing.get("kind", ""))
	if kind == "volley":
		_spawn_volley()
	elif kind == "shot":
		_spawn_ability_arrow(aim_dir)

func _on_leave_active() -> void:
	if str(swing.get("kind", "")) == "hop_shot":
		_spawn_ability_arrow(Space.forward(yaw))

func _move(dt: float) -> void:
	prev_pos = pos
	var speed_mult := cc.speed_mult()
	if action == "dodge":
		pos += dodge_dir * (data.tuning.dodge_distance / data.tuning.dodge_duration) * dt
	elif action == "ability" and phase == "active" and float(swing.get("dash", 0.0)) > 0.0:
		var active_t: float = max(0.001, float(swing.get("active", 0.2)))
		pos += dash_dir * (float(swing["dash"]) / active_t) * dt
	elif action in ["idle", "move", "block", "draw", "tap"] and speed_mult > 0.0:
		var wish := _wish()
		var sp := data.tuning.walk_speed
		var sprinting := sprint and wish.length() > 0.1 and action in ["idle", "move"] and stamina > 1.0
		if sprinting:
			sp = data.tuning.sprint_speed
			stamina = max(0.0, stamina - data.tuning.sprint_stamina_per_sec * dt)
			stamina_delay = data.tuning.stamina_regen_delay
		if action == "block":
			sp *= data.tuning.block_move_mult
		if ads:
			sp *= data.tuning.ads_move_mult
		if action == "draw":
			sp *= 0.8
		pos += wish * sp * speed_mult * dt
		if wish.length() > 0.1 and action == "idle":
			action = "move"
		elif wish.length() <= 0.1 and action == "move":
			action = "idle"
		if action in ["idle", "move", "block", "draw", "tap"]:
			yaw = look_yaw
	elif action in ["light", "heavy"] and phase == "active":
		var lunge := float(swing.get("lunge", 0.0))
		var active_t: float = max(0.001, float(swing.get("active", 0.1)))
		if lunge > 0.0:
			pos += Space.forward(yaw) * (lunge / active_t) * dt
	_clamp_world()

func _tick_resources(dt: float) -> void:
	if iframes > 0.0 and not iframe_fresh:
		iframes = max(0.0, iframes - dt)
	iframe_fresh = false
	if breakaway_cd > 0.0:
		breakaway_cd = max(0.0, breakaway_cd - dt)
	if swap_cd > 0.0:
		swap_cd = max(0.0, swap_cd - dt)
	if action == "block":
		if block_started:
			block_started = false
		else:
			block_age += dt
	else:
		block_age = -1.0
	for key in cooldowns.keys():
		cooldowns[key] = max(0.0, float(cooldowns[key]) - dt)
	if stamina_delay > 0.0:
		stamina_delay = max(0.0, stamina_delay - dt)
	elif action != "block" and stamina < data.tuning.max_stamina:
		var sprinting := sprint and move_input.length() > 0.1 and action in ["idle", "move"]
		if not sprinting:
			stamina = min(data.tuning.max_stamina, stamina + data.tuning.stamina_regen * dt)
	if posture_delay > 0.0:
		posture_delay = max(0.0, posture_delay - dt)
	else:
		posture = min(data.tuning.max_posture, posture + (data.tuning.posture_regen + posture_bonus) * dt)
	if bulwark_time > 0.0:
		bulwark_time = max(0.0, bulwark_time - dt)
		if bulwark_time <= 0.0:
			block_drain_mult = 1.0
			posture_bonus = 0.0
	if damage_buff_time > 0.0:
		damage_buff_time = max(0.0, damage_buff_time - dt)
		if damage_buff_time <= 0.0:
			damage_buff = 0.0
	if poison_time > 0.0:
		health -= poison_dps * dt
		poison_time = max(0.0, poison_time - dt)
		if poison_time <= 0.0:
			poison_dps = 0.0
		_check_death()
	cc.tick(dt)

func _update_hyper() -> void:
	hyper_armor = false
	if action == "charge" and charge_time >= data.tuning.heavy_hyper_armor_at:
		hyper_armor = true
	elif action == "heavy" and phase != "recovery":
		hyper_armor = true

func _apply_hit_status(hit: Dictionary) -> void:
	if float(hit.get("root", 0.0)) > 0.0:
		cc.apply_hard("root", float(hit["root"]))
	if float(hit.get("stun", 0.0)) > 0.0:
		cc.apply_hard("stun", float(hit["stun"]))
	if float(hit.get("knockdown", 0.0)) > 0.0:
		cc.apply_hard("knockdown", float(hit["knockdown"]))
	if float(hit.get("slow_pct", 0.0)) > 0.0:
		cc.apply_slow(float(hit["slow_pct"]), float(hit.get("slow_duration", 0.0)))
	if float(hit.get("poison_dps", 0.0)) > 0.0:
		poison_dps = max(poison_dps, float(hit["poison_dps"]))
		poison_time = max(poison_time, float(hit.get("poison_duration", 0.0)))
	if hyper_armor:
		return
	if cc.hard_locked():
		begin_cc()
	elif float(hit.get("hitstun", 0.0)) > 0.0:
		begin_hitstun(float(hit["hitstun"]))

func _on_counter_success() -> void:
	var buff := float(swing.get("damage_buff", 0.0))
	var dur := float(swing.get("buff_duration", 0.0))
	if buff > 0.0:
		damage_buff = buff
		damage_buff_time = dur
	_end_action()

func _spawn_volley() -> void:
	var w := weapon()
	var origin := pos + Vector3(0, data.tuning.muzzle_height, 0)
	var aim := aim_dir if aim_dir.length_squared() > 0.001 else Space.forward(yaw)
	var center := ProjectileMath.ground_aim(origin, aim, 28.0)
	var offsets: Array[Vector3] = [
		Vector3(0, 0, 0),
		Vector3(1.3, 0, 0.4),
		Vector3(-1.2, 0, 0.6),
		Vector3(0.5, 0, -1.3),
		Vector3(-0.6, 0, -1.1),
	]
	var count: int = mini(int(swing.get("projectile_count", 5)), offsets.size())
	var speed := float(swing.get("projectile_speed", 42.0))
	for i in count:
		var target: Vector3 = center + offsets[i]
		var vel := ProjectileMath.ballistic_velocity(origin, target + Vector3(0, 0.15, 0), speed, data.tuning.gravity)
		if vel == Vector3.ZERO:
			vel = (target - origin + Vector3(0, 2.2, 0)).normalized() * speed
		_emit_projectile(origin, vel, float(swing.get("damage", 30.0)) * _outgoing_mult(), bool(swing.get("unblockable", false)), str(swing.get("telegraph", "gold")), 0.0, 0.0, w)

func _spawn_ability_arrow(dir: Vector3) -> void:
	if dir.length_squared() < 0.001:
		dir = Space.forward(yaw)
	dir = dir.normalized()
	var w := weapon()
	var origin := pos + Vector3(0, data.tuning.muzzle_height, 0) + dir * 0.4
	var dmg := float(swing.get("damage", 0.0))
	if dmg <= 0.0:
		var base := w.base_damage if w.kind == "bow" else 86.0
		dmg = base * float(swing.get("draw_multiplier", 1.0))
	_emit_projectile(origin, dir * float(swing.get("projectile_speed", 50.0)), dmg * _outgoing_mult(), bool(swing.get("unblockable", false)), str(swing.get("telegraph", "red")), float(swing.get("poison_dps", 0.0)), float(swing.get("poison_duration", 0.0)), w)

func _emit_projectile(origin: Vector3, velocity: Vector3, amount: float, unblockable: bool, telegraph: String, poison: float, poison_duration: float, w: WeaponData) -> void:
	events.append({
		"type": "spawn_projectile",
		"owner": id,
		"origin": origin,
		"velocity": velocity,
		"gravity": data.tuning.gravity,
		"damage": amount,
		"headshot_mult": w.headshot_mult,
		"radius": 0.08,
		"unblockable": unblockable,
		"block_drain": w.arrow_block_drain if w.kind == "bow" else 16.0,
		"posture": w.arrow_posture if w.kind == "bow" else 8.0,
		"hitstun": w.arrow_hitstun if w.kind == "bow" else 0.22,
		"heavy": false,
		"poison_dps": poison,
		"poison_duration": poison_duration,
		"lifetime": w.arrow_lifetime if w.kind == "bow" else 2.4,
		"telegraph": telegraph,
		"kind": "arrow",
	})

func _apply_spread(dir: Vector3, degrees: float) -> Vector3:
	if degrees <= 0.01:
		return dir
	var yaw_off := deg_to_rad(rng.randf_range(-degrees, degrees))
	var pitch_off := deg_to_rad(rng.randf_range(-degrees, degrees) * 0.45)
	return (Basis(Vector3.UP, yaw_off) * Basis(Vector3.RIGHT, pitch_off) * dir).normalized()

func _wish() -> Vector3:
	var v := move_input
	if v.length() < 0.05:
		return Vector3.ZERO
	if v.length() > 1.0:
		v = v.normalized()
	return Space.right(look_yaw) * v.x + Space.forward(look_yaw) * v.y

func _outgoing_mult() -> float:
	if damage_buff_time > 0.0:
		return 1.0 + damage_buff
	return 1.0

func _enter_block() -> void:
	action = "block"
	phase = "hold"
	phase_time = 0.0
	block_age = 0.0
	block_started = true
	swing = {}
	swing_hit = false
	attack_held = false
	current_ability_id = ""

func _end_action() -> void:
	action = "idle"
	phase = ""
	phase_time = 0.0
	action_time = 0.0
	swing = {}
	swing_hit = false
	hyper_armor = false
	current_ability_id = ""
	combo_index = 0
	if health > 0.0 and cc.hard_locked():
		begin_cc()

func _clamp_world() -> void:
	var arena := data.arena
	var half := arena.half_extent - 0.2
	pos.x = clampf(pos.x, -half, half)
	pos.z = clampf(pos.z, -half, half)
	pos.y = 0.0
	var body := data.tuning.body_radius * 0.65
	for i in arena.pillar_points.size():
		var p: Vector2 = arena.pillar_points[i]
		var center := Vector3(p.x, 0.0, p.y)
		var delta := Vector3(pos.x - center.x, 0.0, pos.z - center.z)
		var min_d := arena.pillar_radius + body
		if delta.length() < min_d and delta.length() > 0.0001:
			var pushed := center + delta.normalized() * min_d
			pos.x = pushed.x
			pos.z = pushed.z
		elif delta.length() <= 0.0001:
			pos.x += min_d

func _check_death() -> void:
	if health <= 0.0 and action != "dead":
		health = 0.0
		action = "dead"
		phase = "dead"
		ads = false
		hyper_armor = false
		attack_held = false
		events.append({"type": "death", "id": id})
