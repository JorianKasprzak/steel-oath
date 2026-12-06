extends Node

const DT := 1.0 / 60.0

var data: GameData
var sim: MatchSim
var ai: DuelistAI
var bindings := InputBindings.new()
var demo: DemoDriver
var player_view: FighterAvatar
var rival_view: FighterAvatar
var cam: Node
var hud: Hud
var fx: Node
var pause_menu: Node
var menu: CanvasLayer
var queued: Array = []
var paused := false
var captured := false
var difficulty := "normal"
var hitstop := 0.0
var saw_attack := false
var demo_mode := false
var quit_after_demo := false
var shot_dir := ""
var shot_marks := {"arena": 0.25, "hud": 0.85, "bow_aim": 1.25, "melee": 7.05}
var shots_done := {}
var record_dir := ""
var record_acc := 0.0
var record_frame := 0
var capture_busy := false
var sfx := {}
var voices: Array = []
var voice_i := 0
var last_message := ""
var show_numbers := true
var _prev_action: Array = ["", ""]
var _prev_serial: Array = [0, 0]
var _step_acc: Array = [0.0, 0.0]
var _view_rng := RandomNumberGenerator.new()
var _fps_sum := 0.0
var _fps_n := 0
var _web := false
var _saw_pointer_lock := false
var _suppress_pause_toggle_frame := -1

func _ready() -> void:
	_read_args()
	_web = OS.has_feature("web")
	data = GameData.load_default()
	var errors := data.validate()
	if not errors.is_empty():
		push_error("Data errors: %s" % ", ".join(errors))
	sim = MatchSim.new(data)
	ai = DuelistAI.new(data.profile(difficulty), 4242)
	bindings.capture_defaults()
	bindings.load_saved()
	_style_lights()
	$World/Arena.build(data)
	player_view = _make_avatar(0)
	rival_view = _make_avatar(1)
	cam = $CameraRig
	cam.yaw = Space.yaw_toward(data.arena.spawn_a, data.arena.spawn_b)
	hud = $HUD
	hud.build(data.character_abilities_enabled())
	fx = $World/FX
	fx.setup($CameraRig/Camera3D)
	fx.numbers_enabled = show_numbers
	pause_menu = $Pause
	pause_menu.setup(bindings, data.character_abilities_enabled())
	pause_menu.resume_requested.connect(_resume)
	pause_menu.difficulty_selected.connect(_set_difficulty)
	pause_menu.rematch_requested.connect(_rematch)
	pause_menu.numbers_toggled.connect(_set_numbers)
	pause_menu.set_numbers(show_numbers)
	_build_menu()
	_load_sfx()
	_view_rng.seed = 99
	if demo_mode and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_position(Vector2i(0, 0))
	if demo_mode or DisplayServer.get_name() == "headless":
		demo = DemoDriver.new()
		_start_match()
		menu.visible = false
	else:
		menu.visible = true
	_present(0.0)

func _process(delta: float) -> void:
	if demo_mode and delta > 0.0 and delta < 0.25:
		_fps_sum += 1.0 / delta
		_fps_n += 1
		if _web and demo != null:
			JavaScriptBridge.eval("window.__so=%s" % snapped(demo.time, 0.01), true)
		if _web and _fps_n % 30 == 0 and _fps_n > 0:
			JavaScriptBridge.eval("document.title='Steel Oath fps %d'" % int(_fps_sum / _fps_n), true)
	if not _web or sim == null:
		return
	var locked := Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if locked:
		_saw_pointer_lock = true
		return
	# Esc makes the browser drop pointer lock, sometimes without a key event.
	if _saw_pointer_lock and captured and not paused and sim.phase != "menu":
		_saw_pointer_lock = false
		_suppress_pause_toggle_frame = Engine.get_process_frames()
		_open_pause()

func _physics_process(delta: float) -> void:
	if paused:
		return
	cam.decay_trauma(delta)
	if sim.phase == "menu":
		_present(delta)
		return
	if hitstop > 0.0:
		hitstop = max(0.0, hitstop - delta)
		_present(delta * 0.15)
		return
	_feed_inputs()
	sim.tick(delta)
	_consume_events()
	_present(delta)
	_maybe_shots()
	if quit_after_demo and demo != null and demo.time > 11.5 and shot_marks.is_empty() == false:
		pass
	if quit_after_demo and demo != null and demo.time > 12.0 and not capture_busy:
		_report_fps()
		get_tree().quit()

