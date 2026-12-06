class_name Hud
extends CanvasLayer

var health_fill: ColorRect
var stamina_fill: ColorRect
var posture_fill: ColorRect
var enemy_fill: ColorRect
var health_value: Label
var enemy_value: Label
var weapon_label: Label
var score_label: Label
var timer_label: Label
var message_label: Label
var hint_label: Label
var crosshair: Control
var cross_parts: Array = []
var ability_boxes: Array = []
var ability_titles: Array = []
var ability_times: Array = []
var ability_covers: Array = []
var ability_icons: Array = []
var ability_styles: Array = []
var message_time := 0.0
var _icons: Dictionary = {}
var flash_rect: ColorRect
var _flash := 0.0
var _flash_color := Palette.GOLD

func build(character_abilities: bool = false) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_icons = {
		"sword": _icon_sword(),
		"shield": _icon_shield(),
		"bow": _icon_bow(),
		"dash": _icon_dash(),
		"pulse": _icon_pulse(),
		"rain": _icon_rain(),
	}
	score_label = _label(root, 22, Palette.GOLD)
	_outline(score_label)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	score_label.offset_left = -220
	score_label.offset_right = 220
	score_label.offset_top = 16
	score_label.offset_bottom = 46
	timer_label = _label(root, 15, Palette.INK)
	_outline(timer_label)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_label.offset_left = -160
	timer_label.offset_right = 160
	timer_label.offset_top = 46
	timer_label.offset_bottom = 68
	message_label = _label(root, 46, Palette.INK)
	_outline(message_label)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message_label.set_anchors_preset(Control.PRESET_CENTER)
	message_label.offset_left = -420
	message_label.offset_right = 420
	message_label.offset_top = -80
	message_label.offset_bottom = 10
	_player_panel(root)
	_enemy_panel(root)
	_ability_row(root, character_abilities)
	_build_crosshair(root)
	hint_label = _label(root, 14, Palette.INK)
	_outline(hint_label)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_label.offset_left = -360
	hint_label.offset_right = 360
	hint_label.offset_top = 70
	hint_label.offset_bottom = 92
	hint_label.text = "1 2 3 abilities    Q swap    RMB block / aim    Shift dodge"
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1, 1, 1, 0)
	root.add_child(flash_rect)

func show_message(text: String, seconds: float = 1.4) -> void:
	message_label.text = text
	message_time = seconds

func flash(color: Color) -> void:
	_flash = 1.0
	_flash_color = color

func tick(dt: float) -> void:
	if message_time > 0.0:
		message_time = max(0.0, message_time - dt)
		message_label.modulate.a = 1.0
	else:
		message_label.modulate.a = 0.0
	if _flash > 0.0:
		_flash = max(0.0, _flash - dt * 3.4)
		flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash * 0.22)
	else:
		flash_rect.color.a = 0.0

func sync(sim: MatchSim, fighter: FighterSim) -> void:
	var tuning := fighter.data.tuning
	var hp := clampf(fighter.health / tuning.max_health, 0.0, 1.0)
	_bar(health_fill, hp, 268)
	_bar(stamina_fill, fighter.stamina / tuning.max_stamina, 200)
	_bar(posture_fill, fighter.posture / tuning.max_posture, 200)
	health_value.text = "%d" % int(round(fighter.health))
	var enemy: FighterSim = sim.fighters[1]
	var ehp := clampf(enemy.health / tuning.max_health, 0.0, 1.0)
	_bar(enemy_fill, ehp, 220)
	enemy_value.text = "%d" % int(round(enemy.health))
	weapon_label.text = fighter.weapon().display_name
	if fighter.swap_cd > 0.05:
		weapon_label.text += "   %.1f" % fighter.swap_cd
	score_label.text = "YOU  %d     %d  RIVAL" % [sim.scores[0], sim.scores[1]]
	timer_label.text = _clock(sim)
	var aiming := fighter.weapon().kind == "bow"
	crosshair.visible = aiming
	var ads := aiming and fighter.ads
	for part in cross_parts:
		(part as ColorRect).color = Palette.GOLD if ads else Palette.INK
	crosshair.scale = Vector2(0.72, 0.72) if ads else Vector2.ONE
	for i in ability_boxes.size():
		var ab: AbilityData = fighter.ability_for_slot(i)
		if ab == null:
			continue
		ability_titles[i].text = ab.key_label
		ability_icons[i].texture = _icons.get(_icon_key(ab.id), _icons["sword"])
		var cd := fighter.cooldown_remaining(ab.id)
		var ratio := 0.0 if ab.cooldown <= 0.0 else clampf(cd / ab.cooldown, 0.0, 1.0)
		var cover: ColorRect = ability_covers[i]
		cover.visible = cd > 0.05
		cover.size = Vector2(84, 72.0 * ratio)
		cover.position = Vector2(0, 72.0 - cover.size.y)
		ability_times[i].text = "%.0f" % ceil(cd) if cd > 0.05 else ""
		var ready := cd <= 0.05
		var style: StyleBoxFlat = ability_styles[i]
		style.border_color = Palette.GOLD if ready else Color(0.35, 0.3, 0.24, 0.8)
		style.bg_color = Color(0.16, 0.13, 0.1, 0.9) if ready else Color(0.08, 0.07, 0.06, 0.88)

