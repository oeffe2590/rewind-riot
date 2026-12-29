extends RefCounted

enum Mode { PENDULUM, TORNADO, SLINGSHOT, TWIN_TROUBLE, CHAIN_REACTION, CLOTHESLINE }
enum ThrowPhase { SWING, OUTBOUND, RETURNING }

enum ChainPhase { FREE, ANCHORED, REELING }

const MAX_CHAIN_LENGTH: float = 148.0
const MAX_CHAIN_ENEMIES: int = 24
const REEL_SPEED: float = 520.0

const BALL_RADIUS: float = 9.0
const BASE_LENGTH: float = 38.0
const LAUNCH_CHARGE: float = 0.25
const MAX_COMBO: int = 5
const COMBO_TICKS: int = 135
const MAX_THROW_LENGTH: float = 104.0

class Ball:
	var position: Vector2
	var previous_position: Vector2
	var angle: float
	var angular_speed: float
	var swing_speed: float
	var chain_length: float
	var contacts: Dictionary[RefCounted, bool]

var anchor_limit: float = MAX_CHAIN_LENGTH
var chain_phase: ChainPhase
var chain_caught_up: bool
var balls: Array[Ball] = []
var last_velocity: Vector2
var spin: float
var charge: float
var combo: int
var combo_until: int
var throw_phase: ThrowPhase
var throw_direction: Vector2
var throw_speed: float
var throw_length: float

func reset_chain() -> void:
	chain_phase = ChainPhase.FREE
	chain_caught_up = false

func reset(anchor: Vector2, mode: int, field: Rect2) -> void:
	reset_chain()
	last_velocity = Vector2.ZERO
	spin = 0.0
	charge = 0.0
	combo = 0
	combo_until = 0
	throw_phase = ThrowPhase.SWING
	balls.clear()
	for index: int in range(2 if mode == Mode.TWIN_TROUBLE else 1):
		var ball := Ball.new()
		ball.angle = -0.68 + index * PI
		ball.chain_length = _chain_length(mode)
		ball.position = _inside_field(anchor + Vector2.from_angle(ball.angle) * ball.chain_length, field)
		ball.previous_position = ball.position
		balls.append(ball)

func set_chain_hold(is_held: bool) -> bool:
	if is_held and chain_phase == ChainPhase.FREE:
		chain_phase = ChainPhase.ANCHORED
		balls[0].contacts.clear()
		return true
	if not is_held and chain_phase == ChainPhase.ANCHORED:
		chain_phase = ChainPhase.REELING
	return false

func constrain_chain_walk(position: Vector2) -> Vector2:
	if chain_phase == ChainPhase.ANCHORED:
		var pivot: Vector2 = balls[0].position
		return pivot + (position - pivot).limit_length(anchor_limit)
	return position

func step(anchor: Vector2, travel: Vector2, speed: float, delta: float, tick: int,
		mode: int, field: Rect2) -> void:
	var velocity: Vector2 = travel / delta
	chain_caught_up = false
	if mode == Mode.CLOTHESLINE and chain_phase != ChainPhase.FREE:
		_step_chain(balls[0], anchor, delta)
		last_velocity = velocity
		return
	var drive: float = minf(1.0, velocity.length() / speed)
	if combo > 0 and tick >= combo_until:
		combo -= 1
		combo_until = tick + COMBO_TICKS
	if mode == Mode.SLINGSHOT and throw_phase == ThrowPhase.SWING:
		charge = move_toward(charge, drive, delta * (1.45 if drive > 0.1 else 0.4))
	if mode == Mode.TORNADO or mode == Mode.TWIN_TROUBLE:
		spin = move_toward(spin, drive, delta * (1.65 if drive > 0.1 else 1.0))
	for index: int in range(balls.size()):
		var ball: Ball = balls[index]
		ball.previous_position = ball.position
		if throw_phase != ThrowPhase.SWING:
			_step_throw(ball, anchor, field, delta)
			ball.swing_speed = ball.position.distance_to(ball.previous_position) / delta
		else:
			var tangent: Vector2 = Vector2.from_angle(ball.angle + PI * 0.5)
			if mode == Mode.TORNADO or mode == Mode.TWIN_TROUBLE:
				var sign_of_spin: float = 1.0 if index == 0 else -1.0
				var target_speed: float = sign_of_spin * spin * (12.0 if mode == Mode.TORNADO else 9.0)
				ball.angular_speed = move_toward(ball.angular_speed, target_speed, delta * 36.0)
			else:
				# Acceleration tugs opposite the anchor's change in velocity. Drag lets it settle behind.
				var tug: float = -(velocity - last_velocity).dot(tangent) * 0.043
				var drag: float = -velocity.dot(tangent) * delta * 0.075
				ball.angular_speed = clampf((ball.angular_speed + tug + drag) * (1.0 - delta * 2.8), -14.0, 14.0)
			ball.angle = wrapf(ball.angle + ball.angular_speed * delta, -PI, PI)
			var arm: Vector2 = Vector2.from_angle(ball.angle)
			var strike_position: Vector2 = _inside_field(anchor + arm * ball.chain_length, field)
			ball.swing_speed = strike_position.distance_to(ball.previous_position) / delta
			ball.chain_length = move_toward(ball.chain_length, _chain_length(mode), 42.0 * delta)
			ball.position = _inside_field(anchor + arm * ball.chain_length, field)
	last_velocity = velocity

