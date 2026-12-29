extends RefCounted

enum PilePhase { FREE, PUSHING, ROLLING }

const PILE_UP: int = 5
const PILE_CHARGE: float = 0.26
const MAX_PILE_ENEMIES: int = 24
const PILE_OFFSET: float = 34.0
const PILE_COAST_TICKS: int = 55
const PILE_START_SPEED_FACTOR: float = 0.66
const PILE_END_SPEED_FACTOR: float = 0.41
const PILE_REDIRECT_TICKS: int = 14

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

var pile_phase: PilePhase
var pile_position: Vector2
var pile_direction: Vector2
var pile_roll_age: int
var redirect_after: int

func pile_radius(count: int) -> float:
	return 22.0 + minf(count, MAX_PILE_ENEMIES) * 0.65

func reset() -> void:
	pile_phase = PilePhase.FREE
	pile_position = Vector2.ZERO
	pile_direction = Vector2.ZERO
	pile_roll_age = 0
	redirect_after = 0
	velocity = Vector2.ZERO
	charge = 0.0
	counter_hits = 0
	dash_ticks = 0
	dash_start_tick = -1
	attack_force = 0
	dash_direction = Vector2.ZERO
	recovery_ticks = 0

func move(input: Vector2, speed: float, delta: float, is_pile_up: bool = false) -> Vector2:
	recovery_ticks = maxi(0, recovery_ticks - 1)
	if dash_ticks > 0:
		dash_ticks -= 1
		return dash_direction * maxf(340.0, speed * 2.8) * delta
	var target: Vector2 = input.limit_length() * speed
	var acceleration: float = 510.0 if is_pile_up else 360.0
	velocity = velocity.move_toward(target, (acceleration if input != Vector2.ZERO else 540.0) * delta)
	return velocity * delta

func charge_travel(distance: float, speed: float, delta: float) -> void:
	var ratio: float = minf(1.0, distance / (speed * delta))
	charge = clampf(charge + (ratio * 1.20 if ratio >= 0.29 else -0.22) * delta, 0.0, 1.0)

func can_ram(threshold: float, travel: Vector2, full_step: float) -> bool:
	return charge >= threshold and recovery_ticks == 0 and travel.length() >= full_step * 0.49