func _input(event: InputEvent) -> void:
	if pause_menu.is_open() and pause_menu.handle_event(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if sim.phase == "menu":
			return
		# The same Esc both exits pointer lock and arrives as a key. Don't immediately unpause.
		if paused and Engine.get_process_frames() == _suppress_pause_toggle_frame:
			get_viewport().set_input_as_handled()
			return
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		if (event as InputEventKey).physical_keycode == KEY_ENTER:
			if sim.phase == "menu":
				_start_match()
			elif sim.phase == "match_end":
				_rematch()
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and not captured and sim.phase != "menu" and not pause_menu.is_open():
		_set_capture(true)
	if event is InputEventMouseMotion and captured:
		cam.add_look((event as InputEventMouseMotion).relative)
	if paused or sim.phase == "menu" or demo != null:
		return
	_queue_edges(event)

func _queue_edges(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("attack"):
		queued.append({"type": "attack_down"})
	elif event.is_action_released("attack"):
		queued.append({"type": "attack_up"})
	elif event.is_action_pressed("block_aim"):
		queued.append({"type": "block_down"})
	elif event.is_action_released("block_aim"):
		queued.append({"type": "block_up"})
	elif event.is_action_pressed("dodge"):
		queued.append({"type": "dodge"})
	elif event.is_action_pressed("ability_1"):
		queued.append({"type": "ability", "slot": 0})
	elif event.is_action_pressed("ability_2"):
		queued.append({"type": "ability", "slot": 1})
	elif event.is_action_pressed("ability_3"):
		queued.append({"type": "ability", "slot": 2})
	elif data.character_abilities_enabled() and event.is_action_pressed("char_ability_1"):
		queued.append({"type": "ability", "slot": 3})
	elif data.character_abilities_enabled() and event.is_action_pressed("char_ability_2"):
		queued.append({"type": "ability", "slot": 4})
	elif event.is_action_pressed("weapon_1"):
		queued.append({"type": "swap", "index": 0})
	elif event.is_action_pressed("weapon_2"):
		queued.append({"type": "swap", "index": 1})
	elif event.is_action_pressed("weapon_next") or event.is_action_pressed("weapon_prev"):
		queued.append({"type": "swap_other"})

func _feed_inputs() -> void:
	var player: FighterSim = sim.fighters[0]
	var rival: FighterSim = sim.fighters[1]
	if demo != null:
		for cmd in demo.commands(player, rival, get_physics_process_delta_time()):
			player.enqueue(cmd)
	else:
		var raw := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		player.enqueue({
			"type": "locomotion",
			"move": Vector2(raw.x, -raw.y),
			"look_yaw": cam.yaw,
			"aim": cam.aim_direction(),
			"sprint": Input.is_action_pressed("sprint"),
			"block": Input.is_action_pressed("block_aim"),
		})
		for cmd in queued:
			player.enqueue(cmd)
		queued.clear()
	if sim.phase == "fight":
		for cmd in ai.commands(rival, player, get_physics_process_delta_time()):
			rival.enqueue(cmd)

func _consume_events() -> void:
	var stop := 0.0
	for event in sim.events:
		var kind := str(event.get("type", ""))
		match kind:
			"hit":
				var heavy := bool(event.get("heavy", false))
				var head := bool(event.get("headshot", false))
				var amount := int(round(float(event.get("amount", 0.0))))
				var text := "%d" % amount
				if head:
					text = "HEAD %d" % amount
				var hit_pos: Vector3 = event.get("pos", Vector3.ZERO)
				fx.spawn_number(text, hit_pos, Palette.GOLD if head or heavy else Palette.INK)
				fx.impact(hit_pos, "head" if head else ("heavy" if heavy else "hit"))
				_flash(int(event.get("target", 0)))
				_play("hit_heavy" if heavy or head else "hit", -2.0 if heavy or head else -4.0)
				cam.add_trauma(0.62 if head else (0.5 if heavy else 0.26))
				if head:
					stop = max(stop, data.tuning.hitstop_headshot)
				elif heavy:
					stop = max(stop, data.tuning.hitstop_heavy)
				else:
					stop = max(stop, data.tuning.hitstop_hit)
			"deflect":
				fx.spawn_number("DEFLECT", event.get("pos", Vector3.ZERO), Palette.GOLD)
				fx.impact(event.get("pos", Vector3.ZERO), "deflect")
				_avatar(int(event.get("target", 0))).react("deflect")
				hud.flash(Palette.GOLD)
				_play("deflect", -1.0)
				cam.add_trauma(0.48)
				stop = max(stop, data.tuning.hitstop_deflect)
			"block":
				var chip := float(event.get("chip", 0.0))
				fx.spawn_number("BLOCK" if chip < 1.0 else "CHIP %d" % int(round(chip)), event.get("pos", Vector3.ZERO), Palette.MUTED)
				fx.impact(event.get("pos", Vector3.ZERO), "block")
				_avatar(int(event.get("target", 0))).react("block")
				_play("block", -3.0)
				cam.add_trauma(0.16)
			"guard_break":
				fx.spawn_number("BREAK", event.get("pos", Vector3.ZERO), Palette.RED)
				fx.impact(event.get("pos", Vector3.ZERO), "break")
				hud.flash(Palette.RED)
				_play("hurt", -2.0)
				cam.add_trauma(0.7)
				stop = max(stop, data.tuning.hitstop_heavy)
			"counter":
				fx.spawn_number("PULSE", event.get("pos", Vector3.ZERO), Palette.GOLD)
				fx.impact(event.get("pos", Vector3.ZERO), "deflect")
				hud.flash(Palette.GOLD)
				_play("deflect", -1.0)
				cam.add_trauma(0.4)
			"posture_break":
				hud.show_message("POSTURE BREAK", 0.8)
				_play("hurt", -2.0)
				cam.add_trauma(0.45)
			"shot":
				_play("bow", -4.0)
			"arrow_impact":
				fx.impact(event.get("pos", Vector3.ZERO), "arrow")
			"iframe":
				fx.whoosh(event.get("pos", Vector3.ZERO))
			"round_end":
				_announce_round(int(event.get("winner", -1)))
			"match_end":
				var winner := int(event.get("winner", 0))
				hud.show_message("YOU WIN" if winner == 0 else "RIVAL WINS", 6.0)
				_set_capture(false)
			"fight_start":
				hud.show_message("DUEL", 0.7)
			"countdown":
				pass
			"death":
				_play("hurt")
	if sim.phase == "countdown":
		var n := int(ceil(sim.countdown))
		var text := str(n)
		if text != last_message:
			last_message = text
			hud.show_message(text, 0.9)
	hitstop = stop

func _announce_round(winner: int) -> void:
	if winner == 0:
		hud.show_message("ROUND WON", 1.6)
	elif winner == 1:
		hud.show_message("ROUND LOST", 1.6)
	else:
		hud.show_message("DRAW", 1.6)
	_play("ui")

func _present(delta: float) -> void:
	var player: FighterSim = sim.fighters[0]
	var ads := player.ads and player.weapon().kind == "bow"
	cam.follow(player.pos, ads, delta)
	_presentation_edges(delta)
	player_view.apply_state(player, delta)
	rival_view.apply_state(sim.fighters[1], delta)
	hud.sync(sim, player)
	hud.tick(delta)
	fx.sync_arrows(sim.projectiles)
	fx.tick(delta)
	if record_dir != "" and not capture_busy:
		record_acc += delta
		if record_acc >= 1.0 / 20.0:
			record_acc = 0.0
			record_frame += 1
			_queue_capture("%s/frame_%04d.jpg" % [record_dir, record_frame], false)

func _maybe_shots() -> void:
	if shot_dir == "" or demo == null or capture_busy:
		return
	for name in shot_marks.keys():
		if shots_done.has(name):
			continue
		if demo.time >= float(shot_marks[name]):
			shots_done[name] = true
			_queue_capture("%s/%s.png" % [shot_dir, name], true)
			return

func _queue_capture(path: String, png: bool) -> void:
	if capture_busy:
		return
	capture_busy = true
	_capture(path, png)

func _capture(path: String, png: bool) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image != null:
		var absolute := path
		if path.begins_with("res://"):
			absolute = ProjectSettings.globalize_path(path)
		DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())
		if png:
			image.save_png(absolute)
		else:
			image.save_jpg(absolute, 0.82)
	capture_busy = false

func _start_match() -> void:
	menu.visible = false
	sim.start_match()
	if demo != null:
		sim.phase = "fight"
		sim.countdown = 0.0
		for f in sim.fighters:
			f.input_locked = false
	cam.yaw = sim.fighters[0].yaw
	last_message = ""
	if demo == null:
		_set_capture(true)
		hud.show_message("3", 0.9)
	else:
		hud.show_message("DUEL", 0.6)

func _rematch() -> void:
	paused = false
	pause_menu.close_menu()
	sim.rematch()
	if demo == null:
		_set_capture(true)

func _resume() -> void:
	paused = false
	pause_menu.close_menu()
	if sim.phase != "menu" and sim.phase != "match_end":
		_set_capture(true)

func _toggle_pause() -> void:
	if paused:
		_resume()
	else:
		_open_pause()

func _open_pause() -> void:
	_saw_pointer_lock = false
	paused = true
	_set_capture(false)
	var headline := "Paused"
	if sim.phase == "match_end":
		headline = "You win" if sim.match_winner == 0 else "Rival wins"
	pause_menu.open_menu(headline)

func _set_difficulty(id: String) -> void:
	if not data.ai_profiles.has(id):
		return
	difficulty = id
	ai.set_profile(data.profile(id))

func _set_capture(on: bool) -> void:
	captured = on
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func _make_avatar(team: int) -> FighterAvatar:
	var avatar := FighterAvatar.new()
	avatar.setup(team)
	$World/Avatars.add_child(avatar)
	return avatar

func _flash(target: int) -> void:
	if target == 0:
		player_view.hit_flash()
	else:
		rival_view.hit_flash()

func _style_lights() -> void:
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-42, 34, 0)
		sun.light_energy = 1.45
		sun.light_color = Color(1.0, 0.94, 0.84)
		sun.shadow_enabled = true
		sun.shadow_bias = 0.05
		sun.shadow_normal_bias = 1.0
		sun.directional_shadow_max_distance = 36.0
		sun.directional_shadow_fade_start = 26.0
	var fill := get_node_or_null("Fill") as DirectionalLight3D
	if fill:
		fill.rotation_degrees = Vector3(-22, -148, 0)
		fill.light_energy = 0.35
		fill.light_color = Color(0.62, 0.72, 1.0)
		fill.shadow_enabled = false
	var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env and world_env.environment:
		var env := world_env.environment
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		if sky_mat:
			sky_mat.sky_top_color = Color(0.16, 0.3, 0.56)
			sky_mat.sky_horizon_color = Color(0.96, 0.64, 0.38)
			sky_mat.sky_curve = 0.12
			sky_mat.ground_bottom_color = Color(0.08, 0.07, 0.06)
			sky_mat.ground_horizon_color = Color(0.46, 0.34, 0.24)
			sky_mat.sun_angle_max = 28.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.7
		env.tonemap_mode = 2
		env.tonemap_exposure = 1.06
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = 0.0085
		env.fog_light_color = Color(0.8, 0.7, 0.58)
		env.fog_aerial_perspective = 0.35
		env.fog_sky_affect = 0.5
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.05
		env.adjustment_contrast = 1.04
		env.glow_enabled = false

