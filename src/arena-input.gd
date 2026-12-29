extends RefCounted

var uses_mouse: bool

func movement() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")

func aim(mouse_offset: Vector2, is_cursor_in_field: bool) -> Vector2:
	var stick: Vector2 = Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
	uses_mouse = stick == Vector2.ZERO and is_cursor_in_field and Input.is_action_pressed(&"aim_mouse")
	if uses_mouse and mouse_offset.length_squared() > 9.0:
		return mouse_offset.normalized()
	return stick
