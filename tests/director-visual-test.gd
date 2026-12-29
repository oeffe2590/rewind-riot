extends SceneTree

const Director = preload("res://src/director-cut.gd")
const State = Director.State
const Run = Director.Run
const Profile = Director.Profile
const SCENE = preload("res://director-cut.tscn")
const ROUTE: Array[Vector2] = [Vector2(535, 185), Vector2(535, 245), Vector2(105, 245),
	Vector2(105, 115), Vector2(535, 115)]

var game: Director
var capture_directory: String
var play_profile: Profile.Kind
var comparison_only: bool
var failures: int
var held: Dictionary[Key, bool] = {}
var captured_elite: bool
var captured_tiers: bool
var captured_stats: bool
var final_wave_frame_ms: PackedFloat32Array
var final_wave_peak: Vector2i

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.size() not in [1, 2]:
		printerr("Usage: graphical Godot --script res://tests/director-visual-test.gd -- OUTPUT_DIR [PROFILE]")
		quit(2)
		return
	capture_directory = arguments[0]
	if arguments.size() == 2:
		comparison_only = arguments[1] == "compare"
		play_profile = arguments[1].to_int() as Profile.Kind
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")

func _run() -> void:
	game = SCENE.instantiate()
	root.add_child(game)
	await _focus_game()
	if comparison_only:
		await _compare_profiles()
		print("Director graphical profile comparison: %d failures." % failures)
		quit(1 if failures else 0)
		return
	await _capture("01-besetzung.png")
	await _click(game.menu.buttons[3 + play_profile])
	_press(KEY_F1)
	await process_frame
	_check(game.lab != null, "F1 opens the separate arena from the cast menu")
	_press(KEY_F5)
	await process_frame
	_check(game.lab == null and game.menu.visible, "F5 returns to the cast menu")
	game.menu.seed_field.text = "xyz"
	await _click(game.menu.buttons[0])
	_check(game.state.run.phase == Run.Phase.START and game.menu.seed_error.visible, "Invalid nonempty seed stays visible")
	game.menu.seed_field.text = "2590"
	await _click(game.menu.buttons[0])
	_check(game.state.run.seed_value == 2590, "Mouse confirms Echo and exact seed")
	await _capture("02-filmwahl.png")
	await _click(game.menu.buttons[_film()])
	_check(game.state.run.phase == Run.Phase.PLAY, "Mouse confirms a film")
	await _focus_game()
	_press(KEY_F3)
	_press(KEY_F1)
	_check(game.state.fighter == State.Fighter.Kind.ECHO and game.lab == null, "Variants and lab cannot change the run")
	game.set_physics_process(false)
	var position: Vector2 = game.state.player_position
	_key(KEY_D, true)
	for frame: int in range(24):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_D, false)
	_check(game.state.player_position.x > position.x + 30.0, "WASD movement reaches the running scene")
	game.set_physics_process(true)
	_press(KEY_ESCAPE)
	var frozen_tick: int = game.state.tick
	for frame: int in range(6):
		await physics_frame
	_check(game.paused and game.state.tick == frozen_tick, "Pause freezes the running scene")
	_press(KEY_ESCAPE)
	_check(not game.paused, "Escape resumes the running scene")
	game.set_physics_process(false)
	var bought: bool
	var late_pause: bool
	while game.state.run.phase == Run.Phase.PLAY:
		var wave: int = game.state.wave
		var waypoint: int
		while game.state.run.phase == Run.Phase.PLAY:
			var offset: Vector2 = _route_point(waypoint) - game.state.player_position
			if offset.length() < 23.0:
				waypoint = (waypoint + 1) % ROUTE.size()
				offset = _route_point(waypoint) - game.state.player_position
			_key(KEY_A, offset.x < -15.0)
			_key(KEY_D, offset.x > 15.0)
			_key(KEY_W, offset.y < -15.0)
			_key(KEY_S, offset.y > 15.0)
			var frame: int = game.state.run.wave_tick
			_key(KEY_SPACE, (wave == 1 and frame in range(45, 154)) or (wave > 1 and frame % 390 == 80))
			var step_start: int = Time.get_ticks_usec()
			game._physics_process(State.STEP_SECONDS)
			if game.state.run.wave_tick == frame and game.state.run.phase == Run.Phase.PLAY:
				if not game.has_focus:
					await _focus_game()
					if game.has_focus:
						continue
				_check(false, "Graphical step stalled; focus %s · pause %s" % [game.has_focus, game.paused])
				quit(1)
				return
			if wave == Run.WAVE_COUNT and frame == 550:
				await _capture("10-welle-zehn.png")
				_press(KEY_ESCAPE)
				late_pause = game.paused and game.state.run.stunts.size() == Run.WAVE_COUNT
				await _capture("11-pause-zehn-stunts.png")
				await _click(game.menu.buttons[1])
				_check(game.stats_open and game.paused, "Stats can be inspected without resuming the match")
				await _capture("15-werte-spaete-pause.png")
				await _click(game.menu.buttons[0])
				_press(KEY_ESCAPE)
			if wave == Run.WAVE_COUNT and frame >= Run.WAVE_TICKS - 360:
				final_wave_peak = final_wave_peak.max(Vector2i(game.state.enemies.size(), game.state.projectiles.size()))
				await RenderingServer.frame_post_draw
				final_wave_frame_ms.append((Time.get_ticks_usec() - step_start) / 1000.0)
			if wave == 1 and frame == 105:
				await _capture("03-arena.png")
			if wave == 1 and frame == 140:
				_check(game.state.risk.fracture_warning > 0, "Held Space visibly warns of a fracture")
				await _capture("04-echo-zeitbruch.png")
			if wave == 2 and frame == 90:
				_check(game.state.sets.active != null, "Level-set choice is visible in the following wave")
				await _capture("07-schauplatz-arena.png")
			if not captured_elite and game.state.elite.winding_up and game.state.elite.enemy != null:
				captured_elite = true
				await _capture("08-elite.png")
		_clear_keys()
		if game.state.run.phase in [Run.Phase.WON, Run.Phase.LOST]:
			break
		while game.state.run.phase == Run.Phase.LEVEL:
			if wave == 1:
				await _capture("05-level-schauplaetze.png")
			await _click(game.menu.buttons[0])
		_check(game.state.run.phase == Run.Phase.SHOP, "CUT transitions into the shop after W%d" % wave)
		if game.state.run.phase != Run.Phase.SHOP:
			break
		if wave == 1:
			await _capture("06-videothek.png")
		if not captured_tiers and game.state.run.offers.any(func(card: Run.Catalog.Card) -> bool: return card.tier > 0):
			captured_tiers = true
			await _capture("16-videothek-stufen.png")
		if not bought:
			var order: Array[int] = []
			var dodge_index: int = game.state.run.offers.find_custom(func(card: Run.Catalog.Card) -> bool: return card.id == &"dodge")
			if dodge_index >= 0:
				order.append(dodge_index)
			for index: int in range(game.state.run.offers.size()):
				if index != dodge_index:
					order.append(index)
			for index: int in order:
				if game.menu.buttons[index].disabled or game.state.run.offers[index].id == &"heal_now":
					continue
				var price: int = game.state.run.item_price(game.state.run.offers[index])
				var balance: int = game.state.run.credits
				await _click(game.menu.buttons[index])
				bought = game.state.run.credits == balance - price
				_check(bought, "Real mouse purchase deducts the price on the selected button")
				await _capture("06-videothek-nach-kauf.png")
				break
		if not captured_stats and bought:
			captured_stats = true
			await _click(game.menu.buttons[game.state.run.offers.size() + 1])
			_check(game.stats_open and not game.state.run.equipment.is_empty(), "Shop stats show the real purchased item")
			await _capture("17-werte-ausruestung.png")
			await _click(game.menu.buttons[0])
		await _click(game.menu.buttons.back())
		_check(game.state.run.phase == Run.Phase.FILM, "Next film opens after W%d" % wave)
		if game.state.run.phase != Run.Phase.FILM:
			break
		await _click(game.menu.buttons[_film()])
		_check(game.state.run.phase == Run.Phase.PLAY, "New film starts W%d" % (wave + 1))
	_check(captured_tiers and captured_stats, "Shop tier and gear screens were captured")
	_check(late_pause and not game.paused, "Final wave pauses and resumes with ten active stunts")
	print("Rendered %s · wave %d · %d LP · %d kills · %s" % [Profile.NAMES[play_profile], game.state.wave,
		game.state.health, game.state.kills, Run.Phase.keys()[game.state.run.phase]])
	_check(bought and captured_elite and game.state.run.phase == Run.Phase.WON, "Rendered campaign reaches victory with a real purchase and elite encounter")
	await _capture("09-abspann.png")
	if play_profile == Profile.Kind.CLASSIC:
		await _capture_melee()
		await _capture_enemy_roles()
	final_wave_frame_ms.sort()
	if not final_wave_frame_ms.is_empty():
		var p95: float = final_wave_frame_ms[ceili(final_wave_frame_ms.size() * 0.95) - 1]
		print("Rendered W10: %d samples, peak enemies/projectiles %s, p95 %.3f ms" %
			[final_wave_frame_ms.size(), final_wave_peak, p95])
	print("Director graphical acceptance: %d failures." % failures)
	quit(1 if failures else 0)

