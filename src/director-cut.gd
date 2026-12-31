extends Node2D

const Audio = preload("res://src/game-audio.gd")
const State = preload("res://src/director-state.gd")
const Run = State.Run
const Fighter = State.Fighter
const Progress = State.Progress
const Profile = State.Profile
const Controls = preload("res://src/arena-input.gd")
const View = preload("res://src/director-view.gd")
const Camera = preload("res://src/director-camera.gd")
const Hud = preload("res://src/director-hud.gd")
const Menu = preload("res://src/director-front-menu.gd")
const LAB_SCENE = preload("res://arena.tscn")

@onready var game_audio: Audio = get_node("/root/GameAudio")
var state := State.new()
var progress := Progress.new()
var progression_path: String = Progress.DEFAULT_PATH
var controls := Controls.new()
var camera := Camera.new()
var stage := Control.new()
var view := View.new()
var hud := Hud.new()
var menu := Menu.new()
var lab: Node2D
var ability_pending: bool
var requires_release: bool
var has_focus: bool = true
var paused: bool
var stats_open: bool

func _ready() -> void:
	progress.load_from(progression_path)
	state.combat_effect.connect(game_audio.play_combat_effect)
	view.state = state
	view.director = state
	stage.position = Camera.VIEWPORT.position
	stage.size = Camera.VIEWPORT.size
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.add_child(view)
	hud.director = state
	hud.camera = camera
	add_child(hud)
	add_child(menu)
	menu.progress = progress
	menu.selected.connect(_select)
	menu.run_requested.connect(_start_from_menu)
	menu.lab_requested.connect(_open_lab)
	menu.audio_closed.connect(_close_audio_settings)
	menu.exit_requested.connect(_quit_game)
	get_window().focus_exited.connect(_focus_changed.bind(false))
	get_window().focus_entered.connect(_focus_changed.bind(true))
	_show_menu()

func _physics_process(_delta: float) -> void:
	if state.run.phase != Run.Phase.PLAY or paused or not has_focus:
		return
	var held: bool = Input.is_action_pressed(&"ability")
	if not held and not ability_pending:
		requires_release = false
	var player_before: Vector2 = state.player_position
	var cursor: Vector2 = view.get_local_mouse_position()
	var can_aim: bool = Camera.VIEWPORT.has_point(get_local_mouse_position()) and state.field.has_point(cursor)
	state.step(controls.movement(), controls.aim(cursor - player_before, can_aim),
		ability_pending, not requires_release and (held or ability_pending))
	camera.follow(state.field, state.player_position, state.player_position - player_before)
	_position_camera()
	ability_pending = false
	if state.run.phase != Run.Phase.PLAY:
		_interrupt_ability()
		if state.run.phase == Run.Phase.WON:
			_record_progress(Progress.Outcome.WON)
			game_audio.play_effect(Audio.Effect.WIN)
		elif state.run.phase == Run.Phase.LOST:
			_record_progress(Progress.Outcome.LOST)
			game_audio.play_effect(Audio.Effect.LOSS)
		else:
			game_audio.play_effect(Audio.Effect.CUT)
		_show_menu()

func _process(_delta: float) -> void:
	if stage.visible and not paused:
		view.queue_redraw()
		hud.queue_redraw()

func _input(event: InputEvent) -> void:
	if state.run.phase == Run.Phase.PLAY:
		if event.is_action_pressed(&"restart") or event.is_action_pressed(&"close_lab"):
			get_viewport().set_input_as_handled()
			if menu.is_audio_open:
				_close_audio_settings()
			else:
				_set_paused(not paused)
		elif not paused and has_focus and event.is_action_pressed(&"ability"):
			ability_pending = true
			requires_release = false
		return
	var back_pressed: bool = event.is_action_pressed(&"ui_cancel") or (
		event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B)
	if lab == null and back_pressed and menu.back_from_front():
		get_viewport().set_input_as_handled()
		return
	if lab != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		get_viewport().set_input_as_handled()
		_close_lab()
	elif lab == null and state.run.phase == Run.Phase.START and event.is_action_pressed(&"toggle_lab"):
		get_viewport().set_input_as_handled()
		_open_lab()

func _select(index: int) -> void:
	if stats_open:
		stats_open = false
		if paused:
			menu.show_pause(state)
		else:
			_show_menu(menu.focused_offer, true)
		return
	if index == 5 and (paused or state.run.phase in [Run.Phase.SHOP, Run.Phase.LEVEL, Run.Phase.WON, Run.Phase.LOST, Run.Phase.ABORTED]):
		stats_open = true
		menu.show_stats(state)
		return
	if paused:
		_set_paused(false)
		if index == 1:
			_record_progress(Progress.Outcome.ABORTED)
			state.run.phase = Run.Phase.ABORTED
			_show_menu()
		return
	match state.run.phase:
		Run.Phase.START:
			return
		Run.Phase.FILM:
			if state.begin_scene(index):
				_center_camera()
				game_audio.select_music(Audio.Cue.FINALE if state.wave >= 8 else Audio.Cue.COMBAT)
				game_audio.play_effect(Audio.Effect.TAPE)
				menu.hide()
				stage.show()
				hud.show()
				_interrupt_ability()
				return
		Run.Phase.LEVEL:
			var card: Run.Catalog.Card = state.run.choose_upgrade(index)
			state.apply_card(card)
			if card != null:
				game_audio.play_effect(Audio.Effect.EXPERIENCE)
		Run.Phase.SHOP:
			match index:
				3:
					if state.run.reroll(state.health < state.max_health):
						game_audio.play_effect(Audio.Effect.PURCHASE)
				4: state.run.open_films()
				_:
					var card: Run.Catalog.Card = state.run.buy(index, state.health < state.max_health)
					state.apply_card(card)
					if card != null:
						game_audio.play_effect(Audio.Effect.PURCHASE)
					_show_menu(index)
					return
		Run.Phase.WON, Run.Phase.LOST, Run.Phase.ABORTED:
			match index:
				0, Menu.FRESH_RUN_ACTION:
					var seed_value: int = state.run.seed_value
					if index == Menu.FRESH_RUN_ACTION:
						# A prior manual seed of zero is already outside the random draw.
						var previous_seed: int = seed_value
						var is_random_seed: bool = previous_seed >= 1 and previous_seed <= Menu.MAX_RUN_SEED
						seed_value = randi_range(1, Menu.MAX_RUN_SEED - int(is_random_seed))
						if is_random_seed and seed_value >= previous_seed:
							seed_value += 1
					_start_from_menu(state.character.id, seed_value, state.run.difficulty, state.run.standalone_tape)
					return
				6:
					if continue_endless():
						return
				_:
					state.run.phase = Run.Phase.START
					menu.reset_front()
	_show_menu()

