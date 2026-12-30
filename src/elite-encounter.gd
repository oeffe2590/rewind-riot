extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const ANNOUNCEMENT_TICKS: int = 72
const BULL_TRAVEL_TICKS: int = 24
const SWEEP_LANES: Array[int] = [-2, -1, 0, 1, 2]
const SWEEP_LANE_ANGLE: float = 0.24

enum Style { BULL, SWEEPER }

class Arrival:
	var wave: int
	var tick: int
	var style: Style
	var gate: int

var schedule: Array[Arrival] = []
var current: Arrival
var enemy: Arena.Enemy
var maximum_health: int
var strike_tick: int
var winding_up: bool
var strike_direction: Vector2
var gate_position: Vector2

func prepare(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 4817
	schedule.clear()
	var early: int = rng.randi_range(2, 3)
	var middle: int = rng.randi_range(5, 6)
	var late: int = rng.randi_range(8, 10)
	var style: Style = rng.randi_range(0, 1) as Style
	for wave: int in [early, middle, late]:
		var arrival := Arrival.new()
		arrival.wave = wave
		arrival.tick = rng.randi_range(430, 975)
		arrival.style = style
		arrival.gate = rng.randi_range(0, 3)
		schedule.append(arrival)
		style = Style.BULL if style == Style.SWEEPER else Style.SWEEPER
	reset_scene()

func reset_scene() -> void:
	enemy = null
	current = null
	strike_tick = 0
	winding_up = false

func update(arena: Arena, wave_tick: int) -> void:
	if current == null:
		for arrival: Arrival in schedule:
			if arrival.wave == arena.wave and wave_tick >= arrival.tick - ANNOUNCEMENT_TICKS:
				current = arrival
				gate_position = _gate(arena, arrival.gate)
				break
	if enemy != null:
		if enemy.is_captured:
			capture(arena)
		return
	if current == null or wave_tick < current.tick:
		return
	arena.add_enemy(gate_position, false)
	enemy = arena.enemies.back()
	enemy.pattern = Arena.EnemyPattern.ELITE
	maximum_health = (9 if arena.fighter == Arena.Fighter.Kind.ECHO else 6) + mini(arena.wave - 2, 6)
	enemy.health = maximum_health
	strike_tick = arena.tick + 105

func move(arena: Arena, direction: Vector2, distance_squared: float, speed: float) -> void:
	if enemy == null or enemy.health <= 0:
		return
	var tell: int = 37 if current.style == Style.BULL else 44
	var until_strike: int = strike_tick - arena.tick
	if not winding_up:
		if until_strike > tell:
			enemy.position += direction * speed * (0.83 if current.style == Style.BULL else 0.68) * Arena.STEP_SECONDS
			return
		winding_up = true
		strike_tick = arena.tick + tell
		strike_direction = direction if direction != Vector2.ZERO else Vector2.RIGHT
		return
	if until_strike > 0:
		return
	if current.style == Style.BULL:
		if until_strike > -BULL_TRAVEL_TICKS:
			enemy.position += strike_direction * bull_speed(arena.wave) * Arena.STEP_SECONDS
			return
	else:
		for lane: int in SWEEP_LANES:
			arena.add_projectile(enemy.position, sweep_velocity(strike_direction, lane, arena.wave), Arena.Faction.HOSTILE, 1)
		arena._show_effect(30.0, enemy.position)
	winding_up = false
	strike_tick = arena.tick + (97 if distance_squared < 120.0 * 120.0 else 128) - 5 * mini(arena.wave - 2, 5)

static func bull_speed(wave: int) -> float:
	return 199.0 + 5.0 * (wave - 2)

static func sweep_velocity(direction: Vector2, lane: int, wave: int) -> Vector2:
	return direction.rotated(lane * SWEEP_LANE_ANGLE) * (146.0 + 7.0 * mini(wave - 2, 5))

func capture(arena: Arena) -> void:
	winding_up = false
	strike_tick = arena.tick + 105

func title() -> String:
	return "BULLDOZER" if current.style == Style.BULL else "SWEEPER"

func _gate(arena: Arena, preferred: int) -> Vector2:
	var first: Vector2 = arena.field.position + Vector2(54, 13)
	var last: Vector2 = arena.field.end - Vector2(54, 16)
	var gates: Array[Vector2] = [first, Vector2(last.x, first.y), last, Vector2(first.x, last.y)]
	var gate: Vector2 = gates[preferred]
	if arena.player_position.distance_to(gate) < 115.0:
		gate = gates[(preferred + 2) % gates.size()]
	return gate
