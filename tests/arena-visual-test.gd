extends SceneTree

const Arena = preload("res://src/arena.gd")
const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const SCENE = preload("res://arena.tscn")

var failures: int
var arena: Arena
var capture_directory: String
var held_keys: Dictionary[Key, bool] = {}

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.size() != 1:
		printerr("Usage: graphical Godot --script res://tests/arena-visual-test.gd -- OUTPUT_DIR")
		quit(2)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 120
	capture_directory = arguments[0]
	call_deferred("_run")

func _run() -> void:
	arena = SCENE.instantiate()
	root.add_child(arena)
	var initial: Vector2 = arena.state.player_position
	await _hold(KEY_D, 29)
	await _hold(KEY_W, 24)
	await _hold(KEY_A, 34)
	await _hold(KEY_S, 26)
	_check(arena.state.player_position.distance_to(initial) > 5.0, "Held WASD reached runtime polling")
	_check(arena.state.tape.copies.size() >= 1 and arena.state.enemies.size() >= 2,
		"Live arena contains enemies and a delayed copy")
	_check(not arena.controls.uses_mouse, "Mouse at launch leaves auto aim enabled")
	await _capture("arena.png")
	_press(KEY_F1)
	await process_frame
	var tick: int = arena.state.tick
	await physics_frame
	await physics_frame
	_check(arena.lab.visible and tick == arena.state.tick, "Visible lab pauses live physics")

	for mode: int in range(5):
		await _click(arena.lab.mode_buttons[mode].get_global_rect().get_center())
		_check(arena.state.tape.mode == mode, "Physical lab control selected mode %d" % mode)
	_press(KEY_F1)
	await process_frame
	_check(not arena.lab.visible, "F1 resumes the arena")
	_press(KEY_R)
	_check(arena.state.tick == 0 and arena.state.health == arena.settings.max_health,
		"Restart enters the arena with full health")
	await _test_fighters()
	print("Graphical acceptance: %d failures." % failures)
	quit(1 if failures else 0)

func _test_fighters() -> void:
	_press(KEY_F1)
	await process_frame
	await _click(arena.lab.fighter_buttons[State.Fighter.Kind.KNOX].get_global_rect().get_center())
	_check(arena.lab.visible and arena.state.fighter == State.Fighter.Kind.KNOX and arena.state.tick == 0,
		"Knox lab button starts a paused fresh run")
	await _click(arena.lab.mode_buttons[3].get_global_rect().get_center())
	_check(arena.state.variant == 3, "Knox lab variant selection")
	await _capture("charakterauswahl.png")
	_press(KEY_F1)
	await process_frame
	await _test_live_ability(false)
	await _capture("knox.png")
	_press(KEY_R)
	_check(arena.state.variant == 3 and arena.state.tick == 0 and arena.state.ability_count == 0,
		"Knox restart keeps variant and clears ability state")

	_press(KEY_F4)
	_check(arena.state.fighter == State.Fighter.Kind.JINX and arena.state.tick == 0,
		"F4 changes fighter during play")
	_press(KEY_F1)
	await process_frame
	for variant: int in range(5):
		await _click(arena.lab.mode_buttons[variant].get_global_rect().get_center())
		_check(arena.state.variant == variant, "Jinx lab button selected variant %d" % variant)
	_press(KEY_F1)
	await process_frame
	await _test_live_ability(true)
	await _capture("jinx.png")
	_press(KEY_R)
	_check(arena.state.variant == 4 and arena.state.tick == 0 and arena.state.jinx.steal_count == 0,
		"Jinx restart keeps variant and clears loot")
	_press(KEY_F2)
	await process_frame
	_check(arena.state.fighter == State.Fighter.Kind.ECHO and arena.state.tape.mode == Tape.Mode.MANUAL,
		"Returning from Jinx restores Echo's selected variant")

func _test_live_ability(is_jinx: bool) -> void:
	var used: bool = false
	for index: int in range(660):
		if arena.state.is_dead:
			break
		var offset: Vector2 = Vector2.ZERO
		var distance: float = INF
		for enemy: State.Enemy in arena.state.enemies:
			if is_jinx and enemy.was_stolen:
				continue
			var travel: Vector2 = enemy.position - arena.state.player_position
			if travel.length_squared() < distance:
				distance = travel.length_squared()
				offset = travel
		_steer(offset.normalized())
		var ready: bool = is_jinx or arena.state.knox.charge >= State.Knox.ACTION_CHARGE
		var range_px: float = 49.0 if is_jinx else 38.0
		if ready and distance < range_px * range_px:
			_press(KEY_SPACE)
		await physics_frame
		if arena.state.ability_hits > 0:
			used = true
			break
	_steer(Vector2.ZERO)
	_check(used, "WASD and the ability hit a live target with auto aim for %s" %
		State.Fighter.NAMES[arena.state.fighter])
	for index: int in range(5):
		await physics_frame

func _steer(direction: Vector2) -> void:
	_set_key(KEY_A, direction.x < -0.37)
	_set_key(KEY_D, direction.x > 0.37)
	_set_key(KEY_W, direction.y < -0.37)
	_set_key(KEY_S, direction.y > 0.37)

func _set_key(key: Key, pressed: bool) -> void:
	if bool(held_keys.get(key, false)) != pressed:
		held_keys[key] = pressed
		_send_key(key, pressed)

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var result: Error = image.save_png(capture_directory.path_join(filename))
	_check(result == OK, "Saved " + filename)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", description)

func _hold(key: Key, ticks: int) -> void:
	_send_key(key, true)
	for index: int in range(ticks):
		await physics_frame
	_send_key(key, false)

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	var release: InputEventKey = event.duplicate()
	release.pressed = false
	root.push_input(release)

func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _click(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	var release: InputEventMouseButton = event.duplicate()
	release.pressed = false
	root.push_input(release, true)
	await process_frame
