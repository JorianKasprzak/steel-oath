extends SceneTree

## Writes the original combat numbers into data/*.tres.
## The .tres files are what the game loads. Re-running this overwrites tuning.

func _init() -> void:
	_tuning()
	_attacks()
	_abilities()
	_weapons()
	_kit()
	_cancel()
	_arena()
	_profiles()
	print("baked data")
	quit()

func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("save %s failed %s" % [path, err])

func _tuning() -> void:
	var t := Tuning.new()
	t.max_health = 1000.0
	t.max_stamina = 100.0
	t.max_posture = 100.0
	t.stamina_regen = 28.0
	t.stamina_regen_delay = 0.75
	t.posture_regen = 18.0
	t.posture_regen_delay = 1.6
	t.posture_break_reset = 30.0
	t.posture_break_knockdown = 1.1
	t.dodge_cost = 45.0
	t.dodge_duration = 0.52
	t.dodge_iframes = 0.28
	t.dodge_distance = 4.6
	t.deflect_window = 0.16
	t.deflect_stamina_cost = 8.0
	t.deflect_posture_damage = 40.0
	t.deflect_stagger = 0.70
	t.guard_break_stagger = 1.05
	t.block_move_mult = 0.45
	t.chip_light = 0.0
	t.chip_heavy = 0.15
	t.swap_cooldown = 1.0
	t.swap_lock = 0.22
	t.breakaway_cost = 45.0
	t.breakaway_lockout = 6.0
	t.breakaway_immunity = 1.0
	t.cc_dr_multipliers = PackedFloat32Array([1.0, 0.5, 0.25])
	t.cc_immunity_duration = 4.0
	t.cc_dr_reset = 10.0
	t.walk_speed = 5.4
	t.sprint_speed = 7.6
	t.sprint_stamina_per_sec = 10.0
	t.tap_window = 0.15
	t.heavy_hyper_armor_at = 0.15
	t.ads_move_mult = 0.50
	t.bow_stamina = 6.0
	t.head_height = 1.58
	t.head_radius = 0.22
	t.body_bottom = 0.35
	t.body_height = 1.15
	t.body_radius = 0.38
	t.muzzle_height = 1.45
	t.gravity = 9.8
	t.round_time = 90.0
	t.rounds_to_win = 2
	t.countdown = 3.0
	t.round_end_pause = 2.4
	t.hitstop_hit = 0.045
	t.hitstop_heavy = 0.075
	t.hitstop_deflect = 0.065
	t.hitstop_headshot = 0.08
	_save(t, "res://data/tuning.tres")

func _atk(id: String, name: String, startup: float, active: float, recovery: float, damage: float, reach: float, arc: float, stamina: float, block: float, posture: float, hitstun: float, lunge: float) -> AttackData:
	var a := AttackData.new()
	a.id = id
	a.display_name = name
	a.startup = startup
	a.active = active
	a.recovery = recovery
	a.damage = damage
	a.range = reach
	a.arc_deg = arc
	a.stamina_cost = stamina
	a.block_drain = block
	a.posture_damage = posture
	a.hitstun = hitstun
	a.lunge = lunge
	return a

func _attacks() -> void:
	var a1 := _atk("ss_light_1", "Cut", 0.16, 0.10, 0.34, 72, 2.15, 90, 8, 14, 10, 0.28, 0.55)
	var a2 := _atk("ss_light_2", "Cross", 0.14, 0.10, 0.32, 78, 2.25, 85, 8, 14, 12, 0.30, 0.70)
	var a3 := _atk("ss_light_3", "Hew", 0.20, 0.12, 0.46, 112, 2.45, 100, 12, 20, 16, 0.40, 0.90)
	var heavy := _atk("ss_heavy", "Shield Bash", 0.10, 0.14, 0.48, 130, 2.05, 70, 18, 34, 28, 0.55, 0.45)
	heavy.damage_min = 130.0
	heavy.damage_full = 210.0
	heavy.charge_full = 0.70
	heavy.unblockable_at_full = true
	heavy.heavy = true
	_save(a1, "res://data/attacks/ss_light_1.tres")
	_save(a2, "res://data/attacks/ss_light_2.tres")
	_save(a3, "res://data/attacks/ss_light_3.tres")
	_save(heavy, "res://data/attacks/ss_heavy.tres")

func _ab(id: String, name: String, key: String, kind: String, cd: float, stamina: float, startup: float, active: float, recovery: float) -> AbilityData:
	var a := AbilityData.new()
	a.id = id
	a.display_name = name
	a.key_label = key
	a.kind = kind
	a.cooldown = cd
	a.stamina_cost = stamina
	a.startup = startup
	a.active = active
	a.recovery = recovery
	a.telegraph = "red"
	return a