func _build_menu() -> void:
	menu = CanvasLayer.new()
	menu.layer = 10
	add_child(menu)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.gui_input.connect(_on_menu_background_click)
	menu.add_child(root)
	var panel := Panel.new()
	panel.position = Vector2(390, 160)
	panel.size = Vector2(500, 360)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.09, 0.9)
	style.border_color = Palette.PANEL_EDGE
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	var title := Label.new()
	title.text = "STEEL OATH"
	title.position = Vector2(24, 24)
	title.size = Vector2(450, 48)
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Palette.GOLD)
	panel.add_child(title)
	var sub := Label.new()
	sub.text = "Best of 3. Sword, shield, and bow.\nSame kit for you and the rival."
	sub.position = Vector2(24, 84)
	sub.size = Vector2(450, 60)
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Palette.INK)
	panel.add_child(sub)
	var fight := Button.new()
	fight.text = "Enter the Circle"
	fight.position = Vector2(24, 170)
	fight.size = Vector2(220, 42)
	fight.pressed.connect(_start_match)
	panel.add_child(fight)
	var hint := Label.new()
	hint.text = "Difficulty"
	hint.position = Vector2(24, 230)
	hint.add_theme_color_override("font_color", Palette.MUTED)
	panel.add_child(hint)
	var x := 24.0
	for id in ["easy", "normal", "hard"]:
		var button := Button.new()
		button.text = str(id).capitalize()
		button.position = Vector2(x, 260)
		button.size = Vector2(120, 36)
		var picked: String = str(id)
		button.pressed.connect(_set_difficulty.bind(picked))
		panel.add_child(button)
		x += 136.0
	var keys := Label.new()
	keys.text = "Enter or the button starts. Click the view to look. P or Esc pauses."
	keys.position = Vector2(24, 312)
	keys.size = Vector2(450, 24)
	keys.add_theme_color_override("font_color", Palette.MUTED)
	panel.add_child(keys)

