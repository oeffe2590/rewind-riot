extends SceneTree

const Director = preload("res://src/director-cut.gd")
const State = preload("res://src/director-state.gd")
const Camera = preload("res://src/director-camera.gd")
const Pilot = preload("res://tests/playtest-pilot.gd")
const Run = State.Run
const SCENE = preload("res://director-cut.tscn")
const SEEDS: Array[int] = [17, 310, 2590]
const MOVE_KEYS: Array[Key] = [KEY_A, KEY_D, KEY_W, KEY_S]

var output_dir: String
var game: Director
var pilot: Pilot
var last_move: Vector2
var last_held: bool
var shots: Dictionary[String, bool] = {}
var passed: bool = true

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Pass an existing absolute output directory.")
		quit(2)
		return
	output_dir = args[0]
	if args.size() <= 3:
		var selection: String = args[1] if args.size() > 1 else "all"
		var character: int = -1
		if args.size() == 3 and args[2].is_valid_int():
			character = args[2].to_int()
		if selection not in ["all", "novice", "experienced"] or (args.size() == 3 and character not in range(4)):
			printerr("Matrix arguments: [all|novice|experienced] [character index (0–3)].")
			quit(2)
			return
		call_deferred("_matrix", selection, character)
	elif args.size() in [4, 5] and args[1].is_valid_int() and args[1].to_int() in range(4) \
			and args[2].is_valid_int() and args[3] in ["bold", "careful", "novice"] \
			and (args.size() == 4 or args[4] in ["replay", "fresh"]):
		call_deferred("_graphical", args[1].to_int(), args[2].to_int(), args[3], args[4] if args.size() == 5 else "")
	else:
		printerr("Graphical arguments: character index (0–3), seed, careful|bold|novice [replay|fresh].")
		quit(2)

