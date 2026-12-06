extends RefCounted

const DT := 1.0 / 60.0
var failures: Array = []

func run_all(data: GameData) -> int:
	var names := [
		"test_forward_and_reach",
		"test_stamina",
		"test_iframes",
		"test_deflect_block_guard",
		"test_draw_and_headshot",
		"test_projectile_drop",
		"test_ballistic",
		"test_cooldowns",
		"test_cancel_rules",
		"test_cc_and_breakaway",
		"test_hyper_armor_and_unblockable",
		"test_spec_lock",
		"test_ai_smoke",
		"test_character_ability_gate",
		"test_default_keybinds",
	]
	var failed := 0
	for name in names:
		var before := failures.size()
		call(name, data)
		var added := failures.size() - before
		if added == 0:
			print("PASS %s" % name)
		else:
			print("FAIL %s" % name)
			for i in range(before, failures.size()):
				print("  ", failures[i])
			failed += added
	return failed

func test_forward_and_reach(data: GameData) -> void:
	check(HitQuery.sector_hits(Vector3.ZERO, 0.0, 3.0, 90.0, Vector3(0, 0, -2), 0.3), "front hit")
	check(not HitQuery.sector_hits(Vector3.ZERO, 0.0, 3.0, 90.0, Vector3(0, 0, 2), 0.3), "back miss")
	var yaw := Space.yaw_toward(Vector3(-6, 0, 0), Vector3(6, 0, 0))
	var fwd := Space.forward(yaw)
	check(fwd.x > 0.9 and abs(fwd.z) < 0.1, "spawn facing +X got %s" % fwd)

func test_stamina(data: GameData) -> void:
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	near(f.stamina, 100.0, 0.01, "full stamina")
	f.enqueue({"type": "dodge"})
	f.tick(DT)
	near(f.stamina, 55.0, 0.01, "dodge costs 45")
	_until_not_dodge(f)
	f.enqueue({"type": "dodge"})
	f.tick(DT)
	near(f.stamina, 10.0, 0.01, "second dodge")
	_until_not_dodge(f)
	var before := f.stamina
	f.enqueue({"type": "dodge"})
	f.tick(DT)
	check(f.action != "dodge", "cannot dodge at 10 stamina")
	near(f.stamina, before, 0.01, "failed dodge is free")
	var held := f.stamina
	for _i in 8:
		f.tick(DT)
	near(f.stamina, held, 0.05, "regen waits out the delay")
	for _i in 120:
		f.tick(DT)
	check(f.stamina > held + 5.0, "stamina regens after the delay")

func test_iframes(data: GameData) -> void:
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.enqueue({"type": "dodge"})
	f.tick(DT)
	check(f.action == "dodge", "dodging")
	check(f.iframes > 0.2, "iframes active at the start")
	var early := f.receive_hit({"damage": 80.0, "hitstun": 0.3})
	check(str(early.outcome) == "iframe", "hit during iframes whiffs")
	near(f.health, data.tuning.max_health, 0.01, "no damage in iframes")
	for _i in 30:
		f.tick(DT)
	check(f.iframes <= 0.0, "iframes end before the roll does")
	var late := f.receive_hit({"damage": 80.0, "hitstun": 0.3})
	check(str(late.outcome) == "hit", "hit after iframes connects")
	near(f.health, data.tuning.max_health - 80.0, 0.01, "80 damage")

