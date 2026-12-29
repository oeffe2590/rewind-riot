extends SceneTree

const Arena = preload("res://src/arena.gd")
const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const SCENE = preload("res://arena.tscn")

var failures: int
var arena: Arena
var capture_directory: String

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.size() != 1:
		printerr("Usage: graphical Godot --script res://tests/arena-visual-test.gd -- OUTPUT_DIR")
		quit(2)
		return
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
	await _capture("entwicklermenue.png")
	for mode: int in range(5):
		await _click(arena.lab.mode_buttons[mode].get_global_rect().get_center())
		_check(arena.state.tape.mode == mode, "Physical lab control selected mode %d" % mode)
	_press(KEY_F1)
	await process_frame
	_check(not arena.lab.visible, "F1 resumes the arena")
	_press(KEY_R)
	await process_frame
	_check(arena.state.tick <= 2 and arena.state.health == arena.settings.max_health,
		"Restart enters the arena with full health")
	print("Graphical acceptance: %d failures." % failures)
	quit(1 if failures else 0)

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
	_send_key(key, true)
	_send_key(key, false)

func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)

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
