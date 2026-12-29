extends SceneTree

const State = preload("res://src/arena-state.gd")
const KIND: State.Fighter.Kind = State.Fighter.Kind.KNOX

var failures: int
var checks: int

func _initialize() -> void:
	_test_ram()
	_test_dash()
	_test_domino()
	_test_stop()
	_test_counter()
	_test_start_waves()
	print("Knox: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _fresh(variant: int) -> State:
	var state := State.new()
	state.reset(State.Settings.new(), variant, KIND)
	state.spawns_enabled = false
	state.next_shot_tick = 9999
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
	_check(target.health == 4 and target.knockback.x > 0.0, "Running into a target damages and pushes it")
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
	state.step(Vector2.ZERO, Vector2.UP, true)
	_check(state.knox.dash_ticks == 0, "An empty meter cannot start a dash")
	_run_up(state)
	var target: State.Enemy = _add_target(state, Vector2(0, -23), 12)
	state.add_projectile(target.position, Vector2.ZERO, State.Faction.PLAYER, 1)
	state.step(Vector2.ZERO, Vector2.UP)
	_check(target.hit_ticks > 0 and target.health == 11, "Projectile hits the dash target first")
	for index: int in range(15):
		state.step(Vector2.RIGHT, Vector2.UP, index == 0)
	_check(state.knox.dash_direction == Vector2.UP and target.health == 7,
		"Manual aim overrides movement for the dash and hits a surviving enemy once")
	_check(state.knox.charge == 0.0 and state.ability_count == 1, "The dash consumes the stored movement")

func _test_domino() -> void:
	var state: State = _fresh(2)
	_run_up(state)
	_add_target(state, Vector2(16, 0))
	var other: State.Enemy = _add_target(state, Vector2(42, 11), 6)
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(state.flying_enemies.size() == 1, "Domino launches the first enemy")
	state.add_projectile(state.flying_enemies[0].position, Vector2.RIGHT * 350.0, State.Faction.PLAYER, 1)
	for index: int in range(8):
		state.step(Vector2.ZERO, Vector2.UP)
	_check(state.kills == 1 and other.health == 2 and other.knockback.x > 0.0,
		"The launched enemy crosses the grid and damages another enemy")

func _test_stop() -> void:
	var state: State = _fresh(3)
	_run_up(state)
	var start: Vector2 = state.player_position
	_add_target(state, Vector2(0, 25))
	_add_target(state, Vector2(-32, 0))
	var outside: State.Enemy = _add_target(state, Vector2(0, 70))
	state.step(Vector2.RIGHT, Vector2.UP, true)
	_check(state.player_position == start and state.knox.velocity == Vector2.ZERO,
		"Dead Stop halts even while movement is held")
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
		"Bad Landing counters a contact and spends the charge")
	state.reset(state.settings, 4, KIND)
	_check(state.knox.counter_hits == 0 and state.health == state.max_health and state.ability_count == 0,
		"Restart clears counter state and restores health")

func _test_start_waves() -> void:
	for variant: int in range(5):
		var state := State.new()
		state.reset(State.Settings.new(), variant, KIND)
		for index: int in range(1200):
			if state.is_dead or state.ability_hits > 0:
				break
			var approach: Vector2 = Vector2.ZERO
			var distance: float = INF
			for enemy: State.Enemy in state.enemies:
				if enemy.flight_ticks > 0:
					continue
				var offset: Vector2 = enemy.position - state.player_position
				if offset.length_squared() < distance:
					distance = offset.length_squared()
					approach = offset.normalized()
			var action: bool = (
				(variant == 1 and distance < 68.0 * 68.0)
				or (variant == 3 and distance < 39.0 * 39.0)
				or (variant == 4 and state.knox.counter_hits > 0)
			)
			state.step(approach, Vector2.ZERO, action)
		print("Knox %s auto aim: %d attack(s), %d ability hit(s), wave %d, tick %d" %
			["ABCDE"[variant], state.ability_count, state.ability_hits, state.wave, state.tick])
		_check(state.ability_hits > 0, "Default waves with auto aim allow a successful variant %d attack" % variant)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)