func test_deflect_block_guard(data: GameData) -> void:
	var sim := MatchSim.new(data)
	var attacker: FighterSim = sim.fighters[0]
	var defender: FighterSim = sim.fighters[1]
	var hit := {"damage": 100.0, "block_drain": 14.0, "posture": 20.0, "hitstun": 0.3, "unblockable": false, "heavy": false}
	defender.action = "block"
	defender.block_age = 0.05
	var deflected := sim.resolve_hit(attacker, defender, hit)
	check(str(deflected.outcome) == "deflect", "fresh block deflects")
	near(defender.health, 1000.0, 0.01, "deflect deals no health damage")
	check(attacker.action == "hitstun", "deflect staggers the attacker")
	near(attacker.posture, 60.0, 0.01, "deflect drains 40 posture")
	attacker.action = "idle"
	attacker.hyper_armor = false
	attacker.posture = 100.0
	defender.action = "block"
	defender.block_age = 0.30
	defender.stamina = 100.0
	var blocked := sim.resolve_hit(attacker, defender, hit)
	check(str(blocked.outcome) == "block", "held block is a block")
	near(defender.stamina, 86.0, 0.01, "block drains stamina by hit strength")
	near(defender.health, 1000.0, 0.01, "light chip is zero")
	check(attacker.action != "hitstun", "a normal block does not stagger")
	defender.stamina = 10.0
	defender.action = "block"
	defender.block_age = 0.40
	var broken := sim.resolve_hit(attacker, defender, hit)
	check(str(broken.outcome) == "guard_break", "no stamina guard breaks")
	near(defender.stamina, 0.0, 0.01, "guard break empties stamina")
	check(defender.action == "hitstun", "guard break staggers")
	defender.action = "block"
	defender.block_age = 0.02
	defender.stamina = 100.0
	defender.health = 1000.0
	hit["unblockable"] = true
	var through := sim.resolve_hit(attacker, defender, hit)
	check(str(through.outcome) == "hit", "unblockable ignores a fresh deflect window")
	near(defender.health, 900.0, 0.01, "unblockable damage")
	var holder := FighterSim.new(0, data)
	holder.reset_for_round(Vector3.ZERO, 0.0, false)
	holder.enqueue({"type": "locomotion", "move": Vector2.ZERO, "look_yaw": 0.0, "aim": Vector3(0, 0, -1), "sprint": false, "block": true})
	holder.tick(DT)
	check(holder.action == "block", "block input raises the guard")
	near(holder.block_age, 0.0, 0.001, "the press frame is inside the deflect window")
	holder.tick(DT)
	near(holder.block_age, DT, 0.001, "block age advances")

func test_draw_and_headshot(data: GameData) -> void:
	var hip := _loose(data, 0.12)
	var short := _loose(data, 0.50)
	var full := _loose(data, 0.90)
	near(hip, 86.0 * 0.60, 0.05, "hip fire is 60%")
	near(short, 86.0 * 1.0, 0.05, "short draw is 100%")
	near(full, 86.0 * 1.50, 0.05, "full draw is 150%")
	var sim := MatchSim.new(data)
	sim.phase = "fight"
	sim.fighters[1].pos = Vector3.ZERO
	_fire_at(sim, data.tuning.head_height, 100.0)
	near(sim.fighters[1].health, 1000.0 - 130.0, 1.0, "headshot is 1.3x")
	var body := MatchSim.new(data)
	body.phase = "fight"
	body.fighters[1].pos = Vector3.ZERO
	_fire_at(body, 1.0, 100.0)
	near(body.fighters[1].health, 900.0, 1.0, "body shot is 1x")

func test_projectile_drop(data: GameData) -> void:
	var origin := Vector3(0, 1.5, 0)
	var velocity := Vector3(50, 0, 0)
	var expected := ProjectileMath.position_at(origin, velocity, 9.8, 0.5)
	near(expected.y, 1.5 - 0.5 * 9.8 * 0.25, 0.0001, "analytic drop")
	check(expected.y < 1.5, "arrow falls")
	var shot := ProjectileSim.new()
	shot.origin = origin
	shot.pos = origin
	shot.prev = origin
	shot.initial_velocity = velocity
	shot.gravity = 9.8
	shot.lifetime = 5.0
	for _i in 30:
		shot.step(DT)
	near(shot.pos.y, expected.y, 0.0001, "sim drop matches analytic")
	near(shot.pos.x, expected.x, 0.0001, "sim travel matches analytic")

func test_ballistic(data: GameData) -> void:
	var origin := Vector3(0, 1.5, 0)
	var target := Vector3(16, 0.2, 2)
	var velocity := ProjectileMath.ballistic_velocity(origin, target, 38.0, 9.8)
	check(velocity != Vector3.ZERO, "target is reachable")
	var shot := ProjectileSim.new()
	shot.origin = origin
	shot.pos = origin
	shot.initial_velocity = velocity
	shot.gravity = 9.8
	shot.lifetime = 4.0
	var best := 999.0
	for _i in 200:
		shot.step(DT)
		best = min(best, shot.pos.distance_to(target))
		if shot.pos.y < -1.0:
			break
	check(best < 0.6, "lob passes the aim point, closest %s" % best)

