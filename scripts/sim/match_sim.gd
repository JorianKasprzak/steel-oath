class_name MatchSim
extends RefCounted

var data: GameData
var fighters: Array = []
var projectiles: Array = []
var phase := "menu"
var scores: Array = [0, 0]
var time_left := 90.0
var countdown := 3.0
var round_end_timer := 0.0
var round_winner := -1
var match_winner := -1
var events: Array = []

func _init(game_data: GameData) -> void:
	data = game_data
	fighters = [FighterSim.new(0, data), FighterSim.new(1, data)]
	_place(true)

func start_match() -> void:
	scores = [0, 0]
	match_winner = -1
	_place(false)
	phase = "countdown"
	countdown = data.tuning.countdown
	time_left = data.tuning.round_time
	events.append({"type": "countdown", "time": countdown})

func rematch() -> void:
	for f in fighters:
		f.weapon_index = 0
	start_match()

func tick(dt: float) -> void:
	events.clear()
	for f in fighters:
		f.events.clear()
	match phase:
		"countdown":
			countdown -= dt
			for f in fighters:
				f.input_locked = true
				f.tick(dt)
				_consume_spawns(f)
			if countdown <= 0.0:
				phase = "fight"
				for f in fighters:
					f.input_locked = false
				events.append({"type": "fight_start"})
		"fight":
			time_left = max(0.0, time_left - dt)
			for f in fighters:
				f.input_locked = false
				f.tick(dt)
				_consume_spawns(f)
			_resolve_melee()
			_step_projectiles(dt)
			for f in fighters:
				_bubble(f)
			if phase == "fight":
				_check_round_end()
		"round_end":
			round_end_timer -= dt
			if round_end_timer <= 0.0:
				_place(true)
				phase = "countdown"
				countdown = data.tuning.countdown
				time_left = data.tuning.round_time
				events.append({"type": "countdown", "time": countdown})
		_:
			pass

func resolve_hit(attacker: FighterSim, defender: FighterSim, hit: Dictionary) -> Dictionary:
	var result := defender.receive_hit(hit)
	var at := defender.pos + Vector3(0, 1.45, 0)
	result["pos"] = at
	match str(result.outcome):
		"deflect":
			attacker.posture = max(0.0, attacker.posture - data.tuning.deflect_posture_damage)
			attacker.posture_delay = data.tuning.posture_regen_delay
			if not attacker.hyper_armor:
				attacker.begin_hitstun(data.tuning.deflect_stagger)
			attacker.check_posture_break()
			events.append({"type": "deflect", "attacker": attacker.id, "target": defender.id, "pos": at})
		"countered":
			var applied := attacker.cc.apply_hard("stun", float(result.get("counter_stun", 0.85)))
			if applied > 0.0 and not attacker.hyper_armor:
				attacker.begin_cc()
			events.append({"type": "counter", "attacker": attacker.id, "target": defender.id, "pos": at})
		"hit":
			events.append({
				"type": "hit",
				"target": defender.id,
				"attacker": attacker.id,
				"amount": float(result.damage),
				"pos": at,
				"headshot": bool(hit.get("headshot", false)),
				"heavy": bool(hit.get("heavy", false)),
			})
		"block":
			events.append({"type": "block", "target": defender.id, "pos": at, "chip": float(result.chip)})
		"guard_break":
			events.append({"type": "guard_break", "target": defender.id, "pos": at})
		"iframe":
			events.append({"type": "iframe", "target": defender.id, "pos": at})
	return result

func _resolve_melee() -> void:
	for i in fighters.size():
		var attacker: FighterSim = fighters[i]
		if attacker.swing_hit or attacker.phase != "active":
			continue
		if attacker.action not in ["light", "heavy", "ability"]:
			continue
		if str(attacker.swing.get("kind", "")) != "strike":
			continue
		var defender: FighterSim = fighters[1 - i]
		var reach := float(attacker.swing.get("range", 2.0))
		var arc := float(attacker.swing.get("arc", 80.0))
		var body := data.tuning.body_radius
		var landed := HitQuery.sector_hits(attacker.pos, attacker.yaw, reach, arc, defender.pos, body)
		landed = landed or HitQuery.sector_hits(attacker.prev_pos, attacker.yaw, reach, arc, defender.pos, body)
		if not landed:
			continue
		attacker.swing_hit = true
		resolve_hit(attacker, defender, attacker.build_hit())

func _step_projectiles(dt: float) -> void:
	for p in projectiles:
		if not p.alive:
			continue
		p.step(dt)
		if not p.alive:
			continue
		if HitQuery.hits_pillar(p.prev, p.pos, data.arena.pillar_points, data.arena.pillar_radius):
			p.alive = false
			events.append({"type": "arrow_impact", "pos": p.pos, "telegraph": p.telegraph})
			continue
		var target: FighterSim = fighters[1 - int(p.owner)]
		var part := HitQuery.body_part(p.prev, p.pos, target.pos, data.tuning)
		if part != "":
			var amount: float = p.damage * (p.headshot_mult if part == "head" else 1.0)
			var result := resolve_hit(fighters[int(p.owner)], target, p.hit_payload(amount, part == "head"))
			if str(result.outcome) != "iframe":
				p.alive = false
			continue
		if p.pos.y <= 0.05:
			p.alive = false
			events.append({"type": "arrow_impact", "pos": p.pos, "telegraph": p.telegraph})
	var live: Array = []
	for p in projectiles:
		if p.alive:
			live.append(p)
	projectiles = live

func _consume_spawns(fighter: FighterSim) -> void:
	var keep: Array = []
	for e in fighter.events:
		if str(e.get("type", "")) == "spawn_projectile":
			projectiles.append(ProjectileSim.from_event(e))
			events.append({"type": "shot", "owner": fighter.id, "pos": e.get("origin", fighter.pos), "telegraph": e.get("telegraph", "red")})
		else:
			keep.append(e)
	fighter.events = keep

func _bubble(fighter: FighterSim) -> void:
	for e in fighter.events:
		events.append(e)
	fighter.events.clear()

func _check_round_end() -> void:
	var a: FighterSim = fighters[0]
	var b: FighterSim = fighters[1]
	if a.health > 0.0 and b.health > 0.0 and time_left > 0.0:
		return
	var winner := -1
	if a.health <= 0.0 and b.health <= 0.0:
		winner = -1
	elif a.health <= 0.0:
		winner = 1
	elif b.health <= 0.0:
		winner = 0
	elif a.health > b.health:
		winner = 0
	elif b.health > a.health:
		winner = 1
	round_winner = winner
	if winner == 0 or winner == 1:
		scores[winner] += 1
	events.append({"type": "round_end", "winner": winner, "scores": scores.duplicate()})
	if scores[0] >= data.tuning.rounds_to_win or scores[1] >= data.tuning.rounds_to_win:
		phase = "match_end"
		match_winner = 0 if scores[0] > scores[1] else 1
		events.append({"type": "match_end", "winner": match_winner, "scores": scores.duplicate()})
	else:
		phase = "round_end"
		round_end_timer = data.tuning.round_end_pause

func _place(keep_weapon: bool) -> void:
	var arena := data.arena
	var yaw_a := Space.yaw_toward(arena.spawn_a, arena.spawn_b)
	var yaw_b := Space.yaw_toward(arena.spawn_b, arena.spawn_a)
	fighters[0].reset_for_round(arena.spawn_a, yaw_a, keep_weapon)
	fighters[1].reset_for_round(arena.spawn_b, yaw_b, keep_weapon)
	projectiles.clear()
