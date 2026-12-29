extends SceneTree

const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const Arena = preload("res://src/arena.gd")
const SCENE = preload("res://arena.tscn")

var failures: int
var checks: int

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_movement_and_contact()
	_test_combat_and_resources()
	_test_reset_and_waves()
	_test_continuous_echo()
	_test_clips()
	await _test_live_scene()
	print("Rewind Riot: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)

func _state(mode: Tape.Mode = Tape.Mode.SOLO) -> State:
	var state := State.new()
	state.reset(State.Settings.new(), mode)
	state.spawns_enabled = false
	return state

func _test_movement_and_contact() -> void:
	var state: State = _state()
	var start: Vector2 = state.player_position
	state.step(Vector2(1, 1), Vector2.ZERO)
	_check(is_equal_approx(start.distance_to(state.player_position), state.settings.player_speed / 60.0),
		"Diagonal movement respects speed")
	for index: int in range(250):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.player_position.x == State.FIELD.end.x - 9, "Player stays inside the arena")
	state = _state()
	state.next_shot_tick = 999
	state.add_enemy(state.player_position + Vector2(14.5, 0), false)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == state.settings.max_health - 1, "Contact uses post-movement distance")
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == state.settings.max_health - 1, "Hit cooldown prevents immediate repeat damage")

func _test_combat_and_resources() -> void:
	var state: State = _state()
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.projectiles.is_empty(), "Autofire with no target is silent")
	state.add_enemy(state.player_position, false)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.kills == 1 and state.experience == 1, "Autofire hits overlapping melee; crystal is collected")

	state = _state()
	var target := Vector2(192, 160)
	state.next_shot_tick = 999
	state.add_enemy(target + Vector2(18, 0), false)
	state.add_enemy(target, false)
	state.add_projectile(target - Vector2(16, 0), Vector2(3000, 0), State.Faction.PLAYER, 1)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.enemies.size() == 1 and state.enemies[0].position.x > target.x,
		"Swept shot crosses a cell boundary and damages the first enemy on its path")
	_check(state.crystals.size() == 1 and state.experience == 0, "Distant crystal stays on the field")
	state.player_position = state.crystals[0]
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.crystals.is_empty() and state.experience == 1, "Crystal pickup increases experience")

	state.add_enemy(state.player_position + Vector2(110, 0), true)
	state.enemies.back().shot_tick = state.tick
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.projectiles.size() == 1 and state.projectiles[0].faction == State.Faction.HOSTILE,
		"Ranged enemy fires a hostile projectile")
	state.health = 1
	state.add_projectile(state.player_position - Vector2(20, 0), Vector2(2400, 0), State.Faction.HOSTILE, 1)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.is_dead and state.health == 0, "Swept hostile hit can end the run")
	var final_tick: int = state.tick
	state.step(Vector2.LEFT, Vector2.UP)
	_check(state.tick == final_tick, "Dead simulation is frozen")

func _test_reset_and_waves() -> void:
	var state: State = _state(Tape.Mode.ORIGINAL)
	state.reset(state.settings, Tape.Mode.ORIGINAL)
	state.step(Vector2.ZERO, Vector2.ZERO)
	var first: Vector2 = state.enemies[0].position
	var ranged: bool = state.enemies[0].is_ranged
	state.reset(state.settings, Tape.Mode.ORIGINAL)
	_check(state.tick == 0 and state.enemies.is_empty() and state.crystals.is_empty()
		and state.projectiles.is_empty() and state.tape.history_size == 0 and not state.is_dead,
		"Restart clears arena, timer and recorder state")
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.enemies[0].position == first and state.enemies[0].is_ranged == ranged,
		"Same seed produces the same opening spawn")
	var wave_two := _state()
	wave_two.reset(wave_two.settings, Tape.Mode.SOLO)
	var quota: int = wave_two.wave_remaining
	wave_two.enemies.clear()
	wave_two.wave_remaining = 0
	for index: int in range(92):
		wave_two.step(Vector2.ZERO, Vector2.ZERO)
	_check(wave_two.wave == 2 and wave_two.wave_remaining > quota, "Cleared wave advances to a larger quota")

