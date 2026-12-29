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
	await _click(arena.lab.mode_buttons[1].get_global_rect().get_center())
	_check(arena.state.variant == 1, "Knox lab variant selection")
	_press(KEY_F1)
	await process_frame
	await _test_knox_dash()
	_press(KEY_R)
	_check(arena.state.variant == 1 and arena.state.tick == 0 and arena.state.ability_count == 0,
		"Knox restart keeps variant and clears ability state")

	_press(KEY_F4)
	_check(arena.state.fighter == State.Fighter.Kind.ROXY and arena.state.tick == 0,
		"F4 changes fighter during play")
	_press(KEY_F1)
	await process_frame
	for variant: int in range(5):
		await _click(arena.lab.mode_buttons[variant].get_global_rect().get_center())
		_check(arena.state.variant == variant, "Roxy lab button selected variant %d" % variant)
	await _capture("charakterauswahl.png")
	_press(KEY_F1)
	await process_frame
	await _test_roxy_swing()
	_press(KEY_R)
	_check(arena.state.variant == 0 and arena.state.tick == 0 and arena.state.roxy.combo == 0,
		"Roxy restart keeps variant and clears swing state")
	_press(KEY_F2)
	await process_frame
	_check(arena.state.fighter == State.Fighter.Kind.ECHO and arena.state.tape.mode == Tape.Mode.MANUAL,
		"Returning from Roxy restores Echo's selected variant")

func _test_knox_dash() -> void:
	arena.state.spawns_enabled = false
	await _hold(KEY_D, 50)
	var origin: Vector2 = arena.state.player_position
	for index: int in range(20):
		arena.state.add_enemy(origin + Vector2(22 + floori(index / 4.0) * 19, (index % 4 - 1.5) * 8), false)
	_steer(Vector2.RIGHT)
	_press(KEY_SPACE)
	for index: int in range(11):
		await physics_frame
	_check(arena.state.knox.dash_ticks > 0 and arena.state.kills > 0, "Knox is hitting the formation mid-dash")
	await _capture("knox.png")
	for index: int in range(16):
		await physics_frame
	_check(arena.state.kills == 20 and arena.state.health == arena.state.max_health,
		"Knox cleared the formation with WASD and one press of Space")
	_steer(Vector2.ZERO)

func _test_roxy_swing() -> void:
	_press(KEY_1)
	arena.state.spawns_enabled = false
	await _hold(KEY_S, 26)
	var ball: State.Roxy.Ball = arena.state.roxy.balls[0]
	var before: Vector2 = ball.position
	_press(KEY_F1)
	for index: int in range(3):
		await physics_frame
	_check(arena.lab.visible and ball.position == before, "The lab freezes the live chain")
	_press(KEY_F1)
	arena.state.add_enemy(ball.position + Vector2(-14, -13), true)
	arena.state.add_enemy(ball.position + Vector2(-36, -21), false)
	_steer(Vector2.UP)
	for index: int in range(14):
		await physics_frame
		if arena.state.ability_hits > 0:
			break
	_check(arena.state.ability_hits > 0 and ball.position.distance_to(before) > 2.0,
		"Roxy hits the target after a WASD reversal")
	await _capture("roxy.png")
	_steer(Vector2.ZERO)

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
