class_name InputBindings
extends RefCounted

const PATH := "user://input_bindings.cfg"
const ACTIONS := [
	["move_forward", "Move Forward"],
	["move_back", "Move Back"],
	["move_left", "Move Left"],
	["move_right", "Move Right"],
	["attack", "Light / Heavy"],
	["block_aim", "Block / Aim"],
	["dodge", "Dodge"],
	["sprint", "Sprint"],
	["ability_1", "Weapon Ability 1"],
	["ability_2", "Weapon Ability 2"],
	["ability_3", "Weapon Ability 3"],
	["char_ability_1", "Character Ability 1"],
	["char_ability_2", "Character Ability 2"],
	["weapon_1", "Weapon 1"],
	["weapon_2", "Weapon 2"],
	["weapon_next", "Swap Weapon"],
	["weapon_prev", "Previous Weapon"],
	["pause", "Pause"],
]

static func menu_rows(character_abilities: bool) -> Array:
	var out: Array = []
	for row in ACTIONS:
		var id := str(row[0])
		if not character_abilities and id.begins_with("char_ability"):
			continue
		out.append(row)
	return out

var defaults: Dictionary = {}

func capture_defaults() -> void:
	for row in ACTIONS:
		var action: String = row[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		defaults[action] = _clone(InputMap.action_get_events(action))

func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for row in ACTIONS:
		var action: String = row[0]
		if not cfg.has_section_key("bindings", action):
			continue
		var encoded := str(cfg.get_value("bindings", action))
		_apply(action, _decode(encoded))

func save_current() -> void:
	var cfg := ConfigFile.new()
	for row in ACTIONS:
		var action: String = row[0]
		cfg.set_value("bindings", action, _encode(InputMap.action_get_events(action)))
	cfg.save(PATH)

func reset() -> void:
	for action in defaults.keys():
		_apply(action, _clone(defaults[action]))
	var dir := DirAccess.open("user://")
	if dir:
		dir.remove("input_bindings.cfg")

func rebind(action: String, event: InputEvent) -> void:
	var copy := event.duplicate()
	if copy is InputEventKey:
		(copy as InputEventKey).pressed = false
		(copy as InputEventKey).echo = false
	if copy is InputEventMouseButton:
		(copy as InputEventMouseButton).pressed = false
	_apply(action, [copy])
	save_current()

func label_for(action: String) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "Unbound"
	var parts: PackedStringArray = []
	for event in events:
		parts.append(_event_name(event))
	return ", ".join(parts)

func _apply(action: String, events: Array) -> void:
	InputMap.action_erase_events(action)
	for event in events:
		InputMap.action_add_event(action, event)

func _clone(events: Array) -> Array:
	var out: Array = []
	for event in events:
		out.append(event.duplicate())
	return out

func _encode(events: Array) -> String:
	var parts: PackedStringArray = []
	for event in events:
		if event is InputEventKey:
			parts.append("key:%d" % (event as InputEventKey).physical_keycode)
		elif event is InputEventMouseButton:
			parts.append("mouse:%d" % (event as InputEventMouseButton).button_index)
	return ",".join(parts)

func _decode(text: String) -> Array:
	var out: Array = []
	for piece in text.split(",", false):
		var bits := piece.split(":")
		if bits.size() != 2:
			continue
		if bits[0] == "key":
			var key := InputEventKey.new()
			key.physical_keycode = int(bits[1]) as Key
			out.append(key)
		elif bits[0] == "mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(bits[1]) as MouseButton
			out.append(mouse)
	return out

func _event_name(event: InputEvent) -> String:
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		var text := OS.get_keycode_string(code)
		return text if text != "" else "Key"
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_WHEEL_UP:
				return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "Wheel Down"
			_:
				return "Mouse"
	return "Input"
