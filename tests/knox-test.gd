extends SceneTree

const State = preload("res://src/arena-state.gd")
const KIND: State.Fighter.Kind = State.Fighter.Kind.KNOX

var failures: int
var checks: int

func _initialize() -> void:
	_test_ram()
	_test_dash()
	_test_dash_wall()
	_test_domino()
	_test_stop()
	_test_counter()
	_test_counter_protection()
	_test_empty_pulses()
	_test_group_breakthrough()
	_test_pile_up()
	_test_pile_up_at_lower_speeds()
	_test_retreating_shooters()
	_test_shot_free()
	_test_start_waves()
	print("Knox: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _fresh(variant: int) -> State:
	var state := State.new()
	state.reset(State.Settings.new(), variant, KIND)
	state.spawns_enabled = false
	return state

func _run_up(state: State) -> void:
	for index: int in range(52):
		state.step(Vector2.RIGHT, Vector2.UP)

func _add_target(state: State, offset: Vector2, health: int = 1) -> State.Enemy:
	state.add_enemy(state.player_position + offset, false)
	var enemy: State.Enemy = state.enemies.back()
	enemy.health = health
	return enemy

func _test_ram() -> void:
	var state: State = _fresh(0)
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(state.knox.velocity.length() < 15.0, "Knox accelerates gradually")
	_run_up(state)
	_check(state.knox.charge >= State.Knox.RAM_CHARGE, "Travel charges the ram")
	var target: State.Enemy = _add_target(state, Vector2(16, 0), 7)
	var health: int = state.health
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(target.health < 7 and target.knockback.x > 0.0, "Running into a target damages and pushes it")
	state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(state.health == health and state.shield_ticks > 0, "A successful ram protects against contact and shots")
	state.change_mode(1)
	_check(state.knox.charge == 0.0 and target.knockback == Vector2.ZERO and state.shield_ticks == 0,
		"Variant switch removes charge, protection and enemy impulse")
	state.player_position.x = State.FIELD.end.x - 9.0
	_run_up(state)
	_check(state.knox.charge == 0.0, "Pushing against the wall cannot charge the ram")
	for variant: int in [0, 2]:
		state = _fresh(variant)
		state.settings.player_speed = 40.0
		_run_up(state)
		_add_target(state, Vector2(16, 0))
		state.step(Vector2.RIGHT, Vector2.UP)
		_check(state.ability_count == 1, "Contact ability works with the minimum laboratory speed")

func _test_dash() -> void:
	var state: State = _fresh(1)
	var target: State.Enemy = _add_target(state, Vector2(0, -23), 12)
	for index: int in range(13):
		state.step(Vector2.RIGHT, Vector2.UP, index == 0)
	_check(state.knox.dash_direction == Vector2.UP and target.health == 9,
		"Empty dash uses manual aim and strikes a surviving enemy only once")
	_check(state.knox.charge == 0.0 and state.ability_count == 1, "The dash consumes the stored movement")

func _test_dash_wall() -> void:
	var state: State = _fresh(1)
	state.player_position.x = State.FIELD.end.x - 10.0
	var behind: State.Enemy = _add_target(state, Vector2(-13, 0), 9)
	var start: Vector2 = state.player_position
	state.step(Vector2.RIGHT, Vector2.ZERO, true)
	_check(state.knox.dash_ticks == 0 and state.player_position.x > start.x,
		"Dash ends as soon as the attempted step hits the wall")
	state.step(Vector2.UP, Vector2.ZERO)
	_check(state.player_position.y < start.y and behind.health == 9,
		"Steering works immediately and no dash damage reaches enemies behind Knox")
	state = _fresh(1)
	state.player_position.x = State.FIELD.end.x - 9.0
	behind = _add_target(state, Vector2(-13, 0), 9)
	state.step(Vector2.RIGHT, Vector2.ZERO, true)
	_check(state.knox.dash_ticks == 0 and state.ability_hits == 0 and behind.health == 9,
		"A dash with zero travel cannot hit")

func _test_domino() -> void:
	var state: State = _fresh(2)
	_run_up(state)
	_add_target(state, Vector2(16, 0))
	var other: State.Enemy = _add_target(state, Vector2(42, 11), 6)
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(state.flying_enemies.size() == 1, "Domino launches the first enemy")
	for index: int in range(8):
		state.step(Vector2.ZERO, Vector2.UP)
	_check(state.kills == 1 and other.health == 2 and other.knockback.x > 0.0,
		"The launched enemy crosses the grid and damages another enemy")

	state = _fresh(2)
	state.player_position.x = State.FIELD.end.x - 100
	for index: int in range(38):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	state.add_enemy(state.player_position + Vector2(16, 0), true)
	var wall_target: State.Enemy = state.enemies.back()
	wall_target.health = 8
	wall_target.shot_tick = state.tick + 1
	for index: int in range(15):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.kills == 1 and state.ability_hits == 2, "Domino crushes a flying enemy against the wall")
	_check(state.projectiles.is_empty(), "A ranged enemy cannot shoot in flight or on wall impact")

