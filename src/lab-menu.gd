extends Control

signal mode_changed(mode: Tape.Mode)
signal restart_requested
signal resume_requested

const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const View = preload("res://src/arena-view.gd")

var mode_buttons: Array[Button] = []
var help: Label

func setup(settings: State.Settings, mode: Tape.Mode) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(640, 360)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.035, 0.05, 0.82)
	shade.size = size
	add_child(shade)

	var panel := Panel.new()
	panel.position = Vector2(50, 23)
	panel.size = Vector2(540, 314)
	panel.add_theme_stylebox_override("panel", _box(View.PANEL, Color("#3d626e")))
	add_child(panel)

	var ui_theme := Theme.new()
	ui_theme.default_font_size = 12
	ui_theme.set_color("font_color", "Label", View.INK)
	ui_theme.set_color("font_color", "Button", View.INK)
	ui_theme.set_color("font_pressed_color", "Button", Color("#08221e"))
	ui_theme.set_stylebox("normal", "Button", _box(Color("#192c39"), Color("#35505d")))
	ui_theme.set_stylebox("hover", "Button", _box(Color("#244354"), View.TEAL))
	ui_theme.set_stylebox("pressed", "Button", _box(View.TEAL, View.TEAL))
	ui_theme.set_stylebox("normal", "LineEdit", _box(Color("#0b171f"), Color("#35505d")))
	theme = ui_theme

	_label("ECHO-LABOR", Vector2(69, 33), 19, View.TEAL)
	_label("Pausiert  ·  Steuerkreuz ← →", Vector2(422, 39), 11, View.MUTED)
	var group := ButtonGroup.new()
	var x: float = 69.0
	var widths: Array[float] = [84.0, 100.0, 96.0, 96.0, 108.0]
	for index: int in range(View.MODE_LABELS.size()):
		var button: Button = _button(View.MODE_LABELS[index], Vector2(x, 63), Vector2(widths[index], 23))
		button.add_theme_font_size_override("font_size", 11)
		x += widths[index] + 4.0
		button.toggle_mode = true
		button.button_group = group
		button.pressed.connect(_emit_mode.bind(index as Tape.Mode))
		mode_buttons.append(button)
	help = _label("", Vector2(69, 92), 11, View.MUTED)
	set_mode(mode)

	_number("Kopien", &"copy_count", settings, Vector2(69, 118))
	_number("Abstand (s)", &"delay_seconds", settings, Vector2(69, 143))
	_number("Lauftempo", &"player_speed", settings, Vector2(69, 168))
	_number("Schüsse / s", &"shots_per_second", settings, Vector2(69, 193))
	_number("Schaden", &"damage", settings, Vector2(69, 218))
	_number("Start-LP", &"max_health", settings, Vector2(69, 243))
	_number("Projektiltempo", &"projectile_speed", settings, Vector2(328, 118))
	_number("Gegnerdichte ×", &"enemy_density", settings, Vector2(328, 143))
	_number("Spawns / s", &"spawns_per_second", settings, Vector2(328, 168))
	_number("Startwelle", &"start_wave", settings, Vector2(328, 193))
	_number("Spieltempo ×", &"game_speed", settings, Vector2(328, 218))
	_number("Seed", &"seed_value", settings, Vector2(328, 243))
	_label("Parameter gelten ab Neustart. A–E wechseln sofort.", Vector2(69, 274), 11, View.MUTED)
	_button("Neu starten", Vector2(69, 296), Vector2(123, 24)).pressed.connect(restart_requested.emit)
	_button("Fortsetzen · F1", Vector2(423, 296), Vector2(147, 24)).pressed.connect(resume_requested.emit)

func set_mode(mode: Tape.Mode) -> void:
	mode_buttons[mode].set_pressed_no_signal(true)
	help.text = View.MODE_HINTS[mode]

func _emit_mode(mode: Tape.Mode) -> void:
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