func test_cooldowns(data: GameData) -> void:
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.enqueue({"type": "ability", "slot": 0})
	f.tick(DT)
	var cd := f.cooldown_remaining("aegis_rush")
	near(cd, 16.0 - DT, 0.03, "rush starts an 16s cooldown")
	f.enqueue({"type": "ability", "slot": 0})
	f.tick(DT)
	check(f.attacks_started == 1, "cooldown blocks a second cast")
	for _i in int(16.2 / DT):
		f.tick(DT)
	check(f.cooldown_remaining("aegis_rush") <= 0.02, "cooldown ends")
	var char_cd := f.cooldown_remaining("closing_step")
	check(char_cd == 0.0, "character ability is not tied to the weapon cooldown")

func test_cancel_rules(data: GameData) -> void:
	var table: CancelTable = data.cancel
	check(table.allows("light", "recovery", 0.10, "dodge"), "dodge cancels light recovery")
	check(not table.allows("light", "startup", 0.05, "dodge"), "startup is committed")
	check(table.allows("light", "recovery", 0.20, "light"), "combo window")
	check(not table.allows("light", "recovery", 0.34, "light"), "combo window closes")
	check(not table.allows("heavy", "recovery", 0.05, "dodge"), "heavy recovery is not early-cancellable")
	check(table.allows("heavy", "recovery", 0.25, "dodge"), "heavy can be dodge-cancelled late")
	check(table.allows("light", "recovery", 0.0, "swap"), "swap cancels light recovery immediately")
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	_tap_light(f)
	check(f.action == "light", "light started")
	var stam := f.stamina
	f.enqueue({"type": "dodge"})
	f.tick(DT)
	check(f.action == "light", "cannot dodge light startup")
	near(f.stamina, stam, 0.01, "failed cancel spends nothing")
	var guard := 0
	while not (f.action == "light" and f.phase == "recovery" and f.phase_time >= 0.08 and f.phase_time <= 0.30):
		f.tick(DT)
		guard += 1
		if guard > 400:
			break
	check(guard < 400, "reached the combo window")
	f.enqueue({"type": "attack_down"})
	f.tick(DT)
	check(f.combo_index == 1 and f.action == "light", "second light chains")
	guard = 0
	while not (f.action == "light" and f.phase == "recovery"):
		f.tick(DT)
		guard += 1
		if guard > 400:
			break
	f.enqueue({"type": "swap", "index": 1})
	f.tick(DT)
	check(f.weapon_index == 1, "swap cancel equips the bow")
	check(f.swap_cd > 0.5, "swap cooldown is running")
	f.enqueue({"type": "swap", "index": 0})
	f.tick(DT)
	check(f.weapon_index == 1, "swap is on cooldown")

func test_cc_and_breakaway(data: GameData) -> void:
	var cc := CCTracker.new()
	cc.configure(data.tuning)
	near(cc.apply_hard("stun", 2.0), 2.0, 0.001, "first hard CC is full")
	near(cc.apply_hard("root", 2.0), 1.0, 0.001, "second hard CC is half")
	near(cc.apply_hard("knockdown", 2.0), 0.5, 0.001, "third hard CC is quarter")
	near(cc.apply_hard("stun", 2.0), 0.0, 0.001, "further hard CC is immune")
	check(cc.immunity > 0.0, "immunity window opened")
	var slow := CCTracker.new()
	slow.configure(data.tuning)
	slow.apply_slow(0.4, 2.4)
	check(slow.dr_count == 0, "slow does not spend hard-CC DR")
	near(slow.speed_mult(), 0.6, 0.001, "40% slow")
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.cc.apply_hard("stun", 2.0)
	f.begin_cc()
	check(f.try_breakaway(), "breakaway cleanses stun")
	check(not f.cc.hard_locked(), "stun cleared")
	near(f.stamina, 55.0, 0.01, "breakaway costs 45")
	check(f.cc.apply_hard("root", 1.0) == 0.0, "breakaway grants brief CC immunity")

