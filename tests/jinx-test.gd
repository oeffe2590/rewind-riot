extends SceneTree

const State = preload("res://src/arena-state.gd")
const Jinx = State.Jinx
const KIND: State.Fighter.Kind = State.Fighter.Kind.JINX

var failures: int
var checks: int

func _initialize() -> void:
	_test_pass()
	_test_double()
	_test_morph()
	_test_trade()
	_test_raid()
	_test_start_waves()
	print("Jinx: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _fresh(variant: int) -> State:
	var state := State.new()
	state.reset(State.Settings.new(), variant, KIND)
	state.spawns_enabled = false
	state.next_shot_tick = 9999
	return state

func _add_target(state: State, offset: Vector2, health: int, is_ranged: bool = false) -> State.Enemy:
	state.add_enemy(state.player_position + offset, is_ranged)
	var enemy: State.Enemy = state.enemies.back()
	enemy.health = health
	return enemy

func _test_pass() -> void:
	var state: State = _fresh(0)
	var enemy: State.Enemy = _add_target(state, Vector2(21, 0), 8)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.jinx.loot.is_empty(), "Standing still does not steal")
	state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.jinx.loot == [Jinx.Power.PULSE] and enemy.was_stolen,
		"Passing a melee enemy steals its pulse")
	_check(state.health == state.max_health and state.max_health == 4, "A close pass avoids contact damage on fragile Jinx")
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(enemy.health == 6 and state.jinx.loot.is_empty() and state.jinx.steal_count == 1,
		"Pulse damages the enemy, which cannot be looted again this variant")
	state.change_mode(1)
	state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.jinx.steal_count == 1 and state.jinx.loot.is_empty(),
		"Variant change does not let the same living enemy be looted again")

func _test_double() -> void:
	var state: State = _fresh(1)
	var melee: State.Enemy = _add_target(state, Vector2(-20, 0), 8)
	var ranged: State.Enemy = _add_target(state, Vector2(20, 0), 8, true)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	_check(state.jinx.loot == [Jinx.Power.PULSE, Jinx.Power.FAN], "A close pass banks two distinct powers")
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	_check(melee.health == 6 and ranged.health == 6 and state.projectiles.size() == 3 and state.jinx.loot.is_empty(),
		"Mixed double loot releases a pulse and aimed fan")
	for index: int in range(10):
		state.step(Vector2.ZERO, Vector2.RIGHT)
	_check(ranged.health < 6 and state.ability_hits > 2, "Stolen ranged shots strike the ranged enemy")

func _test_morph() -> void:
	var state: State = _fresh(2)
	var start: Vector2 = state.player_position
	var enemy: State.Enemy = _add_target(state, Vector2(21, 0), 8)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	var ordinary_speed: float = state.player_position.x - start.x
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	start = state.player_position
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	_check(state.player_position.x - start.x > ordinary_speed and state.ability_hits == 1 and enemy.health <= 6,
		"Melee form moves faster and pulses at close range")
	state.change_mode(0)
	_check(state.jinx.active_morph(state.tick) == Jinx.Power.NONE and state.effect_ticks == 0,
		"Variant switch removes the transformation immediately")

	state = _fresh(2)
	_add_target(state, Vector2(21, 0), 4, true)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	_check(state.jinx.active_morph(state.tick) == Jinx.Power.FAN and state.projectiles.size() == 3,
		"Ranged form instantly changes basic fire into a fan")
	for index: int in range(180):
		state.step(Vector2.ZERO, Vector2.UP)
	_check(state.jinx.active_morph(state.tick) == Jinx.Power.NONE, "The form expires after three seconds")

func _test_trade() -> void:
	var state: State = _fresh(3)
	_add_target(state, Vector2(20, 0), 20)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	state.health -= 1
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	_check(state.health == state.max_health and state.jinx.loot.is_empty() and state.jinx.buff_until > state.tick,
		"Trade restores health and consumes the loot")
	_check(state.projectiles.size() == 1 and state.projectiles[0].damage == 2,
		"Trade doubles basic weapon damage")
	state.change_mode(0)
	_check(state.projectiles.is_empty() and state.jinx.buff_until == 0,
		"Variant switch clears boosted projectiles and the bonus")
	state.change_mode(3)
	state.health -= 1
	state.step(Vector2.RIGHT, Vector2.RIGHT, true)
	_check(state.health < state.max_health and state.jinx.steal_count == 1,
		"D to A to D does not let Jinx trade the same enemy again")

	state = _fresh(3)
	_add_target(state, Vector2(26, 0), 20)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	_check(not state.jinx.loot.is_empty(), "Trade has loot ready before fatal contact")
	state.health = 1
	_add_target(state, Vector2(0, 10), 20)
	state.step(Vector2.RIGHT, Vector2.RIGHT, true)
	_check(state.is_dead and state.health == 0 and state.ability_count == 0 and state.jinx.steal_count == 1,
		"Fatal contact cannot be reversed by stealing or trading on the same step")

func _test_raid() -> void:
	var state: State = _fresh(4)
	var melee: State.Enemy = _add_target(state, Vector2(54, 0), 8)
	_add_target(state, Vector2(0, 40), 8, true)
	var outside: State.Enemy = _add_target(state, Vector2(0, -85), 8)
	state.step(Vector2.RIGHT, Vector2.RIGHT)
	_check(state.jinx.steal_count == 0, "Group raid does not steal passively")
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	_check(state.jinx.steal_count == 2 and melee.health == 6 and outside.health == 8,
		"One raid steals both kinds inside its radius")
	state.step(Vector2.ZERO, Vector2.RIGHT, true)
	_check(state.ability_count == 1 and state.jinx.recharge_tick > state.tick,
		"Group raid cannot repeat during cooldown")
	state.change_mode(4)
	_check(state.jinx.steal_count == 2 and state.jinx.recharge_tick == 0,
		"Variant change drops raid cooldown while previously looted enemies stay spent")
	state.settings.max_health = 1
	state.reset(state.settings, 4, KIND)
	_check(state.health == 1 and not state.is_dead and state.jinx.steal_count == 0,
		"Low lab health leaves Jinx alive on restart")

func _test_start_waves() -> void:
	for variant: int in range(5):
		var state := State.new()
		state.reset(State.Settings.new(), variant, KIND)
		var peak_loot: int = 0
		for index: int in range(1200):
			if state.is_dead or (state.ability_hits > 0 and (variant != 1 or peak_loot == 2)):
				break
			var approach: Vector2 = Vector2.ZERO
			var distance: float = INF
			for enemy: State.Enemy in state.enemies:
				if enemy.was_stolen and state.jinx.loot.size() < state.jinx.capacity(variant):
					continue
				var offset: Vector2 = enemy.position - state.player_position
				if offset.length_squared() < distance:
					distance = offset.length_squared()
					approach = offset.normalized()
			var action: bool = not state.jinx.loot.is_empty() and (variant != 1 or state.jinx.loot.size() == 2)
			if variant == 4:
				action = distance < 52.0 * 52.0
			state.step(approach, Vector2.ZERO, action)
			peak_loot = maxi(peak_loot, state.jinx.loot.size())
		print("Jinx %s auto aim: %d theft(s), %d cast(s), %d ability hit(s), wave %d, tick %d" %
			["ABCDE"[variant], state.jinx.steal_count, state.ability_count, state.ability_hits, state.wave, state.tick])
		_check(state.jinx.steal_count > 0 and state.ability_hits > 0,
			"Default waves with auto aim allow a successful variant %d theft and cast" % variant)
		if variant == 1:
			_check(peak_loot == 2, "Double loot fills both slots in normal play")

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)