func _test_continuous_echo() -> void:
	var solo: State = _state()
	solo.step(Vector2.RIGHT, Vector2.UP)
	_check(solo.tape.history_size == 0 and solo.tape.copies.is_empty(), "Solo stores no recording")
	for mode: Tape.Mode in [Tape.Mode.ORIGINAL, Tape.Mode.RETARGET]:
		var state: State = _state(mode)
		state.settings.copy_count = 1
		state.settings.delay_seconds = 0.25
		state.step(Vector2.RIGHT, Vector2.UP)
		var recorded_position: Vector2 = state.player_position
		state.next_shot_tick = 999
		for index: int in range(14):
			state.step(Vector2.RIGHT, Vector2.ZERO)
		_check(state.tape.copies.is_empty(), "No premature continuous playback")
		state.add_enemy(recorded_position + Vector2(120, 0), false)
		state.step(Vector2.RIGHT, Vector2.ZERO)
		var shot: State.Projectile = state.projectiles.back()
		_check(state.tape.copies.size() == 1 and state.tape.copies[0] == recorded_position
			and shot.faction == State.Faction.ECHO, "Exact recorded step and shot are replayed")
		if mode == Tape.Mode.ORIGINAL:
			_check(shot.velocity.normalized().is_equal_approx(Vector2.UP), "B keeps original direction")
		else:
			_check(shot.velocity.x > 0 and absf(shot.velocity.y) < 1, "C aims at a new live target")
		state.change_mode(Tape.Mode.MANUAL)
		_check(state.projectiles.size() == 1 and state.projectiles[0].faction == State.Faction.PLAYER
			and state.tape.copies.is_empty() and state.tape.history_size == 0,
			"Switching mode drops only old echo projectiles and recording")
		for index: int in range(35):
			state.step(Vector2.ZERO, Vector2.ZERO)
		_check(state.projectiles.is_empty(), "Old shots do not return after switching modes")

	var empty: State = _state(Tape.Mode.RETARGET)
	empty.settings.delay_seconds = 0.25
	empty.step(Vector2.ZERO, Vector2.UP)
	empty.next_shot_tick = 999
	for index: int in range(15):
		empty.step(Vector2.ZERO, Vector2.ZERO)
	_check(not empty.tape.copies.is_empty() and empty.projectiles.size() == 1, "C skips shot if no target exists")

	var tape := Tape.new()
	for index: int in range(Tape.HISTORY_TICKS * 3):
		tape.step(index, Vector2(index, 0), Vector2.ZERO, 4, 240)
	_check(tape.history_size == Tape.HISTORY_TICKS and tape.positions.size() == Tape.HISTORY_TICKS,
		"History memory stays bounded across wraps")
	_check(tape.copies.size() == 4 and tape.copies[3].x == Tape.HISTORY_TICKS * 2 - 1,
		"Maximum delayed copy reads oldest valid sample before overwrite")