func _matrix(selection: String, character_index: int) -> void:
	var file: FileAccess = FileAccess.open(output_dir.path_join("runs.jsonl"), FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	var characters: Array[State.Content.Character] = State.Content.characters()
	if character_index >= 0:
		characters = [characters[character_index]]
	var styles: Array[String] = ["careful", "bold", "novice"]
	if selection == "experienced":
		styles = ["careful", "bold"]
	elif selection == "novice":
		styles = ["novice"]
	for character: State.Content.Character in characters:
		for style: String in styles:
			for seed_value: int in SEEDS:
				var row: Dictionary = _run(character, seed_value, style)
				file.store_line(JSON.stringify(row))
				file.flush()
				print("%s %s %d → %s W%d, %d LP, %d kills" % [character.title, row.style, seed_value,
					row.outcome, row.wave, row.health, row.kills])
				passed = passed and row.outcome in ["won", "lost"]
	quit(0 if passed else 1)

func _run(character: State.Content.Character, seed_value: int, style: String) -> Dictionary:
	var state := State.new()
	var camera := Camera.new()
	var driver := Pilot.new(seed_value, style)
	# Identical starting offers for each character/style/seed on both revisions.
	state.prepare(character.archetype, seed_value, State.Profile.Kind.GRAND, Run.Difficulty.Tier.ORIGINAL, character.id)
	var frames: int
	var special_ticks: int
	var pushing_ticks: int
	var release_ticks: int
	var low_health_ticks: int
	var cuts: Array[Dictionary] = []
	var films: PackedStringArray = []
	var purchases: PackedStringArray = []
	var levels: PackedStringArray = []
	var bought: bool
	var will_buy_again: bool
	var considered_reroll: bool
	while frames <= Run.WAVE_TICKS * Run.WAVE_COUNT:
		match state.run.phase:
			Run.Phase.FILM:
				if not state.begin_scene(driver.choose(state)):
					break
				films.append(state.run.film.display_name())
				camera.snap(state.field, state.player_position)
				driver.reset_scene()
				bought = false
				will_buy_again = false
				considered_reroll = false
			Run.Phase.PLAY:
				var before: Vector2 = state.player_position
				driver.react(state, camera.visible_world())
				state.step(driver.move, Vector2.ZERO, driver.pressed, driver.held)
				camera.follow(state.field, state.player_position, state.player_position - before)
				frames += 1
				special_ticks += int(not state.run.active_specials().is_empty())
				pushing_ticks += int(state.risk.pushing != null)
				low_health_ticks += int(state.health <= 3)
				release_ticks += int(state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED \
					and state.risk.meter >= State.Loadout.surge_threshold(state.run.rank(&"edge")))
				if state.run.phase != Run.Phase.PLAY:
					cuts.append({"wave": state.wave, "health": state.health, "kills": state.kills,
						"tick": state.run.wave_tick, "credits": state.run.credits})
			Run.Phase.LEVEL:
				var card: Run.Catalog.Card = state.run.choose_upgrade(driver.choose(state))
				if card == null:
					break
				levels.append(card.display_name())
				state.apply_card(card)
			Run.Phase.SHOP:
				if driver.novice and not considered_reroll:
					considered_reroll = true
					if state.run.can_reroll(state.health < state.max_health) and driver.rng.randf() < 0.20:
						state.run.reroll(state.health < state.max_health)
				var index: int = driver.choose(state) if not bought or will_buy_again else -1
				if index < 0:
					state.run.open_films()
					continue
				var card: Run.Catalog.Card = state.run.buy(index, state.health < state.max_health)
				if card == null:
					break
				purchases.append(card.display_name())
				state.apply_card(card)
				will_buy_again = driver.novice and not bought and driver.rng.randf() < 0.32
				bought = true
			_:
				break
	return {"character": character.title, "style": style, "seed": seed_value,
		"outcome": "won" if state.run.phase == Run.Phase.WON else "lost" if state.run.phase == Run.Phase.LOST else "unfinished",
		"wave": state.wave, "completedWaves": state.completed_waves, "ticks": frames, "kills": state.kills,
		"health": state.health, "credits": state.run.credits, "films": films, "levels": levels,
		"purchases": purchases, "rerolls": state.run.paid_rerolls, "cuts": cuts,
		"specialTicks": special_ticks, "pushingTicks": pushing_ticks,
		"releaseTicks": release_ticks, "lowHealthTicks": low_health_ticks, "attempts": driver.attempts,
		"hesitations": driver.hesitations, "reversals": driver.reversals, "metrics": state.run_metrics}

func _graphical(index: int, seed_value: int, style: String, replay_action: String) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Graphical playtest requires a window.")
		quit(2)
		return
	Input.use_accumulated_input = false
	root.title = "Rewind Riot Playtest"
	game = SCENE.instantiate()
	root.add_child(game)
	root.grab_focus()
	await _capture("01-home")
	await _click(Vector2(343, 332))
	await _capture("02-audio")
	await _click(Vector2(310, 142))
	await _click(Vector2(91, 332))
	await _click(Vector2(95, 128))
	await _capture("03-cast")
	await _click(Vector2(42 + (index % 3) * 200, 145 + (index / 3) * 92))
	await _capture("04-character")
	await _click(Vector2(528, 334))
	await _click(Vector2(71, 297))
	for digit: String in str(seed_value):
		var event := InputEventKey.new()
		event.keycode = KEY_0 + digit.to_int()
		event.unicode = digit.unicode_at(0)
		event.pressed = true
		root.push_input(event)
	await _capture("05-difficulty")
	await _click(Vector2(521, 334))
	var state: State = game.state
	if state.run.phase != Run.Phase.FILM or state.run.seed_value != seed_value \
			or state.character.id != State.Content.characters()[index].id:
		printerr("Campaign selection did not match the requested character and seed.")
		quit(1)
		return
	pilot = Pilot.new(seed_value, style)
	var was_paused: bool
	var shop_wave: int
	var finished: bool
	var start: int = Time.get_ticks_msec()
	var transcript: FileAccess = FileAccess.open(output_dir.path_join("journey.jsonl"), FileAccess.WRITE)
	if transcript == null:
		quit(2)
		return
	while Time.get_ticks_msec() - start < 420000:
		match state.run.phase:
			Run.Phase.FILM:
				await _capture("06-film")
				if not state.run.active_specials().is_empty():
					await _capture("15-film-equipped")
				var choice: int = pilot.choose(state)
				_log(transcript, state, state.run.offers[choice].display_name())
				pilot.reset_scene()
				await _click(Vector2(104, 141 + choice * 75))
			Run.Phase.PLAY:
				if state.run.wave_tick >= 60 and not was_paused:
					was_paused = true
					await _capture("07-combat")
					_tap(KEY_ESCAPE)
					await _capture("08-pause")
					if not game.paused:
						passed = false
					var pause_tick: int = state.tick
					await _click(Vector2(565, 71))
					await _capture("09-pause-audio")
					await _click(Vector2(538, 201))
					await _click(Vector2(538, 201))
					await _click(Vector2(86, 333))
					_tap(KEY_ESCAPE)
					passed = passed and state.tick == pause_tick and not game.paused
				if state.run.wave_tick > 120 and not state.run.active_specials().is_empty():
					await _capture("16-equipped-combat")
				if state.risk.pushing != null and not state.run.active_specials().is_empty():
					await _capture("17-equipped-pushing", func() -> bool: return state.risk.pushing != null)
				if state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED:
					if state.risk.meter >= 0.9:
						await _capture("18-critical-tension", func() -> bool: return _is_anchored_at(state, 0.9))
					elif not state.run.active_specials().is_empty():
						var threshold: float = State.Loadout.surge_threshold(state.run.rank(&"edge"))
						if _is_anchored_at(state, threshold):
							await _capture("17-equipped-tension", func() -> bool: return _is_anchored_at(state, threshold))
				if state.risk.fracture_warning > 0:
					await _capture("18-fracture")
				if state.wave >= 8 and state.run.wave_tick > 540:
					await _capture("19-finale-combat")
				if state.run.phase == Run.Phase.PLAY:
					pilot.react(state, game.camera.visible_world())
					_drive(pilot.move, pilot.held, pilot.pressed)
				await physics_frame
			Run.Phase.LEVEL, Run.Phase.SHOP:
				_drive(Vector2.ZERO, false, false)
				var shop: bool = state.run.phase == Run.Phase.SHOP
				await _capture("12-shop" if shop else "10-level")
				var option: int = -1 if shop and shop_wave == state.wave else pilot.choose(state)
				if option < 0:
					if not shop:
						break
					await _click(Vector2(403, 329))
				else:
					_log(transcript, state, state.run.offers[option].display_name())
					await _click(Vector2(102, 150 + option * 55))
					await _capture("13-shop-comparison" if shop else "11-level-comparison")
					await _click(Vector2(520, 327))
					if shop:
						shop_wave = state.wave
						await _capture("14-shop-after-purchase")
			Run.Phase.LOST, Run.Phase.WON:
				_drive(Vector2.ZERO, false, false)
				_log(transcript, state, "result")
				await _capture("20-result")
				finished = true
				break
			_:
				break
		if not game.has_focus:
			_drive(Vector2.ZERO, false, false)
			var focus_deadline: int = Time.get_ticks_msec() + 15000
			while not game.has_focus and Time.get_ticks_msec() < focus_deadline:
				await process_frame
			if not game.has_focus:
				printerr("Test window lost focus for 15 seconds.")
				break
	if finished and not replay_action.is_empty():
		await _verify_replay(seed_value, state.character.id, state.run.difficulty, replay_action == "fresh")
	print("Graphical %s: %s, %d captures" % [
		"pass" if finished and passed else "failed", state.character.title, shots.size()])
	quit(0 if finished and passed else 1)

func _verify_replay(seed_value: int, character_id: StringName, tier: Run.Difficulty.Tier, fresh: bool) -> void:
	var target: Button
	var label: String = "Neuer Run · neuer Seed" if fresh else "Replay · gleicher Seed"
	for button: Button in game.menu.buttons:
		if button.text == label:
			target = button
			break
	if target == null:
		passed = false
		printerr("Missing result action: " + label)
		return
	await _click(target.get_global_rect().get_center())
	var state: State = game.state
	var expected_seed: bool = state.run.seed_value != seed_value if fresh else state.run.seed_value == seed_value
	passed = passed and state.run.phase == Run.Phase.FILM and state.character.id == character_id \
		and state.run.difficulty == tier and expected_seed
	print("%s: %d → %d (%s)" % [label, seed_value, state.run.seed_value, "pass" if expected_seed else "fail"])
	await _capture("21-restarted-film")

func _log(file: FileAccess, state: State, choice: String) -> void:
	file.store_line(JSON.stringify({"phase": Run.Phase.keys()[state.run.phase], "wave": state.wave,
		"health": state.health, "kills": state.kills, "tick": state.run.wave_tick, "seed": state.run.seed_value, "choice": choice}))
	file.flush()

func _is_anchored_at(state: State, threshold: float) -> bool:
	return state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED and state.risk.meter >= threshold

func _capture(label: String, is_relevant: Callable = Callable()) -> void:
	if shots.has(label):
		return
	await RenderingServer.frame_post_draw
	if is_relevant.is_valid() and not is_relevant.call():
		return
	var image: Image = root.get_texture().get_image()
	if image == null or image.save_png(output_dir.path_join(label + ".png")) != OK:
		passed = false
	else:
		shots[label] = true

func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	await process_frame

func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)

func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)

func _drive(move: Vector2, held: bool, pressed: bool) -> void:
	var directions: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
	for index: int in range(MOVE_KEYS.size()):
		var down: bool = move.dot(directions[index]) > 0
		if down != (last_move.dot(directions[index]) > 0):
			_key(MOVE_KEYS[index], down)
	if held != last_held or pressed:
		_key(KEY_SPACE, held or pressed)
		if pressed and not held:
			_key(KEY_SPACE, false)
	last_move = move
	last_held = held