func _abilities() -> void:
	var rush := _ab("aegis_rush", "Aegis Rush", "1", "strike", 16, 15, 0.10, 0.26, 0.30)
	rush.blurb = "Shield-first dash that roots on hit."
	rush.damage = 96
	rush.range = 2.3
	rush.arc_deg = 80
	rush.block_drain = 22
	rush.posture_damage = 18
	rush.hitstun = 0.35
	rush.dash_distance = 6.5
	rush.root_duration = 0.35
	var bulwark := _ab("bulwark", "Bulwark", "2", "buff", 22, 8, 0.08, 0.05, 0.16)
	bulwark.blurb = "Short stance. Blocks drain less stamina and posture returns faster."
	bulwark.buff_duration = 3.5
	bulwark.block_drain_mult = 0.55
	bulwark.posture_regen_bonus = 20
	bulwark.telegraph = "none"
	var ham := _ab("hamstring", "Hamstring", "3", "strike", 18, 12, 0.18, 0.12, 0.38)
	ham.blurb = "A low cut that slows."
	ham.damage = 90
	ham.range = 2.35
	ham.arc_deg = 70
	ham.block_drain = 16
	ham.posture_damage = 12
	ham.hitstun = 0.30
	ham.slow_pct = 0.40
	ham.slow_duration = 2.4
	var rain := _ab("rain_of_shafts", "Rain of Shafts", "1", "volley", 24, 14, 0.20, 0.12, 0.40)
	rain.blurb = "Five arcing arrows. Gold: they cannot be blocked."
	rain.damage = 36
	rain.unblockable = true
	rain.telegraph = "gold"
	rain.projectile_speed = 34
	rain.projectile_count = 5
	rain.aoe_radius = 2.8
	var venom := _ab("venom_barb", "Venom Barb", "2", "shot", 18, 10, 0.16, 0.08, 0.30)
	venom.blurb = "A poison arrow."
	venom.damage = 55
	venom.projectile_speed = 50
	venom.poison_dps = 16
	venom.poison_duration = 5.0
	venom.telegraph = "red"
	var kite := _ab("kite_shot", "Kite Shot", "3", "hop_shot", 14, 12, 0.06, 0.24, 0.22)
	kite.blurb = "Hop back with a brief invulnerable window, then loose."
	kite.dash_distance = 3.4
	kite.iframe_time = 0.16
	kite.draw_multiplier = 1.0
	kite.damage = 0
	kite.projectile_speed = 52
	kite.telegraph = "red"
	var step := _ab("closing_step", "Closing Step", "C", "dash", 16, 12, 0.04, 0.22, 0.12)
	step.blurb = "A short gap-closer with a sliver of invulnerability."
	step.dash_distance = 5.8
	step.iframe_time = 0.12
	step.telegraph = "none"
	var pulse := _ab("iron_pulse", "Iron Pulse", "V", "counter", 26, 10, 0.06, 0.38, 0.40)
	pulse.blurb = "Catch a hit to stagger the attacker and sharpen your next strikes."
	pulse.counter_stun = 0.85
	pulse.damage_buff = 0.15
	pulse.buff_duration = 3.5
	pulse.telegraph = "gold"
	for a in [rush, bulwark, ham, rain, venom, kite, step, pulse]:
		_save(a, "res://data/abilities/%s.tres" % a.id)

func _weapons() -> void:
	var sword := WeaponData.new()
	sword.id = "sword_shield"
	sword.display_name = "Sword & Shield"
	sword.role = "Tank"
	sword.kind = "melee"
	sword.can_block = true
	sword.light_ids = PackedStringArray(["ss_light_1", "ss_light_2", "ss_light_3"])
	sword.heavy_id = "ss_heavy"
	sword.ability_ids = PackedStringArray(["aegis_rush", "bulwark", "hamstring"])
	sword.max_combo = 3
	var bow := WeaponData.new()
	bow.id = "field_bow"
	bow.display_name = "Field Bow"
	bow.role = "Ranged DPS"
	bow.kind = "bow"
	bow.can_block = false
	bow.ability_ids = PackedStringArray(["rain_of_shafts", "venom_barb", "kite_shot"])
	bow.shot_recovery = 0.32
	bow.base_damage = 86.0
	bow.hip_max_time = 0.32
	bow.short_max_time = 0.78
	bow.hip_mult = 0.60
	bow.short_mult = 1.0
	bow.full_mult = 1.50
	bow.hip_speed = 40.0
	bow.short_speed = 52.0
	bow.full_speed = 64.0
	bow.hip_spread_deg = 2.2
	bow.ads_spread_deg = 0.15
	bow.headshot_mult = 1.3
	bow.arrow_block_drain = 16.0
	bow.arrow_posture = 8.0
	bow.arrow_hitstun = 0.22
	bow.arrow_lifetime = 2.6
	_save(sword, "res://data/weapons/sword_shield.tres")
	_save(bow, "res://data/weapons/field_bow.tres")