func test_hyper_armor_and_unblockable(data: GameData) -> void:
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.enqueue({"type": "attack_down"})
	f.tick(DT)
	var guard := 0
	while f.action != "charge":
		f.tick(DT)
		guard += 1
		if guard > 40:
			break
	check(f.action == "charge", "hold becomes a heavy charge")
	for _i in 20:
		f.tick(DT)
	check(f.hyper_armor, "hyper armor after 0.15s of charge")
	var hp := f.health
	var hit := f.receive_hit({"damage": 40.0, "hitstun": 0.5, "posture": 4.0})
	check(str(hit.outcome) == "hit", "hyper armor still takes damage")
	near(f.health, hp - 40.0, 0.01, "damage landed")
	check(f.action == "charge", "hyper armor is not interrupted")
	guard = 0
	while f.action == "charge":
		f.tick(DT)
		guard += 1
		if guard > 80:
			break
	check(bool(f.swing.get("unblockable", false)), "full charge shield bash is unblockable")

func test_spec_lock(data: GameData) -> void:
	var t := data.tuning
	near(t.dodge_cost, 45.0, 0.001, "dodge cost")
	near(t.dodge_iframes, 0.28, 0.001, "iframe length")
	near(t.deflect_window, 0.16, 0.001, "deflect window")
	near(t.swap_cooldown, 1.0, 0.001, "swap cooldown")
	near(t.gravity, 9.8, 0.001, "gravity")
	var bow: WeaponData = data.weapon("field_bow")
	near(bow.hip_mult, 0.6, 0.001, "hip mult")
	near(bow.full_mult, 1.5, 0.001, "full mult")
	near(bow.headshot_mult, 1.3, 0.001, "headshot mult")
	check(data.ability("aegis_rush").cooldown >= 14.0, "ability cooldowns are in the long band")
	check(data.ability("rain_of_shafts").cooldown <= 30.0, "volley cooldown")
	check(data.ability("rain_of_shafts").unblockable, "volley is the gold telegraph")
	check(not data.ability("venom_barb").unblockable, "poison arrow can be deflected")

func test_ai_smoke(data: GameData) -> void:
	var sim := MatchSim.new(data)
	sim.start_match()
	sim.phase = "fight"
	for f in sim.fighters:
		f.input_locked = false
	var left := DuelistAI.new(data.profile("normal"), 11)
	var right := DuelistAI.new(data.profile("hard"), 29)
	for _i in int(10.0 / DT):
		var a: FighterSim = sim.fighters[0]
		var b: FighterSim = sim.fighters[1]
		if sim.phase != "fight":
			break
		for cmd in left.commands(a, b, DT):
			a.enqueue(cmd)
		for cmd in right.commands(b, a, DT):
			b.enqueue(cmd)
		sim.tick(DT)
	var started: int = sim.fighters[0].attacks_started + sim.fighters[1].attacks_started
	check(started > 0, "AI uses the same attack actions, started %s" % started)

func test_character_ability_gate(data: GameData) -> void:
	var rows := InputBindings.menu_rows(data.character_abilities_enabled())
	var shown: Array = []
	for row in rows:
		shown.append(str(row[0]))
	check(shown.has("ability_1"), "weapon ability bindings stay")
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.enqueue({"type": "ability", "slot": 3})
	f.tick(DT)
	var ai := DuelistAI.new(data.profile("normal"), 3)
	var rival := FighterSim.new(1, data)
	rival.reset_for_round(Vector3(7, 0, 0), 0.0, false)
	rival.cooldowns["aegis_rush"] = 10.0
	var player := FighterSim.new(0, data)
	player.reset_for_round(Vector3.ZERO, 0.0, false)
	var queued_character := false
	for cmd in ai.commands(rival, player, DT):
		if str(cmd.get("type", "")) == "ability" and int(cmd.get("slot", 0)) >= 3:
			queued_character = true
	if data.character_abilities_enabled():
		check(shown.has("char_ability_1") and shown.has("char_ability_2"), "C and V are listed when enabled")
		check(f.action == "ability" and f.current_ability_id == "closing_step", "closing step runs when enabled")
		check(f.ability_for_slot(4) != null and f.ability_for_slot(4).id == "iron_pulse", "iron pulse stays mapped")
		check(queued_character, "AI may use a character ability when enabled")
	else:
		check(not shown.has("char_ability_1") and not shown.has("char_ability_2"), "C and V are hidden while disabled")
		check(f.action != "ability" and f.current_ability_id == "", "closing step does not start while disabled")
		check(f.attacks_started == 0, "a disabled character ability is not a cast")
		check(f.ability_for_slot(3) == null and f.ability_for_slot(4) == null, "character slots are unmapped")
		check(f.ability_for_slot(0) != null, "weapon abilities stay mapped")
		check(not queued_character, "AI does not queue character abilities while disabled")