func _icon_key(id: String) -> String:
	match id:
		"aegis_rush":
			return "dash"
		"bulwark":
			return "shield"
		"hamstring":
			return "sword"
		"rain_of_shafts":
			return "rain"
		"venom_barb", "kite_shot":
			return "bow"
		"closing_step":
			return "dash"
		"iron_pulse":
			return "pulse"
		_:
			return "sword"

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
	var panel := _panel(root, Control.PRESET_BOTTOM_LEFT, 20, -158, 360, -18)
	var name := _label(panel, 13, Palette.MUTED)
	name.text = "YOU"
	name.position = Vector2(14, 8)
	health_fill = _meter(panel, Vector2(14, 32), Vector2(268, 16), Palette.HEALTH)
	stamina_fill = _meter(panel, Vector2(14, 56), Vector2(200, 8), Palette.STAMINA)
	posture_fill = _meter(panel, Vector2(14, 70), Vector2(200, 8), Palette.POSTURE)
	var sta := _label(panel, 11, Palette.STAMINA)
	sta.text = "STA"
	sta.position = Vector2(222, 52)
	var pos := _label(panel, 11, Palette.POSTURE)
	pos.text = "POISE"
	pos.position = Vector2(222, 66)
	health_value = _label(panel, 14, Palette.INK)
	health_value.position = Vector2(290, 30)
	health_value.size = Vector2(56, 20)
	weapon_label = _label(panel, 14, Palette.INK)
	weapon_label.position = Vector2(14, 88)
	weapon_label.size = Vector2(320, 22)

func _enemy_panel(root: Control) -> void:
	var panel := _panel(root, Control.PRESET_TOP_RIGHT, -340, 18, -20, 96)
	var name := _label(panel, 13, Palette.MUTED)
	name.text = "RIVAL"
	name.position = Vector2(14, 8)
	enemy_fill = _meter(panel, Vector2(14, 36), Vector2(220, 16), Palette.HEALTH_ENEMY)
	enemy_value = _label(panel, 14, Palette.INK)
	enemy_value.position = Vector2(242, 34)
	enemy_value.size = Vector2(64, 20)

func _ability_row(root: Control, character_abilities: bool) -> void:
	var keys: Array = ["1", "2", "3"]
	if character_abilities:
		keys.append("C")
		keys.append("V")
	var width := float(keys.size()) * 92.0
	var row := Control.new()
	row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	row.offset_left = -width * 0.5
	row.offset_right = width * 0.5
	row.offset_top = -108
	row.offset_bottom = -22
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(row)
	for i in keys.size():
		var box := Panel.new()
		box.position = Vector2(i * 92, 8)
		box.size = Vector2(84, 72)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.11, 0.09, 0.08, 0.9)
		style.border_color = Palette.PANEL_EDGE
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		box.add_theme_stylebox_override("panel", style)
		row.add_child(box)
		ability_styles.append(style)
		var icon := TextureRect.new()
		icon.position = Vector2(26, 8)
		icon.size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var title := _label(box, 12, Palette.GOLD)
		title.position = Vector2(6, 4)
		title.size = Vector2(24, 16)
		title.text = keys[i]
		var cover := ColorRect.new()
		cover.color = Color(0.02, 0.02, 0.03, 0.62)
		cover.position = Vector2(0, 64)
		cover.size = Vector2(84, 0)
		cover.visible = false
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cover)
		var time := _label(box, 18, Palette.INK)
		time.position = Vector2(0, 40)
		time.size = Vector2(84, 24)
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ability_boxes.append(box)
		ability_titles.append(title)
		ability_times.append(time)
		ability_covers.append(cover)
		ability_icons.append(icon)

