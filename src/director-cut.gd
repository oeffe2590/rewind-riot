extends Node2D

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Fighter = State.Fighter
const Profile = State.Profile
const Controls = preload("res://src/arena-input.gd")
const View = preload("res://src/director-view.gd")
const Menu = preload("res://src/director-menu.gd")
const LAB_SCENE = preload("res://arena.tscn")

var state := State.new()
var controls := Controls.new()
var view := View.new()
var menu := Menu.new()
var lab: Node2D
var ability_pending: bool
var requires_release: bool
var has_focus: bool = true
var paused: bool
var stats_open: bool

func _ready() -> void:
	view.state = state
	view.director = state
	add_child(view)
	view.hide()
	add_child(menu)
	menu.selected.connect(_select)
	get_window().focus_exited.connect(_focus_changed.bind(false))
	get_window().focus_entered.connect(_focus_changed.bind(true))
	_show_menu()

func _physics_process(_delta: float) -> void:
	if state.run.phase != Run.Phase.PLAY or paused or not has_focus:
		return
	var held: bool = Input.is_action_pressed(&"ability")
	if not held and not ability_pending:
		requires_release = false
	var cursor: Vector2 = view.world_transform().affine_inverse() * view.get_local_mouse_position()
	state.step(controls.movement(), controls.aim(cursor - state.player_position, state.field.has_point(cursor)),
		ability_pending, not requires_release and (held or ability_pending))
	ability_pending = false
	if state.run.phase != Run.Phase.PLAY:
		_interrupt_ability()
		_show_menu()

func _process(_delta: float) -> void:
	if view.visible:
		view.queue_redraw()

func _input(event: InputEvent) -> void:
	if state.run.phase == Run.Phase.PLAY:
		if event.is_action_pressed(&"restart") or event.is_action_pressed(&"close_lab"):
			get_viewport().set_input_as_handled()
			_set_paused(not paused)
		elif not paused and has_focus and event.is_action_pressed(&"ability"):
			ability_pending = true
			requires_release = false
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
			_show_menu()
		return
	if index == 5 and (paused or state.run.phase in [Run.Phase.SHOP, Run.Phase.WON, Run.Phase.LOST]):
		stats_open = true
		menu.show_stats(state)
		return
	if paused:
		_set_paused(false)
		if index == 1:
			state.run.phase = Run.Phase.START
			_show_menu()
		return
	match state.run.phase:
		Run.Phase.START:
			if index == 3:
				_open_lab()
				return
			var run_seed: int = menu.get_run_seed()
			if run_seed < 0:
				return
			menu.seed_text = str(run_seed)
			state.prepare(index as Fighter.Kind, run_seed, menu.selected_profile)
		Run.Phase.FILM:
			if state.begin_scene(index):
				menu.hide()
				view.show()
				_interrupt_ability()
				return
		Run.Phase.LEVEL:
			state.apply_card(state.run.choose_upgrade(index))
		Run.Phase.SHOP:
			match index:
				3: state.run.reroll(state.health < state.max_health)
				4: state.run.open_films()
				_: state.apply_card(state.run.buy(index, state.health < state.max_health))
		Run.Phase.WON, Run.Phase.LOST:
			if index == 0:
				state.prepare(state.fighter, state.run.seed_value, state.profile)
			else:
				state.run.phase = Run.Phase.START
	_show_menu()

func _show_menu() -> void:
	view.visible = state.run.phase != Run.Phase.START
	menu.show_phase(state)

func _open_lab() -> void:
	menu.seed_text = menu.seed_field.text
	menu.hide()
	view.hide()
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
	_interrupt_ability()