func _on_menu_background_click(event: InputEvent) -> void:
	if menu == null or not menu.visible:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_start_match()

func _load_sfx() -> void:
	var groups := {
		"swing": ["swing", "swing_b", "swing_c"],
		"hit": ["hit", "hit_b"],
		"hit_heavy": ["hit_heavy", "hit_heavy_b"],
		"block": ["block", "block_b"],
		"deflect": ["deflect"],
		"bow": ["bow"],
		"bow_draw": ["bow_draw"],
		"dodge": ["dodge", "whoosh"],
		"hurt": ["hurt", "hurt_heavy"],
		"ui": ["ui"],
		"step": ["step_0", "step_1", "step_2"],
	}
	for key in groups.keys():
		var streams: Array = []
		for file in groups[key]:
			var path := "res://assets/sfx/%s.ogg" % str(file)
			if ResourceLoader.exists(path):
				streams.append(load(path))
		if not streams.is_empty():
			sfx[key] = streams
	for _i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func _play(name: String, volume: float = -6.0) -> void:
	if voices.is_empty() or not sfx.has(name):
		return
	var streams: Array = sfx[name]
	if streams.is_empty():
		return
	var player: AudioStreamPlayer = voices[voice_i]
	voice_i = (voice_i + 1) % voices.size()
	player.stream = streams[_view_rng.randi() % streams.size()]
	player.volume_db = volume
	player.play()

