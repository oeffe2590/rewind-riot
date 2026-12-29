extends RefCounted

const SPEED_FACTOR: float = 0.90
const RAM_CHARGE: float = 0.32
const DOMINO_CHARGE: float = 0.29

var velocity: Vector2
var charge: float
var counter_hits: int
var dash_ticks: int
var dash_start_tick: int
var dash_direction: Vector2
var attack_force: int
var recovery_ticks: int

func reset() -> void:
	velocity = Vector2.ZERO
	charge = 0.0
	counter_hits = 0
	dash_ticks = 0
	dash_start_tick = -1
	attack_force = 0
	dash_direction = Vector2.ZERO
	recovery_ticks = 0

func move(input: Vector2, speed: float, delta: float) -> Vector2:
	recovery_ticks = maxi(0, recovery_ticks - 1)
	if dash_ticks > 0:
		dash_ticks -= 1
		return dash_direction * maxf(340.0, speed * 2.8) * delta
	var target: Vector2 = input.limit_length() * speed
	velocity = velocity.move_toward(target, (360.0 if input != Vector2.ZERO else 540.0) * delta)
	return velocity * delta

func charge_travel(distance: float, speed: float, delta: float) -> void:
	var ratio: float = minf(1.0, distance / (speed * delta))
	charge = clampf(charge + (ratio * 1.20 if ratio >= 0.29 else -0.22) * delta, 0.0, 1.0)

func can_ram(threshold: float, travel: Vector2, full_step: float) -> bool:
	return charge >= threshold and recovery_ticks == 0 and travel.length() >= full_step * 0.49
