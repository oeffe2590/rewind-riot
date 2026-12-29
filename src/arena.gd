extends Node2D

const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const Fighter = State.Fighter
const Controls = preload("res://src/arena-input.gd")
const View = preload("res://src/arena-view.gd")
const Lab = preload("res://src/lab-menu.gd")
const DEFAULTS = preload("res://src/default-settings.tres")
const MODE_ACTIONS: Array[StringName] = [
	&"select_mode_a", &"select_mode_b", &"select_mode_c", &"select_mode_d", &"select_mode_e"
]

const FIGHTER_ACTIONS: Array[StringName] = [&"select_echo", &"select_knox", &"select_roxy"]

var state := State.new()
var controls := Controls.new()
var view := View.new()
var lab := Lab.new()
var settings: State.Settings = DEFAULTS.duplicate()
var mode: int = Tape.Mode.ORIGINAL
var fighter: Fighter.Kind = Fighter.Kind.ECHO
var fighter_modes: Array[int] = [Tape.Mode.ORIGINAL, 0, 0]
var pending_ability_presses: int = 0
var sim_credit: float = 0.0

func _ready() -> void:
	view.state = state
	add_child(view)
	lab.setup(settings, mode)
	add_child(lab)
	lab.mode_changed.connect(_change_mode)
	lab.fighter_changed.connect(_change_fighter)
	lab.restart_requested.connect(_restart)
	lab.resume_requested.connect(_toggle_lab)
	_restart()

func _physics_process(_delta: float) -> void:
	if lab.visible or state.is_dead:
		return
	sim_credit += state.settings.game_speed
	while sim_credit >= 1.0:
		var cursor: Vector2 = get_global_mouse_position()
		var aim: Vector2 = controls.aim(cursor - state.player_position, State.FIELD.has_point(cursor))
		state.step(controls.movement(), aim, pending_ability_presses > 0)
		pending_ability_presses = maxi(0, pending_ability_presses - 1)
		sim_credit -= 1.0

func _process(_delta: float) -> void:
	view.uses_mouse = controls.uses_mouse
	view.menu_visible = lab.visible
	view.queue_redraw()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_lab") or (lab.visible and event.is_action_pressed(&"close_lab")):
		_toggle_lab()
		get_viewport().set_input_as_handled()
		return
	for index: int in range(FIGHTER_ACTIONS.size()):
		if event.is_action_pressed(FIGHTER_ACTIONS[index]):
			_change_fighter(index as Fighter.Kind)
			get_viewport().set_input_as_handled()
			return
	if lab.visible:
		if event.is_action_pressed(&"restart") and not get_viewport().gui_get_focus_owner() is LineEdit:
			_restart()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"lab_previous_fighter"):
			_change_fighter(posmod(fighter - 1, fighter_modes.size()) as Fighter.Kind)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"lab_next_fighter"):
			_change_fighter(posmod(fighter + 1, fighter_modes.size()) as Fighter.Kind)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"lab_previous"):
			_change_mode(posmod(mode - 1, MODE_ACTIONS.size()))
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"lab_next"):
			_change_mode(posmod(mode + 1, MODE_ACTIONS.size()))
			get_viewport().set_input_as_handled()
		elif not get_viewport().gui_get_focus_owner() is LineEdit:
			_select_number(event)

func _unhandled_input(event: InputEvent) -> void:
	if lab.visible:
		return
	if event.is_action_pressed(&"restart"):
		_restart()
	elif event.is_action_pressed(&"ability"):
		pending_ability_presses = mini(2, pending_ability_presses + 1)
	else:
		_select_number(event)

func _select_number(event: InputEvent) -> void:
	for index: int in range(MODE_ACTIONS.size()):
		if event.is_action_pressed(MODE_ACTIONS[index]):
			_change_mode(index)
			get_viewport().set_input_as_handled()
			return

func _change_mode(next_mode: int) -> void:
	if mode == next_mode:
		return
	mode = next_mode
	fighter_modes[fighter] = mode
	pending_ability_presses = 0
	state.change_mode(mode)
	lab.set_mode(mode)

func _change_fighter(next_fighter: Fighter.Kind) -> void:
	if fighter == next_fighter:
		return
	fighter = next_fighter
	mode = fighter_modes[fighter]
	lab.set_fighter(fighter, mode)
	_reset_run()

func _toggle_lab() -> void:
	lab.visible = not lab.visible
	pending_ability_presses = 0
	if not lab.visible:
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if focus_owner != null:
			focus_owner.release_focus()

func _restart() -> void:
	_reset_run()
	if lab.visible:
		_toggle_lab()

func _reset_run() -> void:
	state.reset(settings.duplicate(), mode, fighter)
	pending_ability_presses = 0
	sim_credit = 0.0
	controls.uses_mouse = false