func _kit() -> void:
	var kit := CharacterKit.new()
	kit.id = "duelist"
	kit.display_name = "Duelist"
	kit.weapon_ids = PackedStringArray(["sword_shield", "field_bow"])
	kit.character_ability_ids = PackedStringArray(["closing_step", "iron_pulse"])
	_save(kit, "res://data/kit.tres")

func _cancel() -> void:
	var table := CancelTable.new()
	var rows := [
		["light", "recovery", "dodge", 0.04, 99.0],
		["light", "recovery", "ability", 0.06, 99.0],
		["light", "recovery", "char_ability", 0.06, 99.0],
		["light", "recovery", "swap", 0.00, 99.0],
		["light", "recovery", "light", 0.08, 0.30],
		["heavy", "recovery", "dodge", 0.22, 99.0],
		["heavy", "recovery", "swap", 0.10, 99.0],
		["ability", "recovery", "dodge", 0.05, 99.0],
		["ability", "recovery", "ability", 0.08, 99.0],
		["ability", "recovery", "char_ability", 0.05, 99.0],
		["ability", "recovery", "swap", 0.04, 99.0],
		["shot", "recovery", "dodge", 0.05, 99.0],
		["shot", "recovery", "ability", 0.08, 99.0],
		["shot", "recovery", "char_ability", 0.08, 99.0],
		["shot", "recovery", "swap", 0.00, 99.0],
		["draw", "charge", "dodge", 0.00, 99.0],
		["draw", "charge", "swap", 0.00, 99.0],
		["draw", "charge", "ability", 0.00, 99.0],
		["draw", "charge", "char_ability", 0.00, 99.0],
		["tap", "windup", "dodge", 0.00, 99.0],
		["tap", "windup", "swap", 0.00, 99.0],
		["tap", "windup", "ability", 0.00, 99.0],
		["tap", "windup", "char_ability", 0.00, 99.0],
	]
	var fa := PackedStringArray()
	var fp := PackedStringArray()
	var into := PackedStringArray()
	var mn := PackedFloat32Array()
	var mx := PackedFloat32Array()
	for row in rows:
		fa.append(row[0])
		fp.append(row[1])
		into.append(row[2])
		mn.append(row[3])
		mx.append(row[4])
	table.from_action = fa
	table.from_phase = fp
	table.into_action = into
	table.min_phase_time = mn
	table.max_phase_time = mx
	_save(table, "res://data/cancel_table.tres")

func _arena() -> void:
	var arena := ArenaData.new()
	arena.id = "the_circle"
	arena.display_name = "The Circle"
	arena.half_extent = 10.0
	arena.spawn_a = Vector3(-6, 0, 0)
	arena.spawn_b = Vector3(6, 0, 0)
	arena.yaw_a = Space.yaw_toward(arena.spawn_a, arena.spawn_b)
	arena.yaw_b = Space.yaw_toward(arena.spawn_b, arena.spawn_a)
	var pts := PackedVector2Array()
	pts.append(Vector2(4.2, 3.6))
	pts.append(Vector2(-4.2, 3.6))
	pts.append(Vector2(4.2, -3.6))
	pts.append(Vector2(-4.2, -3.6))
	arena.pillar_points = pts
	arena.pillar_radius = 0.55
	_save(arena, "res://data/arena.tres")

func _profiles() -> void:
	_profile("easy", "Easy", 0.48, 0.06, 0.40, 0.55, 0.40, 0.05, 12.0, 0.42)
	_profile("normal", "Normal", 0.28, 0.22, 0.62, 0.78, 0.62, 0.18, 11.0, 0.28)
	_profile("hard", "Hard", 0.16, 0.48, 0.80, 0.88, 0.80, 0.40, 10.5, 0.18)

func _profile(id: String, name: String, react: float, deflect: float, dodge: float, block: float, aggression: float, head: float, bow_range: float, think: float) -> void:
	var p := AIProfile.new()
	p.id = id
	p.display_name = name
	p.reaction_time = react
	p.deflect_chance = deflect
	p.dodge_chance = dodge
	p.block_chance = block
	p.aggression = aggression
	p.aim_head_chance = head
	p.preferred_bow_range = bow_range
	p.think_interval = think
	_save(p, "res://data/ai/%s.tres" % id)