func _compare_profiles() -> void:
	var state: State = game.state
	_check(game.menu.selected_profile == Profile.Kind.WIDE and game.menu.buttons[4].button_pressed, "Wide is the visible default")
	_check(root.size == Vector2i(1280, 720), "Comparison uses the unchanged 2× window")
	await _capture("vergleich-auswahl.png")
	for index: int in range(Profile.SIZES.size()):
		var choice: Button = game.menu.buttons[3 + index]
		_check(choice.get_global_rect() == Rect2(22 + index * 203, 111, 190, 70),
			"Profile button retains its actual bounds after layout")
		_check(choice.text.begins_with("✓") == (index == Profile.Kind.WIDE),
			"Wide alone carries the default selection mark")
	_press(KEY_UP)
	await process_frame
	_check(game.menu.buttons[3].has_focus(), "Keyboard reaches the map row from the cast row")
	_press(KEY_ENTER)
	await process_frame
	_check(game.menu.selected_profile == Profile.Kind.CLASSIC, "Keyboard selects Classic")
	await _joy(JOY_BUTTON_DPAD_RIGHT)
	_check(game.menu.buttons[4].has_focus(), "Gamepad D-pad reaches Wide")
	await _joy(JOY_BUTTON_A)
	_check(game.menu.selected_profile == Profile.Kind.WIDE, "Gamepad A selects Wide (profile %s, ui_accept %s)" %
		[game.menu.selected_profile, InputMap.action_get_events(&"ui_accept")])
	var opening_film: StringName
	var route: int
	game.set_physics_process(false)
	for index: int in range(Profile.SIZES.size()):
		await _click(game.menu.buttons[3 + index])
		if index == 0:
			game.menu.seed_field.text = "2590"
		_check(game.menu.seed_field.text == "2590",
			"Selecting another map leaves the seed available")
		await _click(game.menu.buttons[0])
		_check(state.profile == index and state.run.seed_value == 2590, "Cast selection starts the chosen map with the retained seed")
		await _click(game.menu.buttons[_film()])
		_check(state.run.phase == Run.Phase.PLAY, "Comparison starts through film choice")
		if index == 0:
			opening_film = state.run.film.id
		_check(state.run.film.id == opening_film, "The same opening film is used on every stage")
		var camera: Transform2D = game.view.world_transform()
		var screen: Rect2 = camera * state.field
		_check(is_equal_approx(camera.get_scale().x, camera.get_scale().y)
			and Rect2(0, 45, 640, 269).encloses(screen), "Fixed camera fits the whole stage uniformly")
		var target: Vector2 = state.field.end - Vector2(24, 48)
		var cursor: Vector2 = camera * target
		root.warp_mouse(cursor)
		await create_timer(0.05).timeout
		var actual_cursor: Vector2 = game.view.get_local_mouse_position()
		_check(actual_cursor.distance_to(cursor) < 2.0, "X11 pointer reached the requested viewport position")
		var mouse := InputEventMouseButton.new()
		mouse.position = cursor
		mouse.global_position = cursor
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = true
		Input.parse_input_event(mouse)
		Input.flush_buffered_events()
		game._physics_process(State.STEP_SECONDS)
		_check(game.controls.uses_mouse and state.player_facing.dot((target - state.player_position).normalized()) > 0.999,
			"%s mouse aim at %s from %s (cursor %s, facing %s, focus %s, mouse aim %s)" %
			[Profile.NAMES[index], target, state.player_position, game.view.get_local_mouse_position(),
				state.player_facing, game.has_focus, game.controls.uses_mouse])
		mouse = mouse.duplicate()
		mouse.pressed = false
		Input.parse_input_event(mouse)
		Input.flush_buffered_events()
		route = 0
		while state.run.phase == Run.Phase.PLAY and state.run.wave_tick < 518:
			var before: int = state.run.wave_tick
			var relative: Vector2 = (ROUTE[route] - State.FIELD.position) / State.FIELD.size
			var offset: Vector2 = state.field.position + relative * state.field.size - state.player_position
			if offset.length() < 23.0:
				route = (route + 1) % ROUTE.size()
			_key(KEY_A, offset.x < -15.0)
			_key(KEY_D, offset.x > 15.0)
			_key(KEY_W, offset.y < -15.0)
			_key(KEY_S, offset.y > 15.0)
			game._physics_process(State.STEP_SECONDS)
			if state.run.wave_tick == before:
				_check(false, "Comparison step stalled; check window focus")
				break
		_clear_keys()
		_check(state.run.wave_tick == 518 and not state.enemies.is_empty(), "Matching capture shows live opponents on " + Profile.NAMES[index])
		await _capture("vergleich-" + Profile.NAMES[index].to_lower() + "-w1.png")
		_press(KEY_ESCAPE)
		await _click(game.menu.buttons[2])
		_check(game.menu.buttons[0].has_focus() and game.menu.seed_field.text == "2590",
			"Back to cast restores focus to the same figure and keeps the seed")
	game.set_physics_process(true)
	await _click(game.menu.buttons[6])
	_check(game.menu.seed_field.text.is_empty(), "Clear seed opens a fresh random run")
	await _click(game.menu.buttons[0])
	var random_seed: int = state.run.seed_value
	_check(random_seed > 0 and random_seed <= 999999999 and game.menu.seed_text == str(random_seed),
		"Blank seed starts a fresh random run and remembers its value")
	var offers: Array[Run.Catalog.Card] = state.run.offers.duplicate()
	await _click(game.menu.buttons[0])
	# Use a dedicated loss fixture to exercise the result and restart controls.
	for hit: int in range(state.max_health):
		state.hit_ticks = 0
		state.shield_ticks = 0
		state._hurt_player(1)
	await physics_frame
	await physics_frame
	_check(state.run.phase == Run.Phase.LOST, "Result screen follows the defeated run")
	await _capture("vergleich-grand-ergebnis.png")
	await _click(game.menu.buttons[0])
	_check(state.run.phase == Run.Phase.FILM and state.run.seed_value == random_seed
		and state.profile == Profile.Kind.GRAND, "Restart preserves figure, seed and Grand")
	for index: int in range(offers.size()):
		_check(state.run.offers[index].id == offers[index].id, "Restart reproduces film offers")
	await _click(game.menu.buttons[0])
	_press(KEY_ESCAPE)
	await _click(game.menu.buttons[2])

