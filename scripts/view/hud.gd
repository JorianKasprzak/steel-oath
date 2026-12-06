class_name Hud
extends CanvasLayer

var health_fill: ColorRect
var stamina_fill: ColorRect
var posture_fill: ColorRect
var enemy_fill: ColorRect
var weapon_label: Label
var score_label: Label
var timer_label: Label
var message_label: Label
var hint_label: Label
var crosshair: Control
var ability_boxes: Array = []
var ability_titles: Array = []
var ability_times: Array = []
var ability_covers: Array = []
var message_time := 0.0

func build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	score_label = _label(root, 22, Palette.GOLD)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.position = Vector2(440, 18)
	score_label.size = Vector2(400, 32)
	timer_label = _label(root, 16, Palette.MUTED)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.position = Vector2(440, 48)
	timer_label.size = Vector2(400, 24)
	message_label = _label(root, 42, Palette.INK)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.position = Vector2(240, 220)
	message_label.size = Vector2(800, 80)
	_player_panel(root)
	_enemy_panel(root)
	_ability_row(root)
	crosshair = Control.new()
	crosshair.position = Vector2(620, 340)
	crosshair.size = Vector2(40, 40)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	_hair(crosshair, Vector2(17, 0), Vector2(6, 12))
	_hair(crosshair, Vector2(17, 28), Vector2(6, 12))
	_hair(crosshair, Vector2(0, 17), Vector2(12, 6))
	_hair(crosshair, Vector2(28, 17), Vector2(12, 6))
	hint_label = _label(root, 13, Palette.MUTED)
	hint_label.position = Vector2(340, 78)
	hint_label.size = Vector2(600, 22)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.text = "Click to look   LMB attack   RMB block/aim   Shift/Space dodge   P or Esc pause"

func show_message(text: String, seconds: float = 1.4) -> void:
	message_label.text = text
	message_time = seconds

func tick(dt: float) -> void:
	if message_time > 0.0:
		message_time = max(0.0, message_time - dt)
		message_label.modulate.a = 1.0
	else:
		message_label.modulate.a = 0.0

func sync(sim: MatchSim, fighter: FighterSim) -> void:
	var tuning := fighter.data.tuning
	_bar(health_fill, fighter.health / tuning.max_health, 280)
	_bar(stamina_fill, fighter.stamina / tuning.max_stamina, 220)
	_bar(posture_fill, fighter.posture / tuning.max_posture, 220)
	var enemy: FighterSim = sim.fighters[1]
	_bar(enemy_fill, enemy.health / tuning.max_health, 260)
	weapon_label.text = "%s   ·   %s" % [fighter.weapon().display_name, fighter.weapon().role]
	if fighter.swap_cd > 0.05:
		weapon_label.text += "   swap %.1f" % fighter.swap_cd
	score_label.text = "YOU  %d    —    %d  RIVAL" % [sim.scores[0], sim.scores[1]]
	timer_label.text = _clock(sim)
	crosshair.visible = fighter.weapon().kind == "bow"
	crosshair.modulate = Palette.GOLD if fighter.ads else Palette.INK
	var slots: Array = []
	for i in 3:
		slots.append(fighter.ability_for_slot(i))
	slots.append(fighter.ability_for_slot(3))
	slots.append(fighter.ability_for_slot(4))
	for i in slots.size():
		var ab: AbilityData = slots[i]
		if ab == null:
			continue
		var short_name := ab.display_name.split(" ")[0]
		ability_titles[i].text = "%s  %s" % [ab.key_label, short_name]
		var cd := fighter.cooldown_remaining(ab.id)
		ability_covers[i].visible = cd > 0.05
		ability_times[i].text = "%.0f" % ceil(cd) if cd > 0.05 else ""
		var ready := cd <= 0.05
		ability_boxes[i].color = Color(0.16, 0.14, 0.12) if not ready else Color(0.28, 0.22, 0.14)

func _clock(sim: MatchSim) -> String:
	match sim.phase:
		"menu":
			return "THE CIRCLE"
		"countdown":
			return "READY"
		"fight":
			var t := int(ceil(sim.time_left))
			return "%d:%02d" % [t / 60, t % 60]
		"round_end":
			return "ROUND OVER"
		"match_end":
			return "MATCH OVER"
		_:
			return ""

func _player_panel(root: Control) -> void:
	var panel := _panel(root, Vector2(24, 560), Vector2(360, 110))
	var name := _label(panel, 14, Palette.MUTED)
	name.text = "YOU"
	name.position = Vector2(12, 6)
	health_fill = _meter(panel, Vector2(12, 30), Vector2(280, 16), Palette.HEALTH)
	stamina_fill = _meter(panel, Vector2(12, 54), Vector2(220, 10), Palette.STAMINA)
	posture_fill = _meter(panel, Vector2(12, 72), Vector2(220, 10), Palette.POSTURE)
	weapon_label = _label(panel, 13, Palette.INK)
	weapon_label.position = Vector2(12, 88)
	weapon_label.size = Vector2(330, 20)

func _enemy_panel(root: Control) -> void:
	var panel := _panel(root, Vector2(900, 24), Vector2(356, 72))
	var name := _label(panel, 14, Palette.MUTED)
	name.text = "RIVAL"
	name.position = Vector2(12, 6)
	enemy_fill = _meter(panel, Vector2(12, 32), Vector2(260, 16), Palette.HEALTH_ENEMY)

func _ability_row(root: Control) -> void:
	var keys := ["Q", "E", "R", "C", "V"]
	for i in keys.size():
		var box := ColorRect.new()
		box.position = Vector2(420 + i * 92, 620)
		box.size = Vector2(84, 48)
		box.color = Color(0.16, 0.14, 0.12, 0.9)
		root.add_child(box)
		var title := _label(box, 12, Palette.INK)
		title.position = Vector2(6, 4)
		title.size = Vector2(74, 18)
		title.text = keys[i]
		var cover := ColorRect.new()
		cover.color = Palette.COOLDOWN
		cover.size = box.size
		cover.visible = false
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cover)
		var time := _label(box, 16, Palette.GOLD)
		time.position = Vector2(6, 22)
		time.size = Vector2(74, 22)
		ability_boxes.append(box)
		ability_titles.append(title)
		ability_times.append(time)
		ability_covers.append(cover)

func _panel(parent: Control, at: Vector2, size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = at
	panel.size = size
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PANEL
	style.border_color = Palette.PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _meter(parent: Control, at: Vector2, size: Vector2, color: Color) -> ColorRect:
	var back := ColorRect.new()
	back.position = at
	back.size = size
	back.color = Color(0, 0, 0, 0.45)
	parent.add_child(back)
	var fill := ColorRect.new()
	fill.position = at
	fill.size = size
	fill.color = color
	parent.add_child(fill)
	return fill

func _bar(fill: ColorRect, ratio: float, full: float) -> void:
	if fill == null:
		return
	fill.size.x = full * clampf(ratio, 0.0, 1.0)

func _label(parent: Node, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _hair(parent: Control, at: Vector2, size: Vector2) -> void:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = Palette.INK
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
