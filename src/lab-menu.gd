extends Control

signal mode_changed(mode: int)
signal fighter_changed(fighter: Fighter.Kind)
signal restart_requested
signal resume_requested

const State = preload("res://src/arena-state.gd")
const Fighter = State.Fighter
const View = preload("res://src/arena-view.gd")

var fighter: Fighter.Kind
var fighter_buttons: Array[Button] = []
var echo_controls: Array[Control] = []
var jinx_controls: Array[Control] = []
var mode_buttons: Array[Button] = []
var help: Label

func setup(settings: State.Settings, mode: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(640, 360)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.035, 0.05, 0.82)
	shade.size = size
	add_child(shade)

	var panel := Panel.new()
	panel.position = Vector2(42, 13)
	panel.size = Vector2(556, 334)
	panel.add_theme_stylebox_override("panel", _box(View.PANEL, Color("#3d626e")))
	add_child(panel)

	var ui_theme := Theme.new()
	ui_theme.default_font_size = 12
	ui_theme.set_color("font_color", "Label", View.INK)
	ui_theme.set_color("font_color", "Button", View.INK)
	var selected_text := Color("#08221e")
	ui_theme.set_color("font_pressed_color", "Button", selected_text)
	ui_theme.set_color("font_hover_pressed_color", "Button", selected_text)
	ui_theme.set_stylebox("normal", "Button", _box(Color("#192c39"), Color("#35505d")))
	ui_theme.set_stylebox("hover", "Button", _box(Color("#244354"), View.TEAL))
	ui_theme.set_stylebox("pressed", "Button", _box(View.TEAL, View.TEAL))
	ui_theme.set_stylebox("normal", "LineEdit", _box(Color("#0b171f"), Color("#35505d")))
	theme = ui_theme

	_label("ARENA-LABOR", Vector2(62, 24), 19, View.TEAL)
	_label("PAUSIERT", Vector2(515, 30), 11, View.MUTED)
	var fighter_group := ButtonGroup.new()
	for index: int in range(Fighter.LABELS.size()):
		var button: Button = _button("F%d   %s" % [index + 2, Fighter.NAMES[index]],
			Vector2(62 + index * 111, 53), Vector2(103, 24))
		button.toggle_mode = true
		button.button_group = fighter_group
		button.pressed.connect(fighter_changed.emit.bind(index as Fighter.Kind))
		fighter_buttons.append(button)
	_label("LB / RB  Figur", Vector2(426, 50), 11, View.MUTED)
	_label("Steuerkreuz ← →  Variante", Vector2(426, 64), 11, View.MUTED)
	var group := ButtonGroup.new()
	var x: float = 62.0
	for index: int in range(5):
		var button: Button = _button("", Vector2(x, 86), Vector2(100, 23))
		button.add_theme_font_size_override("font_size", 11)
		x += 104.0
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_emit_mode.bind(index))
		mode_buttons.append(button)
	help = _label("", Vector2(62, 115), 11, View.MUTED)

	var echo_first: int = get_child_count()
	_number("Kopien", &"copy_count", settings, Vector2(69, 143))
	_number("Abstand (s)", &"delay_seconds", settings, Vector2(69, 168))
	for index: int in range(echo_first, get_child_count()):
		echo_controls.append(get_child(index) as Control)
	var jinx_first: int = get_child_count()
	_number("Raubradius", &"jinx_steal_radius", settings, Vector2(69, 143))
	for index: int in range(jinx_first, get_child_count()):
		jinx_controls.append(get_child(index) as Control)
	_number("Lauftempo", &"player_speed", settings, Vector2(69, 193))
	_number("Schüsse / s", &"shots_per_second", settings, Vector2(69, 218))
	_number("Schaden", &"damage", settings, Vector2(69, 243))
	_number("Basis-LP", &"max_health", settings, Vector2(69, 268))
	_number("Projektiltempo", &"projectile_speed", settings, Vector2(328, 143))
	_number("Gegnerdichte ×", &"enemy_density", settings, Vector2(328, 168))
	_number("Spawns / s", &"spawns_per_second", settings, Vector2(328, 193))
	_number("Startwelle", &"start_wave", settings, Vector2(328, 218))
	_number("Spieltempo ×", &"game_speed", settings, Vector2(328, 243))
	_number("Seed", &"seed_value", settings, Vector2(328, 268))
	_label("Figurenwechsel startet neu. Parameter gelten ab Neustart.", Vector2(69, 295), 11, View.MUTED)
	_button("Neu starten", Vector2(69, 313), Vector2(123, 24)).pressed.connect(restart_requested.emit)
	_button("Fortsetzen · F1", Vector2(423, 313), Vector2(147, 24)).pressed.connect(resume_requested.emit)

	set_fighter(Fighter.Kind.ECHO, mode)

func set_fighter(next_fighter: Fighter.Kind, mode: int) -> void:
	fighter = next_fighter
	fighter_buttons[fighter].set_pressed_no_signal(true)
	for control: Control in echo_controls:
		control.visible = fighter == Fighter.Kind.ECHO
	for control: Control in jinx_controls:
		control.visible = fighter == Fighter.Kind.JINX
	for index: int in range(mode_buttons.size()):
		mode_buttons[index].text = Fighter.label(fighter, index)
	set_mode(mode)

func set_mode(mode: int) -> void:
	mode_buttons[mode].set_pressed_no_signal(true)
	help.text = Fighter.hint(fighter, mode)

func _emit_mode(mode: int) -> void:
	set_mode(mode)
	mode_changed.emit(mode)

func _number(caption: String, property: StringName, settings: State.Settings,
		position: Vector2) -> void:
	_label(caption, position + Vector2(0, 2), 12, View.INK)
	var field := SpinBox.new()
	field.position = position + Vector2(112, 0)
	field.size = Vector2(129, 22)
	for entry: Dictionary in settings.get_property_list():
		if entry.name == property:
			var bounds: PackedStringArray = String(entry.hint_string).split(",")
			field.min_value = bounds[0].to_float()
			field.max_value = bounds[1].to_float()
			field.step = bounds[2].to_float() if bounds.size() > 2 else 1.0
			break
	var initial: Variant = settings.get(property)
	field.value = float(initial)
	field.value_changed.connect(_save_value.bind(settings, property, typeof(initial) == TYPE_INT))
	add_child(field)

func _save_value(value: float, settings: State.Settings, property: StringName, is_integer: bool) -> void:
	if is_integer:
		settings.set(property, roundi(value))
	else:
		settings.set(property, value)

func _button(caption: String, position: Vector2, dimensions: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = position
	button.custom_minimum_size = dimensions
	add_child(button)
	return button

func _label(caption: String, position: Vector2, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.position = position
	label.text = caption
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label

func _box(fill: Color, outline: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_border_width_all(1)
	box.content_margin_left = 4
	box.content_margin_right = 4
	return box
