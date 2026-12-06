class_name DemoDriver
extends RefCounted

## Scripted player so a virtual display can record a duel without a human.

var time := 0.0
var did_swap_bow := false
var did_draw := false
var did_release := false
var did_swap_sword := false
var next_swing := 0.0
var did_dodge := false
var did_rush := false
var swings := 0

func commands(player: FighterSim, rival: FighterSim, dt: float) -> Array:
	time += dt
	var yaw := Space.yaw_toward(player.pos, rival.pos)
	var aim := (rival.pos + Vector3(0, 1.35, 0) - (player.pos + Vector3(0, 1.45, 0))).normalized()
	var move := Vector2.ZERO
	var sprint := false
	var block := false
	var edges: Array = []
	var dist := Space.xz_distance(player.pos, rival.pos)
	if time >= 0.45 and not did_swap_bow:
		did_swap_bow = true
		edges.append({"type": "swap", "index": 1})
	elif time < 2.05 and did_swap_bow and player.weapon_index == 1 and not did_release:
		block = true
		if player.action in ["idle", "move"] and time >= 0.72 and time < 1.45:
			edges.append({"type": "attack_down"})
			did_draw = true
		if player.action == "draw" and time >= 1.55:
			did_release = true
			edges.append({"type": "attack_up"})
	elif time >= 2.2 and player.weapon_index != 0:
		if player.swap_cd <= 0.05 and player.action in ["idle", "move", "shot"]:
			edges.append({"type": "swap", "index": 0})
			did_swap_sword = true
			next_swing = time + 0.45
	elif player.weapon_index != 0:
		pass
	elif dist > 2.35 and time < 8.2:
		move = _keep_in_circle(player, yaw, Vector2(0.1, 1.0))
		sprint = player.stamina > 25.0 and dist > 4.0
	elif swings < 3 and time >= next_swing and time < 8.8:
		edges.append({"type": "attack_down"})
		edges.append({"type": "attack_up"})
		swings += 1
		next_swing = time + 0.38
	elif time >= 8.8 and time < 9.5:
		block = true
	elif time >= 9.5 and not did_dodge:
		did_dodge = true
		move = Vector2(1.0, -0.2)
		edges.append({"type": "dodge"})
	elif time >= 10.05 and not did_rush:
		did_rush = true
		edges.append({"type": "ability", "slot": 0})
	elif dist > 3.0:
		move = _keep_in_circle(player, yaw, Vector2(0, 1))
	elif time >= next_swing:
		edges.append({"type": "attack_down"})
		edges.append({"type": "attack_up"})
		next_swing = time + 0.85
	var out: Array = [{
		"type": "locomotion",
		"move": move,
		"look_yaw": yaw,
		"aim": aim,
		"sprint": sprint,
		"block": block,
	}]
	out.append_array(edges)
	return out

func _keep_in_circle(player: FighterSim, yaw: float, move: Vector2) -> Vector2:
	var flat := Vector2(player.pos.x, player.pos.z)
	if flat.length() < 6.0:
		return move
	var inward := Vector3(-player.pos.x, 0, -player.pos.z).normalized()
	var local := Vector2(Space.right(yaw).dot(inward), Space.forward(yaw).dot(inward))
	return (move * 0.45 + local).limit_length(1.0)