func test_default_keybinds(data: GameData) -> void:
	check(_bound_to("ability_1", KEY_1), "first weapon ability defaults to 1")
	check(_bound_to("ability_2", KEY_2), "second weapon ability defaults to 2")
	check(_bound_to("ability_3", KEY_3), "third weapon ability defaults to 3")
	check(_bound_to("weapon_next", KEY_Q), "Q swaps weapons")
	check(not _bound_to("ability_1", KEY_Q), "Q is not still an ability")
	check(not _bound_to("weapon_1", KEY_1) and not _bound_to("weapon_2", KEY_2), "1 and 2 are not also direct weapon select")
	check(not _any_action_uses(KEY_TAB), "Tab stays unbound for a future combo swap")
	check(data.ability("aegis_rush").key_label == "1", "sword ability labels are 1 2 3")
	check(data.ability("bulwark").key_label == "2" and data.ability("hamstring").key_label == "3", "sword 2 and 3")
	check(data.ability("rain_of_shafts").key_label == "1", "bow ability labels are 1 2 3")
	check(data.ability("venom_barb").key_label == "2" and data.ability("kite_shot").key_label == "3", "bow 2 and 3")

func _bound_to(action: String, key: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return true
	return false

func _any_action_uses(key: Key) -> bool:
	for action in InputMap.get_actions():
		if _bound_to(str(action), key):
			return true
	return false

func _loose(data: GameData, hold: float) -> float:
	var f := FighterSim.new(0, data)
	f.reset_for_round(Vector3.ZERO, 0.0, false)
	f.weapon_index = 1
	f.enqueue({"type": "attack_down"})
	f.tick(DT)
	var steps := int(hold / DT)
	for _i in steps:
		f.tick(DT)
	f.events.clear()
	f.enqueue({"type": "attack_up"})
	f.tick(DT)
	for event in f.events:
		if str(event.get("type", "")) == "spawn_projectile":
			return float(event.get("damage", -1))
	failures.append("bow did not loose at hold %s (action %s charge %s)" % [hold, f.action, f.charge_time])
	return -1.0

func _fire_at(sim: MatchSim, height: float, damage: float) -> void:
	var shot := ProjectileSim.new()
	shot.owner = 0
	shot.origin = Vector3(-2.4, height, 0)
	shot.pos = shot.origin
	shot.prev = shot.origin
	shot.initial_velocity = Vector3(40, 0, 0)
	shot.gravity = 9.8
	shot.damage = damage
	shot.headshot_mult = 1.3
	shot.lifetime = 3.0
	shot.alive = true
	sim.projectiles = [shot]
	for _i in 15:
		if sim.phase != "fight":
			break
		sim.tick(DT)

func _tap_light(f: FighterSim) -> void:
	f.enqueue({"type": "attack_down"})
	f.tick(DT)
	f.enqueue({"type": "attack_up"})
	f.tick(DT)

func _until_not_dodge(f: FighterSim) -> void:
	for _i in 120:
		if f.action != "dodge":
			return
		f.tick(DT)

func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)

func near(a: float, b: float, eps: float, msg: String) -> void:
	if abs(a - b) > eps:
		failures.append("%s (got %s, expected %s)" % [msg, a, b])