func _prepare_run(fighter: Fighter.Kind, run_seed: int) -> void:
	start_character_run(State.Content.STARTING_IDS[fighter], run_seed, Run.Difficulty.Tier.ORIGINAL)

func start_character_run(id: StringName, run_seed: int, tier: Run.Difficulty.Tier) -> bool:
	if not progress.is_character_unlocked(id) or not progress.is_difficulty_unlocked(tier):
		return false
	if state.run.phase not in [Run.Phase.START, Run.Phase.WON, Run.Phase.LOST, Run.Phase.ABORTED]:
		_record_progress(Progress.Outcome.ABORTED)
	var character: State.Content.Character = State.Content.find_character(id)
	progress.newly_earned.clear()
	game_audio.reset_combat_music()
	state.prepare(character.archetype, run_seed, Profile.Kind.GRAND, tier, id, progress.unlocked_rewards())
	_center_camera()
	return true

func start_endless_tape(id: StringName, run_seed: int) -> bool:
	if not progress.is_endless_unlocked() or not start_character_run(id, run_seed, Run.Difficulty.Tier.FINAL_CUT):
		return false
	state.run.enable_standalone_tape()
	return true

func _start_from_menu(id: StringName, seed_value: int, tier: Run.Difficulty.Tier, tape: bool) -> void:
	if (start_endless_tape(id, seed_value) if tape else start_character_run(id, seed_value, tier)):
		menu.seed_text = str(seed_value)
		_show_menu()

func _quit_game(force: bool) -> void:
	if force or progress.save() == OK:
		get_tree().quit()
	else:
		_show_menu()

func continue_endless() -> bool:
	if not state.run.can_continue_endless() or _record_progress(Progress.Outcome.WON) != OK:
		return false
	if not progress.is_endless_unlocked() or not state.continue_endless():
		return false
	_show_menu()
	return true

func _record_progress(outcome: Progress.Outcome) -> Error:
	var report: Progress.Report = state.create_report(outcome)
	if report == null:
		return OK
	var previous_rewards: PackedStringArray = progress.newly_earned.duplicate()
	var result: Error = progress.record(report)
	if result == OK and progress.newly_earned != previous_rewards and not progress.newly_earned.is_empty():
		game_audio.play_effect(Audio.Effect.UNLOCK)
	return result

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		var phase: Run.Phase = state.run.phase
		if phase not in [Run.Phase.START, Run.Phase.WON, Run.Phase.LOST, Run.Phase.ABORTED]:
			_record_progress(Progress.Outcome.ABORTED)
		else:
			progress.save()

func _center_camera() -> void:
	camera.snap(state.field, state.player_position)
	_position_camera()

func _position_camera() -> void:
	view.position = -camera.visible_world().position

func _show_menu(offer_index: int = 0, return_from_stats: bool = false) -> void:
	stage.hide()
	hud.hide()
	game_audio.select_music(Audio.Cue.MENU)
	menu.show_phase(state, offer_index, return_from_stats)

func _close_audio_settings() -> void:
	game_audio.save_settings()
	if paused:
		menu.show_pause(state)
	else:
		menu.reset_front()
		_show_menu()

func _open_lab() -> void:
	menu.remember_seed()
	menu.hide()
	lab = LAB_SCENE.instantiate()
	add_child(lab)
	var exit := Button.new()
	exit.text = "F5 · Director’s Cut"
	exit.position = Vector2(482, 333)
	exit.size = Vector2(142, 23)
	exit.add_theme_font_size_override(&"font_size", 11)
	exit.pressed.connect(_close_lab)
	var overlay := CanvasLayer.new()
	overlay.layer = 5
	lab.add_child(overlay)
	overlay.add_child(exit)

func _close_lab() -> void:
	remove_child(lab)
	lab.queue_free()
	lab = null
	_show_menu()

func _set_paused(value: bool) -> void:
	stats_open = false
	paused = value
	game_audio.suspend_music(value or not has_focus)
	_interrupt_ability()
	if paused:
		menu.show_pause(state)
	else:
		menu.hide()

func _interrupt_ability() -> void:
	ability_pending = false
	requires_release = Input.is_action_pressed(&"ability")
	state.release_chain_hold()

func _focus_changed(focused: bool) -> void:
	has_focus = focused
	game_audio.suspend_music(paused or not focused)
	_interrupt_ability()
