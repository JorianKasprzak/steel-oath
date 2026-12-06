extends CanvasLayer

signal resume_requested
signal difficulty_selected(id: String)
signal rematch_requested
signal numbers_toggled(enabled: bool)

var bindings: InputBindings
var listening := ""
var rows: Array = []
var root: Control
var title: Label
var numbers_button: Button
var numbers_on := true

func setup(input_bindings: InputBindings, character_abilities: bool) -> void:
	bindings = input_bindings
	layer = 20
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.03, 0.62)
	root.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(360, 40)
	panel.size = Vector2(560, 640)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.1, 0.94)
	style.border_color = Palette.PANEL_EDGE
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	title = _label(panel, "Paused", 28, Vector2(24, 16))
	var resume := _button(panel, "Resume", Vector2(24, 64))
	resume.pressed.connect(func(): resume_requested.emit())
	var reset := _button(panel, "Reset Bindings", Vector2(180, 64))
	reset.pressed.connect(_reset)
	var rematch := _button(panel, "Rematch", Vector2(380, 64))
	rematch.pressed.connect(func(): rematch_requested.emit())
	_label(panel, "Difficulty", 16, Vector2(24, 116))
	var x := 160.0
	for id in ["easy", "normal", "hard"]:
		var picked: String = str(id)
		var button := _button(panel, picked.capitalize(), Vector2(x, 108))
		button.size = Vector2(110, 32)
		button.pressed.connect(_pick_difficulty.bind(picked))
		x += 120.0
	_label(panel, "Click a row, then press a key. Esc cancels.", 13, Vector2(24, 156))
	numbers_button = _button(panel, "Numbers: On", Vector2(360, 148))
	numbers_button.size = Vector2(170, 28)
	numbers_button.pressed.connect(_toggle_numbers)
	var y := 188.0
	for action_row in InputBindings.menu_rows(character_abilities):
		var line := _button(panel, "", Vector2(24, y))
		line.size = Vector2(510, 22)
		var action: String = str(action_row[0])
		line.pressed.connect(_listen.bind(action))
		rows.append({"button": line, "action": action, "name": action_row[1]})
		y += 24.0
	refresh()

func open_menu(headline: String) -> void:
	title.text = headline
	root.visible = true
	refresh()

func close_menu() -> void:
	root.visible = false
	listening = ""

func is_open() -> bool:
	return root.visible

func refresh() -> void:
	for row in rows:
		var action: String = row.action
		var suffix := "  ..." if listening == action else "  " + bindings.label_for(action)
		row.button.text = "%s%s" % [row.name, suffix]

func handle_event(event: InputEvent) -> bool:
	if listening == "":
		return false
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		listening = ""
		refresh()
		return true
	if event is InputEventKey and (event as InputEventKey).echo:
		return true
	if event is InputEventKey or event is InputEventMouseButton:
		if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
			return true
		if event is InputEventKey and not (event as InputEventKey).pressed:
			return true
		bindings.rebind(listening, event)
		listening = ""
		refresh()
		return true
	return false

func _pick_difficulty(id: String) -> void:
	difficulty_selected.emit(id)

func _listen(action: String) -> void:
	listening = action
	refresh()

func set_numbers(enabled: bool) -> void:
	numbers_on = enabled
	if numbers_button:
		numbers_button.text = "Numbers: On" if numbers_on else "Numbers: Off"

func _toggle_numbers() -> void:
	numbers_on = not numbers_on
	set_numbers(numbers_on)
	numbers_toggled.emit(numbers_on)

func _reset() -> void:
	bindings.reset()
	listening = ""
	refresh()

func _button(parent: Node, text: String, at: Vector2) -> Button:
	var button := Button.new()
	button.text = text
	button.position = at
	button.size = Vector2(140, 32)
	parent.add_child(button)
	return button

func _label(parent: Node, text: String, size: int, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = Vector2(520, 32)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Palette.INK)
	parent.add_child(label)
	return label