func _test_stop() -> void:
	var state: State = _fresh(3)
	_run_up(state)
	var start: Vector2 = state.player_position
	_add_target(state, Vector2(0, 25))
	_add_target(state, Vector2(-32, 0))
	var outside: State.Enemy = _add_target(state, Vector2(0, 86))
	state.step(Vector2.RIGHT, Vector2.UP, true)
	_check(state.player_position == start and state.knox.velocity == Vector2.ZERO,
		"Hard Brake halts even while movement is held")
	_check(state.kills == 2 and outside.health == 1 and state.shield_ticks > 0,
		"The pulse hits around Knox within its radius")

func _test_counter() -> void:
	var state: State = _fresh(4)
	_add_target(state, Vector2(12, 0), 3)
	state.step(Vector2.ZERO, Vector2.UP)
	state.step(Vector2.ZERO, Vector2.UP)
	_check(state.knox.counter_hits == 1 and state.health == state.max_health - 1,
		"Only received damage stores a counter charge")
	state.step(Vector2.ZERO, Vector2.UP, true)
	_check(state.kills == 1 and state.knox.counter_hits == 0 and state.shield_ticks > 0,
		"Counter answers a contact and spends the charge")
	state.reset(state.settings, 4, KIND)
	_check(state.knox.counter_hits == 0 and state.health == state.max_health and state.ability_count == 0,
		"Restart clears counter state and restores health")

func _test_counter_protection() -> void:
	var state: State = _fresh(4)
	_add_target(state, Vector2(30, 0))
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	var base_protection: int = state.shield_ticks
	_check(base_protection > 0 and base_protection < state.knox.recovery_ticks,
		"The empty counter leaves a gap after protection ends")
	for index: int in range(base_protection):
		state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
		state.step(Vector2.ZERO, Vector2.ZERO, true)
	_check(state.health == state.max_health - 1 and state.ability_count == 1,
		"Repeated action input cannot maintain protection against shots")
	state = _fresh(4)
	_run_up(state)
	_add_target(state, Vector2(30, 0))
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	_check(state.shield_ticks > base_protection, "An approach makes a counter more protective")

func _test_empty_pulses() -> void:
	for variant: int in [3, 4]:
		var state: State = _fresh(variant)
		_add_target(state, Vector2(32, 0), 2)
		state.step(Vector2.RIGHT, Vector2.ZERO, true)
		_check(state.kills == 1 and state.health == state.max_health,
			"Variant %d attacks without charge or received damage" % variant)

