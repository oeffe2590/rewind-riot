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
	await _test_pile_inputs()
	await _test_clothesline_inputs()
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

func _test_pile_inputs() -> void:
	_press(KEY_F3)
	_check(arena.state.variant == State.Knox.PILE_UP, "F3 immediately opens Pile-Up")
	arena.state.spawns_enabled = false
	await _drive(Vector2.LEFT, 65)
	for index: int in range(20):
		arena.state.add_enemy(State.FIELD.get_center() + Vector2(2 + floori(index / 4.0) * 13, (index % 4 - 1.5) * 8), false)
	_steer(Vector2.RIGHT)
	for index: int in range(100):
		if arena.state.pile_enemies.size() == 20:
			break
		await physics_frame
	_check(arena.state.pile_enemies.size() == 20 and arena.state.knox.pile_phase == State.Knox.PilePhase.PUSHING,
		"WASD run collects a group of twenty")
	await _capture_state("knox-pile-up-pushing.png")
	await _drive(Vector2(1, -1), 8)
	var before_hook: Vector2 = arena.state.knox.pile_position
	await _drive(Vector2.UP, 24)
	_check(arena.state.knox.pile_phase == State.Knox.PilePhase.ROLLING
		and arena.state.knox.pile_direction == Vector2.RIGHT
		and is_equal_approx(arena.state.knox.pile_position.y, before_hook.y),
		"D to W+D to W releases the pile along the previous heading")
	await _capture_state("knox-pile-up-rolling.png")
	arena.state.add_enemy(arena.state.knox.pile_position + Vector2(38, 0), true)
	await _drive(Vector2.RIGHT, 64)
	_check(arena.state.pile_enemies.size() == 21, "Rolling pile sweeps in a shooter")
	await _drive(Vector2.DOWN, 28)
	_check(arena.state.ability_count == 2 and arena.state.knox.pile_direction.dot(Vector2.DOWN) > 0.9,
		"Knox reaches the flank on foot and redirects the pile downward")
	await _drive(Vector2.LEFT, 24)
	await _drive(Vector2.DOWN, 52)
	await _drive(Vector2.RIGHT, 50)
	_check(arena.state.ability_count == 3 and arena.state.knox.pile_direction.dot(Vector2.RIGHT) > 0.9,
		"Knox reaches the flank again and redirects the same pile right")
	_steer(Vector2.ZERO)
	for index: int in range(280):
		if arena.state.kills >= 21:
			break
		await physics_frame
	_check(arena.state.kills == 21 and arena.state.pile_enemies.is_empty()
		and arena.state.health == arena.state.max_health, "The redirected pile clears every captive at the wall")
	await _capture_state("knox-pile-up-impact.png")

func _test_clothesline_inputs() -> void:
	_press(KEY_F4)
	_check(arena.state.variant == State.Roxy.Mode.CLOTHESLINE, "F4 immediately opens Clothesline")
	arena.state.spawns_enabled = false
	var pivot: Vector2 = arena.state.roxy.balls[0].position
	for offset: Vector2 in [Vector2(-24, 17), Vector2(-48, 31), Vector2(-67, 45), Vector2(-82, 58)]:
		arena.state.add_enemy(pivot + offset, false)
	_set_key(KEY_SPACE, true)
	await _drive(Vector2.LEFT, 28)
	await _drive(Vector2.DOWN, 28)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED
		and arena.state.roxy.balls[0].position == pivot and arena.state.chain_enemies.size() == 4,
		"Held Space stays fixed while WASD sweeps four enemies onto the chain")
	await _capture_state("roxy-clothesline-anchored.png")
	_steer(Vector2.ZERO)
	_set_key(KEY_SPACE, false)
	await _drive(Vector2.ZERO, 4)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.REELING
		and arena.state.roxy.balls[0].position.distance_to(pivot) > 0.0, "Released Space reels toward Roxy")
	await _capture_state("roxy-clothesline-reeling.png")
	await _drive(Vector2.ZERO, 20)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE
		and arena.state.chain_enemies.is_empty() and arena.state.kills == 4,
		"Reel defeats all four and resumes the free pendulum")
	_press(KEY_F1)
	await process_frame
	await _capture("charakterauswahl-v0.4.png")
	_press(KEY_F1)

func _drive(direction: Vector2, ticks: int) -> void:
	_steer(direction)
	var until: int = arena.state.tick + ticks
	for index: int in range(ticks + 2):
		if arena.state.tick >= until or arena.state.is_dead:
			break
		await physics_frame
	_check(arena.state.tick >= until, "Live simulation advanced for the driven input")

func _capture_state(filename: String) -> void:
	arena.set_physics_process(false)
	await _capture(filename)
	arena.set_physics_process(true)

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