func _build_crosshair(root: Control) -> void:
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -18
	crosshair.offset_top = -18
	crosshair.offset_right = 18
	crosshair.offset_bottom = 18
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	_hair(crosshair, Vector2(14, -1), Vector2(8, 12), Color(0, 0, 0, 0.85))
	_hair(crosshair, Vector2(14, 25), Vector2(8, 12), Color(0, 0, 0, 0.85))
	_hair(crosshair, Vector2(-1, 14), Vector2(12, 8), Color(0, 0, 0, 0.85))
	_hair(crosshair, Vector2(25, 14), Vector2(12, 8), Color(0, 0, 0, 0.85))
	cross_parts.append(_hair(crosshair, Vector2(15, 0), Vector2(6, 10), Palette.INK))
	cross_parts.append(_hair(crosshair, Vector2(15, 26), Vector2(6, 10), Palette.INK))
	cross_parts.append(_hair(crosshair, Vector2(0, 15), Vector2(10, 6), Palette.INK))
	cross_parts.append(_hair(crosshair, Vector2(26, 15), Vector2(10, 6), Palette.INK))
	var dot := _hair(crosshair, Vector2(15, 15), Vector2(6, 6), Palette.INK)
	cross_parts.append(dot)

func _panel(parent: Control, preset: int, left: float, top: float, right: float, bottom: float) -> Panel:
	var panel := Panel.new()
	panel.set_anchors_preset(preset)
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.PANEL
	style.border_color = Palette.PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _meter(parent: Control, at: Vector2, size: Vector2, color: Color) -> ColorRect:
	var back := ColorRect.new()
	back.position = at
	back.size = size
	back.color = Color(0, 0, 0, 0.5)
	parent.add_child(back)
	var edge := ColorRect.new()
	edge.position = at - Vector2(1, 1)
	edge.size = size + Vector2(2, 2)
	edge.color = Color(0, 0, 0, 0.35)
	parent.add_child(edge)
	parent.move_child(edge, back.get_index())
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

func _outline(label: Label) -> void:
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.85))

func _hair(parent: Control, at: Vector2, size: Vector2, color: Color = Palette.INK) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect

func _blank() -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

func _tex(img: Image) -> Texture2D:
	return ImageTexture.create_from_image(img)

func _px(img: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, color)

func _line(img: Image, x0: int, y0: int, x1: int, y1: int, color: Color) -> void:
	var steps := maxi(1, maxi(absi(x1 - x0), absi(y1 - y0)))
	for i in steps + 1:
		var u := float(i) / float(steps)
		var x := int(round(lerpf(x0, x1, u)))
		var y := int(round(lerpf(y0, y1, u)))
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				_px(img, x + ox, y + oy, color)

func _icon_sword() -> Texture2D:
	var img := _blank()
	var steel := Color(0.86, 0.9, 0.95)
	var gold := Palette.GOLD
	_line(img, 8, 26, 24, 6, steel)
	_line(img, 7, 25, 23, 5, steel)
	_line(img, 6, 22, 12, 28, gold)
	_line(img, 5, 20, 10, 25, gold)
	return _tex(img)

func _icon_shield() -> Texture2D:
	var img := _blank()
	var steel := Color(0.72, 0.8, 0.9)
	var gold := Palette.GOLD
	for y in range(6, 26):
		var inset := 0
		if y > 18:
			inset = y - 18
		for x in range(8 + inset, 24 - inset):
			_px(img, x, y, steel)
	_line(img, 16, 8, 16, 22, gold)
	_line(img, 11, 14, 21, 14, gold)
	return _tex(img)

func _icon_bow() -> Texture2D:
	var img := _blank()
	var wood := Color(0.72, 0.48, 0.28)
	var string := Color(0.92, 0.9, 0.82)
	for y in range(4, 28):
		var x := 10 + int(abs(y - 16) * 0.45)
		_px(img, x, y, wood)
		_px(img, x + 1, y, wood)
	_line(img, 18, 5, 18, 27, string)
	return _tex(img)

func _icon_dash() -> Texture2D:
	var img := _blank()
	var c := Palette.INK
	_line(img, 6, 16, 24, 16, c)
	_line(img, 18, 10, 26, 16, Palette.GOLD)
	_line(img, 18, 22, 26, 16, Palette.GOLD)
	_line(img, 4, 12, 12, 16, Color(c.r, c.g, c.b, 0.45))
	_line(img, 4, 20, 12, 16, Color(c.r, c.g, c.b, 0.45))
	return _tex(img)

func _icon_pulse() -> Texture2D:
	var img := _blank()
	var gold := Palette.GOLD
	for y in range(4, 28):
		for x in range(4, 28):
			var d := Vector2(x - 15.5, y - 15.5).length()
			if d > 8.0 and d < 11.0:
				_px(img, x, y, gold)
			elif d < 3.2:
				_px(img, x, y, Color(1, 0.95, 0.8))
	return _tex(img)

func _icon_rain() -> Texture2D:
	var img := _blank()
	var c := Palette.GOLD
	_line(img, 8, 6, 12, 26, c)
	_line(img, 16, 4, 16, 27, Palette.INK)
	_line(img, 24, 6, 20, 26, c)
	return _tex(img)