func _test_group_breakthrough() -> void:
	var state: State = _fresh(1)
	_run_up(state)
	for index: int in range(20):
		_add_target(state, Vector2(22 + floori(index / 4.0) * 19, (index % 4 - 1.5) * 8))
	for index: int in range(26):
		state.step(Vector2.RIGHT, Vector2.ZERO, index == 0)
	_check(state.kills == 20 and state.health == state.max_health and state.ability_count == 1,
		"One charged breakthrough clears 20 opponents without losing health")
	print("Knox B group: %d/20 defeated, %d/%d HP" % [state.kills, state.health, state.max_health])

func _test_pile_up() -> void:
	var state: State = _fresh(State.Knox.PILE_UP)
	for index: int in range(65):
		state.step(Vector2.LEFT, Vector2.ZERO)
	_place_pile_group(state)
	for index: int in range(100):
		state.step(Vector2.RIGHT, Vector2.ZERO)
		if state.pile_enemies.size() == 20:
			break
	_check(state.pile_enemies.size() == 20 and state.knox.pile_phase == State.Knox.PilePhase.PUSHING,
		"Frontal run gathers the group ahead of Knox")
	_check(state.kills == 0 and state.health == state.max_health, "Captured enemies deal and take no contact damage")
	for index: int in range(8):
		state.step(Vector2(1, -1).normalized(), Vector2.ZERO)
	_check(state.knox.pile_phase == State.Knox.PilePhase.PUSHING, "First diagonal of a gradual hook keeps pushing")
	var launch_position: Vector2 = state.knox.pile_position
	for index: int in range(24):
		state.step(Vector2.UP, Vector2.ZERO)
	_check(state.knox.pile_phase == State.Knox.PilePhase.ROLLING and state.knox.pile_direction == Vector2.RIGHT
		and state.knox.pile_position.x > launch_position.x and is_equal_approx(state.knox.pile_position.y, launch_position.y),
		"Gradual hook releases along the old heading")
	var reinforcement: State.Enemy = _add_target(state, state.knox.pile_position - state.player_position + Vector2(38, 0), 9)
	reinforcement.is_ranged = true
	for index: int in range(64):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.pile_enemies.size() == 21 and reinforcement.is_captured, "Rolling pile sweeps in a fresh shooter")
	reinforcement.shot_tick = state.tick
	var projectile_count: int = state.projectiles.size()
	for index: int in range(28):
		state.step(Vector2.DOWN, Vector2.ZERO)
	_check(state.ability_count == 2 and state.knox.pile_direction.dot(Vector2.DOWN) > 0.9,
		"Knox runs to the far flank and redirects the pile")
	_check(state.projectiles.size() == projectile_count, "A captured shooter cannot fire")
	for index: int in range(24):
		state.step(Vector2.LEFT, Vector2.ZERO)
	for index: int in range(52):
		state.step(Vector2.DOWN, Vector2.ZERO)
	for index: int in range(50):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.ability_count == 3 and state.knox.pile_direction.dot(Vector2.RIGHT) > 0.9,
		"Knox can reach the new flank to redirect the same pile again")
	for index: int in range(280):
		if state.knox.pile_phase == State.Knox.PilePhase.FREE:
			break
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.kills == 21 and state.ability_hits == 21 and state.pile_enemies.is_empty()
		and state.effect_origin.x >= State.FIELD.end.x - 39.0 and state.health == state.max_health,
		"Right wall defeats the full pile once and shows the impact")
	print("Knox F group: %d defeated, %d redirects, %d/%d HP" %
		[state.kills, state.ability_count - 1, state.health, state.max_health])

func _place_pile_group(state: State) -> void:
	for index: int in range(20):
		state.add_enemy(State.FIELD.get_center() + Vector2(2 + floori(index / 4.0) * 13, (index % 4 - 1.5) * 8), false)