func _step_chain(ball: Ball, anchor: Vector2, delta: float) -> void:
	ball.previous_position = ball.position
	ball.swing_speed = 0.0
	if chain_phase == ChainPhase.ANCHORED:
		return
	var arm: Vector2 = ball.position - anchor
	if arm.length_squared() > 0.01:
		ball.angle = arm.angle()
	ball.position = ball.position.move_toward(anchor, REEL_SPEED * delta)
	ball.swing_speed = ball.position.distance_to(ball.previous_position) / delta
	if ball.position == anchor:
		ball.chain_length = 0.0
		ball.angular_speed = 0.0
		chain_phase = ChainPhase.FREE
		chain_caught_up = true

func action(direction: Vector2) -> bool:
	match throw_phase:
		ThrowPhase.SWING:
			if charge < LAUNCH_CHARGE:
				return false
			throw_direction = direction
			throw_speed = 530.0 + charge * 270.0
			throw_length = 65.0 + charge * (MAX_THROW_LENGTH - 65.0)
			throw_phase = ThrowPhase.OUTBOUND
			charge = 0.0
		ThrowPhase.OUTBOUND:
			throw_phase = ThrowPhase.RETURNING
		_:
			return false
	return true

func register_hit(mode: int, tick: int) -> void:
	if mode == Mode.CHAIN_REACTION:
		combo = mini(MAX_COMBO, combo + 1)
		combo_until = tick + COMBO_TICKS

func _step_throw(ball: Ball, anchor: Vector2, field: Rect2, delta: float) -> void:
	if throw_phase == ThrowPhase.OUTBOUND:
		var candidate: Vector2 = ball.position + throw_direction * throw_speed * delta
		var distance_limited: Vector2 = anchor + (candidate - anchor).limit_length(throw_length)
		ball.position = _inside_field(distance_limited, field)
		if not ball.position.is_equal_approx(candidate):
			throw_phase = ThrowPhase.RETURNING
	else:
		var arm: Vector2 = ball.position - anchor
		ball.angle = arm.angle() if arm.length_squared() > 0.01 else throw_direction.angle()
		var rest: Vector2 = _inside_field(anchor + Vector2.from_angle(ball.angle) * BASE_LENGTH, field)
		ball.position = ball.position.move_toward(rest, 430.0 * delta)
		if ball.position == rest:
			ball.angular_speed = 0.0
			throw_phase = ThrowPhase.SWING

func _chain_length(mode: int) -> float:
	match mode:
		Mode.TORNADO: return BASE_LENGTH + spin * 10.0
		Mode.TWIN_TROUBLE: return BASE_LENGTH - 4.0
		Mode.CHAIN_REACTION: return BASE_LENGTH + combo * 6.0
		_: return BASE_LENGTH

func _inside_field(position: Vector2, field: Rect2) -> Vector2:
	var bounds: Rect2 = field.grow(-BALL_RADIUS)
	return position.clamp(bounds.position, bounds.end)
