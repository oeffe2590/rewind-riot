extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const VIEWPORT: Rect2 = Arena.FIELD
const LOOK_AHEAD := Vector2(36, 22)
const LOOK_RESPONSE: float = 0.14
const FOLLOW_RESPONSE: float = 0.18
const MAX_FOLLOW_STEP: float = 8.0

var origin: Vector2
var look_ahead: Vector2

func snap(field: Rect2, player: Vector2) -> void:
	look_ahead = Vector2.ZERO
	origin = _clamp_origin(field, player - VIEWPORT.size * 0.5)

func follow(field: Rect2, player: Vector2, travel: Vector2) -> void:
	var direction: Vector2 = (travel / 2.4).limit_length()
	look_ahead = look_ahead.lerp(direction * LOOK_AHEAD, LOOK_RESPONSE)
	var target: Vector2 = _clamp_origin(field, player + look_ahead - VIEWPORT.size * 0.5)
	var correction: Vector2 = (target - origin) * FOLLOW_RESPONSE
	origin = _clamp_origin(field, origin + correction.limit_length(MAX_FOLLOW_STEP))

func visible_world() -> Rect2:
	return Rect2(origin.round(), VIEWPORT.size)

func _clamp_origin(field: Rect2, desired: Vector2) -> Vector2:
	return desired.clamp(field.position, field.end - VIEWPORT.size)
