extends RefCounted

const Difficulty = preload("res://src/run-difficulty.gd")
const Arena = preload("res://src/arena-state.gd")
const ANNOUNCEMENT_TICKS: int = 72
const BULL_TRAVEL_TICKS: int = 24
const SWEEP_LANES: Array[int] = [-2, -1, 0, 1, 2]
const VETERAN_LANES: Array[int] = [-3, -2, -1, 0, 1, 2, 3]
const SWEEP_LANE_ANGLE: float = 0.24

enum Style { BULL, SWEEPER }

class Arrival:
	var wave: int
	var tick: int
	var style: Style
	var gate: int
	var is_finale: bool

var schedule: Array[Arrival] = []
var current: Arrival
var enemy: Arena.Enemy
var maximum_health: int
var strike_tick: int
var winding_up: bool
var strike_direction: Vector2
var gate_position: Vector2
var difficulty: Difficulty.Tier

func prepare(seed_value: int, tier: Difficulty.Tier = Difficulty.Tier.ORIGINAL) -> void:
	difficulty = tier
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
	if difficulty == Difficulty.Tier.FINAL_CUT:
		var finale: Arrival = schedule.back()
		finale.is_finale = true
		finale.wave = Difficulty.CAMPAIGN_WAVES
		finale.tick = 300
	reset_scene()

func schedule_endless(run_seed: int, wave: int) -> void:
	schedule.clear()
	if wave % 2 == 0:
		var arrival := Arrival.new()
		arrival.wave = wave
		arrival.tick = 420 + posmod(run_seed + wave * 67, 270)
		arrival.gate = posmod(run_seed + wave, 4)
		arrival.style = Style.BULL if wave % 4 == 0 else Style.SWEEPER
		schedule.append(arrival)

func has_defeated_finale() -> bool:
	return current != null and current.is_finale and enemy != null and enemy.health <= 0

func sweep_lanes() -> Array[int]:
	return VETERAN_LANES if difficulty >= Difficulty.Tier.TRILOGY else SWEEP_LANES

func current_bull_speed(wave: int) -> float:
	return bull_speed(wave) * (1.0 + Difficulty.SPEED_PERCENT[difficulty] / 100.0) + elite_speed_bonus()

func current_sweep_velocity(direction: Vector2, lane: int, wave: int) -> Vector2:
	return sweep_velocity(direction, lane, wave) + direction.rotated(lane * SWEEP_LANE_ANGLE) * elite_speed_bonus()

func elite_speed_bonus() -> float:
	return 22.0 if difficulty >= Difficulty.Tier.TRILOGY else 0.0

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
				arena.combat_effect.emit(&"elite")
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
	maximum_health = roundi(maximum_health * (1.0 + Difficulty.HEALTH_PERCENT[difficulty] / 100.0))
	if difficulty >= Difficulty.Tier.TRILOGY:
		maximum_health += 2
	if current.is_finale:
		maximum_health += 6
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
			enemy.position += strike_direction * current_bull_speed(arena.wave) * Arena.STEP_SECONDS
			return
	else:
		for lane: int in sweep_lanes():
			arena.add_projectile(enemy.position, current_sweep_velocity(strike_direction, lane, arena.wave), Arena.Faction.HOSTILE, 1)
		arena._show_effect(30.0, enemy.position)
	if current.is_finale:
		current.style = Style.BULL if current.style == Style.SWEEPER else Style.SWEEPER
	winding_up = false
	strike_tick = arena.tick + (97 if distance_squared < 120.0 * 120.0 else 128) - 5 * mini(arena.wave - 2, 5)

static func bull_speed(wave: int) -> float:
	return 199.0 + 5.0 * mini(wave - 2, 12)

static func sweep_velocity(direction: Vector2, lane: int, wave: int) -> Vector2:
	return direction.rotated(lane * SWEEP_LANE_ANGLE) * (146.0 + 7.0 * mini(wave - 2, 5))

func capture(arena: Arena) -> void:
	winding_up = false
	strike_tick = arena.tick + 105

func title() -> String:
	if current.is_finale:
		return "FINAL CUT"
	var title_text: String = "BULLDOZER" if current.style == Style.BULL else "SWEEPER"
	return title_text + " II" if difficulty >= Difficulty.Tier.TRILOGY else title_text

func _gate(arena: Arena, preferred: int) -> Vector2:
	var first: Vector2 = arena.field.position + Vector2(54, 13)
	var last: Vector2 = arena.field.end - Vector2(54, 16)
	var gates: Array[Vector2] = [first, Vector2(last.x, first.y), last, Vector2(first.x, last.y)]
	var gate: Vector2 = gates[preferred]
	if arena.player_position.distance_to(gate) < 115.0:
		gate = gates[(preferred + 2) % gates.size()]
	return gate