func _test_pile_up_at_lower_speeds() -> void:
	for speed: float in [40.0, 60.0, 84.0]:
		var settings := State.Settings.new()
		settings.player_speed = speed
		var state := State.new()
		state.reset(settings, State.Knox.PILE_UP, KIND)
		state.spawns_enabled = false
		for index: int in range(260):
			state.step(Vector2.LEFT, Vector2.ZERO)
			if state.player_position.x <= 217.0:
				break
		_place_pile_group(state)
		for index: int in range(130):
			state.step(Vector2.RIGHT, Vector2.ZERO)
			if state.pile_enemies.size() == 20:
				break
		for index: int in range(8):
			state.step(Vector2(1, -1).normalized(), Vector2.ZERO)
		for index: int in range(135):
			state.step(Vector2.UP, Vector2.ZERO)
			if state.player_position.y < state.knox.pile_position.y - 42.0:
				break
		for index: int in range(540):
			state.step(Vector2.RIGHT, Vector2.ZERO)
			if state.player_position.x >= state.knox.pile_position.x - 4.0:
				break
		for index: int in range(175):
			state.step(Vector2.DOWN, Vector2.ZERO)
			if state.ability_count >= 2:
				break
		var turned: bool = state.ability_count == 2 and state.knox.pile_direction.dot(Vector2.DOWN) > 0.65
		for index: int in range(1200):
			if state.knox.pile_phase == State.Knox.PilePhase.FREE:
				break
			state.step(Vector2.ZERO, Vector2.ZERO)
		_check(turned and state.kills == 20 and state.health == state.max_health,
			"At lab speed %.0f, Knox outruns the flank, redirects and clears the pile at a wall" % speed)

func _test_retreating_shooters() -> void:
	for variant: int in range(6):
		var state: State = _fresh(variant)
		state.add_enemy(state.player_position + Vector2(90, 0), true)
		for index: int in range(220):
			if state.kills > 0 or state.is_dead:
				break
			var offset: Vector2 = state.enemies[0].position - state.player_position
			if state.enemies[0].is_captured:
				offset = state.knox.pile_direction
			var reach: float = 65.0 if variant == 1 else 34.0
			state.step(offset.normalized(), Vector2.ZERO, offset.length() <= reach)
		_check(state.kills == 1 and not state.is_dead, "Variant %d can catch a retreating shooter" % variant)

func _test_shot_free() -> void:
	for variant: int in range(6):
		var state: State = _fresh(variant)
		_add_target(state, Vector2(95, 0), 200)
		var is_shot_free: bool = true
		for index: int in range(120):
			var aim: Vector2 = Vector2.RIGHT if index < 60 else Vector2.ZERO
			state.step(Vector2.LEFT, aim, index % 20 == 0)
			is_shot_free = is_shot_free and state.projectiles.is_empty()
		_check(is_shot_free and state.next_shot_tick == 0,
			"Variant %d never fires with manual or automatic aim" % variant)

func _test_start_waves() -> void:
	for variant: int in range(6):
		var state := State.new()
		state.reset(State.Settings.new(), variant, KIND)
		for index: int in range(1200):
			if state.is_dead or state.kills >= 3:
				break
			var approach: Vector2 = Vector2.ZERO
			var distance: float = INF
			for enemy: State.Enemy in state.enemies:
				if enemy.flight_ticks > 0 or enemy.is_captured:
					continue
				var offset: Vector2 = enemy.position - state.player_position
				if offset.length_squared() < distance:
					distance = offset.length_squared()
					approach = offset.normalized()
			var action: bool = (
				(variant == 1 and distance < 68.0 * 68.0)
				or (variant == 3 and distance < 39.0 * 39.0)
				or (variant == 4 and distance < 35.0 * 35.0)
			)
			if variant == State.Knox.PILE_UP and state.knox.pile_phase == State.Knox.PilePhase.PUSHING:
				approach = state.knox.pile_direction
			state.step(approach, Vector2.ZERO, action)
		print("Knox %s: %d attacks, %d hits, wave %d, step %d, %d kills" %
			["ABCDEF"[variant], state.ability_count, state.ability_hits, state.wave, state.tick, state.kills])
		_check(state.kills >= 3 and not state.is_dead, "Default waves allow three kills with variant %d" % variant)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)