func _test_clips() -> void:
	var tape := Tape.new()
	tape.reset(Tape.Mode.TRIGGER)
	tape.action(0, 1, 15)
	_check(tape.clips.is_empty(), "D tolerates empty history")
	for tick: int in range(3):
		tape.step(tick, Vector2(tick, 0), Vector2.RIGHT if tick == 0 else Vector2.ZERO, 1, 15)
	_check(tape.copies.is_empty(), "D waits for input")
	tape.action(3, 1, 15)
	tape.step(3, Vector2(3, 0), Vector2.ZERO, 1, 15)
	_check(tape.copies.size() == 1 and tape.shot_directions.size() == 1, "D replays a recorded action")
	for tick: int in range(4, 6):
		tape.step(tick, Vector2(tick, 0), Vector2.ZERO, 1, 15)
	tape.action(6, 1, 15)
	tape.step(6, Vector2(6, 0), Vector2.ZERO, 1, 15)
	_check(tape.clips.size() == 1 and tape.clips[0].start_tick == 6 and tape.copies.size() == 1,
		"D accepts input on the first step after playback")

	tape.reset(Tape.Mode.MANUAL)
	tape.step(0, Vector2.ZERO, Vector2.DOWN, 1, 15)
	_check(tape.history_size == 0, "E is idle before manual recording")
	tape.action(1, 1, 15)
	tape.step(1, Vector2(11, 12), Vector2.UP, 1, 15)
	tape.action(2, 1, 15)
	tape.step(2, Vector2.ZERO, Vector2.ZERO, 1, 15)
	_check(tape.copies.size() == 1 and tape.copies[0] == Vector2(11, 12)
		and tape.shot_directions.size() == 1 and tape.shot_directions[0] == Vector2.UP,
		"E starts and stops manually and replays only the recorded interval")
	tape.action(3, 2, 15)
	_check(tape.recording, "E accepts input on the first step after playback")
	for tick: int in range(3, 244):
		tape.step(tick, Vector2.ZERO, Vector2.ZERO, 2, 15)
	_check(not tape.recording and tape.clips.size() == 2
		and tape.clips[0].positions.size() == Tape.CLIP_TICKS
		and tape.clips[1].start_tick - tape.clips[0].start_tick == 15,
		"E stops at four seconds and staggers multiple copies")

func _test_live_scene() -> void:
	var controls := Arena.Controls.new()
	_check(controls.aim(Vector2.RIGHT, true) == Vector2.ZERO, "Cursor movement alone keeps automatic aim")
	Input.action_press(&"aim_mouse")
	_check(controls.aim(Vector2(50, 0), true) == Vector2.RIGHT
		and controls.aim(Vector2(50, 0), false) == Vector2.ZERO, "Held mouse aim applies inside the arena")
	Input.action_release(&"aim_mouse")
	_check(controls.aim(Vector2.RIGHT, true) == Vector2.ZERO, "Mouse release restores automatic aim")
	var arena: Arena = SCENE.instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	arena._change_mode(Tape.Mode.MANUAL)
	arena.settings.game_speed = 0.25
	arena._restart()
	_send_key(KEY_SPACE)
	for index: int in range(3):
		arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.tick == 0 and arena.pending_ability_presses == 1,
		"Echo input waits for a simulation tick at 0.25 speed")
	arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.tape.recording and arena.pending_ability_presses == 0, "Slow tick consumes queued action")
	_send_key(KEY_F1)
	_check(arena.lab.visible, "F1 opens the lab through the input path")
	arena.lab.mode_buttons[Tape.Mode.RETARGET].pressed.emit()
	_check(arena.state.tape.mode == Tape.Mode.RETARGET and not arena.state.tape.recording,
		"Lab switches the live mode and cancels recording")
	_send_joy_button(JOY_BUTTON_DPAD_RIGHT)
	_check(arena.state.tape.mode == Tape.Mode.TRIGGER, "Controller D-pad selects the next variant in the lab")
	_send_joy_button(JOY_BUTTON_DPAD_LEFT)
	_check(arena.state.tape.mode == Tape.Mode.RETARGET, "Controller D-pad selects the previous variant in the lab")
	arena.lab.restart_requested.emit()
	_check(not arena.lab.visible and arena.state.tick == 0 and arena.state.health == arena.settings.max_health,
		"Lab restart resumes the arena from step zero")
	_send_key(KEY_F3)
	_check(arena.state.fighter == State.Fighter.Kind.KNOX and arena.state.variant == State.Knox.PILE_UP
		and arena.state.tick == 0 and arena.state.max_health == arena.settings.max_health + 2,
		"F3 opens Pile-Up with a fresh run and Knox's health")
	_send_key(KEY_5)
	_check(arena.state.variant == 4, "Number keys select Knox variants")
	_send_key(KEY_F2)
	_check(arena.state.fighter == State.Fighter.Kind.ECHO and arena.state.tape.mode == Tape.Mode.RETARGET,
		"Returning to Echo restores the selected variant")
	_send_key(KEY_F1)
	_send_joy_button(JOY_BUTTON_RIGHT_SHOULDER)
	_check(arena.lab.visible and arena.state.fighter == State.Fighter.Kind.KNOX and arena.state.variant == 4,
		"Controller shoulder cycles fighter without leaving the lab")
	_send_joy_button(JOY_BUTTON_LEFT_SHOULDER)
	_check(arena.lab.visible and arena.state.fighter == State.Fighter.Kind.ECHO,
		"Other shoulder cycles back to Echo")
	_send_key(KEY_F4)
	_check(arena.lab.visible and arena.state.fighter == State.Fighter.Kind.ROXY and arena.state.tick == 0
		and arena.state.variant == State.Roxy.Mode.CLOTHESLINE, "F4 selects Clothesline while paused")
	_check(arena.lab.fighter_buttons[State.Fighter.Kind.ROXY].button_pressed
		and not arena.lab.fighter_buttons[State.Fighter.Kind.KNOX].button_pressed
		and not arena.lab.fighter_buttons[State.Fighter.Kind.ECHO].button_pressed, "F4 highlights only Roxy in the lab")
	_send_key(KEY_5)
	_check(arena.state.variant == 4, "Number keys select Roxy variants while paused")
	for control: Control in arena.lab.echo_controls:
		_check(not control.visible, "Echo-only lab settings are hidden for Roxy")
	for child: Node in arena.lab.get_children():
		if child is SpinBox and (child as SpinBox).visible:
			var field: LineEdit = (child as SpinBox).get_line_edit()
			field.grab_focus()
			_send_key(KEY_1)
			_check(arena.state.variant == 4, "Numeric editing does not switch variants")
			field.release_focus()
			break
	_send_key(KEY_R)
	_check(not arena.lab.visible and arena.state.tick == 0 and arena.state.variant == 4,
		"R restarts directly from the lab")
	_test_chain_input(arena)
	arena.queue_free()
	await process_frame