func _presentation_edges(delta: float) -> void:
	for i in 2:
		var f: FighterSim = sim.fighters[i]
		if int(f.swing_serial) != int(_prev_serial[i]):
			_prev_serial[i] = f.swing_serial
			if f.action in ["light", "heavy"]:
				_play("swing", -3.0 if f.action == "heavy" else -6.0)
			elif f.action == "ability":
				var kind := str(f.swing.get("kind", ""))
				if kind in ["strike", "dash", "counter"]:
					_play("swing", -5.0)
				elif kind in ["shot", "volley", "hop_shot"]:
					_play("bow_draw", -8.0)
				if kind in ["dash", "hop_shot"]:
					_play("dodge", -5.0)
					fx.whoosh(f.pos)
		if f.action == "dodge" and str(_prev_action[i]) != "dodge":
			_play("dodge", -4.0)
			fx.whoosh(f.pos)
		if f.action == "draw" and str(_prev_action[i]) != "draw":
			_play("bow_draw", -8.0)
		var moving := f.action in ["move", "block", "draw"] and f.pos.distance_to(f.prev_pos) > 0.012
		if moving:
			_step_acc[i] = float(_step_acc[i]) + delta
			var interval := 0.32 if f.sprint and f.action == "move" else 0.46
			if float(_step_acc[i]) >= interval:
				_step_acc[i] = 0.0
				_play("step", -16.0)
		else:
			_step_acc[i] = 0.0
		_prev_action[i] = f.action

func _avatar(id: int) -> FighterAvatar:
	return player_view if id == 0 else rival_view

func _set_numbers(enabled: bool) -> void:
	show_numbers = enabled
	if fx:
		fx.numbers_enabled = enabled

func _report_fps() -> void:
	if _fps_n <= 0:
		return
	print("FPS_AVG %.1f frames %d" % [_fps_sum / float(_fps_n), _fps_n])

func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--demo":
			demo_mode = true
		elif arg == "--quit-after-demo":
			quit_after_demo = true
		elif arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
			demo_mode = true
		elif arg.begins_with("--record="):
			record_dir = arg.trim_prefix("--record=")
			demo_mode = true
		elif arg.begins_with("--difficulty="):
			difficulty = arg.trim_prefix("--difficulty=")
	if OS.has_feature("web"):
		var search := str(JavaScriptBridge.eval("window.location.search", true))
		if "demo" in search:
			demo_mode = true
