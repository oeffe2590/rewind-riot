extends SceneTree

const Director = preload("res://src/director-cut.gd")
const State = Director.State
const Run = Director.Run
const SCENE = preload("res://director-cut.tscn")
const ROUTE: Array[Vector2] = [Vector2(535, 185), Vector2(535, 245), Vector2(105, 245),
	Vector2(105, 115), Vector2(535, 115)]

var game: Director
var capture_directory: String
var failures: int
var held: Dictionary[Key, bool] = {}
var captured_elite: bool
var captured_tiers: bool
var captured_stats: bool
var final_wave_frame_ms: PackedFloat32Array
var final_wave_peak: Vector2i

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or arguments.size() != 1:
		printerr("Usage: graphical Godot --script res://tests/director-visual-test.gd -- OUTPUT_DIR")
		quit(2)
		return
	capture_directory = arguments[0]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")

func _run() -> void:
	game = SCENE.instantiate()
	root.add_child(game)
	await _capture("01-besetzung.png")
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
	_press(KEY_F3)
	_press(KEY_F1)
	_check(game.state.fighter == State.Fighter.Kind.ECHO and game.lab == null, "Variants and lab cannot change the run")
	var position: Vector2 = game.state.player_position
	_key(KEY_D, true)
	for frame: int in range(24):
		await physics_frame
	_key(KEY_D, false)
	_check(game.state.player_position.x > position.x + 30.0, "Real WASD movement reaches the running scene")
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
	for wave: int in range(1, Run.WAVE_COUNT + 1):
		var waypoint: int
		while game.state.run.phase == Run.Phase.PLAY:
			var offset: Vector2 = ROUTE[waypoint] - game.state.player_position
			if offset.length() < 23.0:
				waypoint = (waypoint + 1) % ROUTE.size()
				offset = ROUTE[waypoint] - game.state.player_position
			_key(KEY_A, offset.x < -15.0)
			_key(KEY_D, offset.x > 15.0)
			_key(KEY_W, offset.y < -15.0)
			_key(KEY_S, offset.y > 15.0)
			var frame: int = game.state.run.wave_tick
			_key(KEY_SPACE, (wave == 1 and frame in range(45, 154)) or (wave > 1 and frame % 390 == 80))
			var step_start: int = Time.get_ticks_usec()
			game._physics_process(State.STEP_SECONDS)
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
		_check(game.state.run.phase == Run.Phase.SHOP, "CUT transitions into the shop")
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
		await _click(game.menu.buttons[_film()])
	_check(captured_tiers and captured_stats, "Shop tier and gear screens were captured")
	_check(late_pause and not game.paused, "Final wave pauses and resumes with ten active stunts")
	_check(bought and captured_elite and game.state.run.phase == Run.Phase.WON, "Rendered campaign reaches victory with a real purchase and elite encounter")
	await _capture("09-abspann.png")
	await _capture_melee()
	await _capture_enemy_roles()
	final_wave_frame_ms.sort()
	if not final_wave_frame_ms.is_empty():
		var p95: float = final_wave_frame_ms[ceili(final_wave_frame_ms.size() * 0.95) - 1]
		print("Rendered W10: %d samples, peak enemies/projectiles %s, p95 %.3f ms" %
			[final_wave_frame_ms.size(), final_wave_peak, p95])
	print("Director graphical acceptance: %d failures." % failures)
	quit(1 if failures else 0)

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