func _test_chain_input(arena: Arena) -> void:
	_send_key(KEY_6)
	_check(arena.state.variant == State.Roxy.Mode.CLOTHESLINE, "6 selects Clothesline")
	_set_controller_ability(true)
	_set_controller_ability(false)
	for index: int in range(4):
		arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED, "Brief X tap anchors even at 0.25 speed")
	for index: int in range(4):
		arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.REELING, "Brief X tap releases on the next step")

	arena.settings.game_speed = 1.0
	_send_key(KEY_R)
	_set_controller_ability(true)
	arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED, "Held X stays anchored")
	_send_key(KEY_F1)
	_set_controller_ability(false)
	_send_key(KEY_F1)
	for index: int in range(10):
		arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE, "Releasing while the lab is open completes on resume")

	_set_controller_ability(true)
	arena._physics_process(State.STEP_SECONDS)
	root.focus_exited.emit()
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.REELING, "Focus loss ends the hold")
	root.focus_entered.emit()
	for index: int in range(10):
		arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE, "Focus return with X held does not anchor again")
	_set_controller_ability(false)
	_set_controller_ability(true)
	arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED, "Fresh X press can anchor after focus returns")

	_send_key(KEY_F3)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE, "Leaving Roxy clears the dormant chain")
	_send_key(KEY_F4)
	arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE, "Fighter switches discard the old hold")
	_set_controller_ability(false)
	_set_controller_ability(true)
	arena._physics_process(State.STEP_SECONDS)
	_send_key(KEY_R)
	arena._physics_process(State.STEP_SECONDS)
	_check(arena.state.roxy.chain_phase == State.Roxy.ChainPhase.FREE and arena.state.ability_count == 0,
		"Restart with X held doesn't carry the anchor into the new run")
	_set_controller_ability(false)
	_send_key(KEY_F2)
	_send_key(KEY_6)
	_check(arena.state.tape.mode == Tape.Mode.RETARGET and not arena.lab.mode_buttons[5].visible,
		"Echo retains five variants and ignores 6")

func _set_controller_ability(pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = JOY_BUTTON_X
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _send_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _send_joy_button(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = true
	root.push_input(event)