func _focus_game() -> void:
	root.grab_focus()
	for attempt: int in range(20):
		if root.has_focus() and game.has_focus:
			return
		await create_timer(0.05).timeout
	_check(false, "X11 window could not get focus")

func _route_point(index: int) -> Vector2:
	if play_profile == Profile.Kind.CLASSIC:
		return ROUTE[index]
	var relative: Vector2 = (ROUTE[index] - State.FIELD.position) / State.FIELD.size
	return game.state.field.position + relative * game.state.field.size

func _joy(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame

func _capture_melee() -> void:
	var state: State = game.state
	state.prepare(State.Fighter.Kind.KNOX, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	state.add_enemy(Vector2(387, 181), false)
	game.menu.hide()
	game.view.show()
	_key(KEY_D, true)
	for frame: int in range(33):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_D, false)
	_key(KEY_W, true)
	for frame: int in range(11):
		game._physics_process(State.STEP_SECONDS)
	_check(state.risk.piles.size() == 1, "Knox detaches a real pile using WASD")
	await _capture("12-knox-lawine.png")
	_clear_keys()
	state.prepare(State.Fighter.Kind.ROXY, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	var pivot: Vector2 = state.roxy.balls[0].position
	state.add_enemy(pivot.lerp(state.player_position, 0.45), false)
	_key(KEY_SPACE, true)
	_key(KEY_A, true)
	for frame: int in range(25):
		game._physics_process(State.STEP_SECONDS)
	_key(KEY_A, false)
	for frame: int in range(230):
		game._physics_process(State.STEP_SECONDS)
		if state.risk.snap_direction != Vector2.ZERO:
			break
	_check(state.risk.snap_direction != Vector2.ZERO, "Roxy overloads the anchored line using Space")
	await _capture("13-roxy-rueckschlag.png")
	_clear_keys()

func _capture_enemy_roles() -> void:
	var state: State = game.state
	state.prepare(State.Fighter.Kind.ECHO, 2590)
	state.run.wave = 5
	state.run.offers = [State.Catalog.films()[8]]
	state.begin_scene(0)
	state.spawns_enabled = false
	var patterns: Array[State.EnemyPattern] = [State.EnemyPattern.INTERCEPTOR, State.EnemyPattern.MAGNET,
		State.EnemyPattern.SPLITTER, State.EnemyPattern.SHIELD_BEARER, State.EnemyPattern.TRAPPER]
	var positions: Array[Vector2] = [Vector2(185, 215), Vector2(365, 259), Vector2(484, 259),
		Vector2(479, 127), Vector2(286, 129)]
	for index: int in range(patterns.size()):
		state.add_enemy(positions[index], false)
		state.enemy_roles.configure(state.enemies.back(), patterns[index], state.tick - 38)
	for frame: int in range(10):
		state.step(Vector2.LEFT, Vector2.UP)
	_check(not state.enemy_roles.snares.is_empty(), "Trapper has a visible cue in the role capture")
	await _capture("14-gegnerrollen.png")

func _film() -> int:
	for index: int in range(game.state.run.offers.size()):
		if game.state.run.offers[index].id in [&"blackout", &"frozen", &"canyon"]:
			return index
	return 0

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_check(image.save_png(capture_directory.path_join(filename)) == OK, "Save " + filename)

func _click(button: Button) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	root.warp_mouse(point)
	await create_timer(0.03).timeout
	_check(button.get_global_rect().has_point(root.get_mouse_position()), "X11 pointer reached button " + button.text)
	var mouse := InputEventMouseButton.new()
	mouse.position = point
	mouse.global_position = point
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	await process_frame
	mouse = mouse.duplicate()
	mouse.pressed = false
	root.push_input(mouse, true)
	await process_frame
	_check(game.get_viewport().get_visible_rect().size == Vector2(640, 360), "Logical viewport is 640 × 360")

func _press(keycode: Key) -> void:
	_key(keycode, true)
	_key(keycode, false)

func _key(keycode: Key, pressed: bool) -> void:
	if held.get(keycode, false) == pressed:
		return
	held[keycode] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _clear_keys() -> void:
	for keycode: Key in held.keys():
		_key(keycode, false)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
