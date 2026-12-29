extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Sets = Run.LevelSet

var checks: int
var failures: int

func _initialize() -> void:
	_test_selection()
	_test_pressure()
	print("Director sets: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_selection() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.KNOX, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	state.experience = 25
	state.run.wave_tick = Run.WAVE_TICKS - 1
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.experience == 30 and state.run.phase == Run.Phase.LEVEL, "First scene awards five EP and opens level choices")
	var selected: Array[Sets.Set] = []
	while state.run.phase == Run.Phase.LEVEL:
		var names: Dictionary[String, bool] = {}
		for location: Sets.Set in state.run.set_offers:
			names[location.title] = true
		_check(names.size() == 3 and state.run.offers.size() == 3, "Three distinct locations paired with three upgrades")
		var pick: Sets.Set = state.run.set_offers[0]
		selected.append(pick)
		var card: Run.Catalog.Card = state.run.choose_upgrade(0)
		state.apply_card(card)
		_check(state.run.rank(card.id) > 0, "Location choice grants an upgrade")
	_check(selected.size() > 2 and state.run.upcoming_sets == selected, "Multiple level choices retained")
	state.run.open_films()
	state.begin_scene(0)
	state.spawns_enabled = false
	var seen: Array[Sets.Set] = []
	for frame: int in range(Run.WAVE_TICKS):
		state.step(Vector2.ZERO, Vector2.ZERO)
		if seen.is_empty() or seen.back() != state.sets.active:
			seen.append(state.sets.active)
	_check(seen == selected, "Each selected location plays in order in the next 30 seconds")
	var medic: Sets.Set = Sets.catalog()[0]
	state.sets.reset()
	state.health = state.max_health - 4
	state.player_position = medic.position
	state.sets.step(state, [medic], 0, Run.WAVE_TICKS, Vector2.ZERO)
	var hp: int = state.health
	state.sets.step(state, [medic], 1, Run.WAVE_TICKS, Vector2.ZERO)
	_check(hp == state.max_health - 2 and state.health == hp, "Medic prop heals on entry once")
	var truss: Sets.Set = Sets.catalog()[4]
	var enemy := State.Enemy.new()
	enemy.position = truss.position
	state.sets.reset()
	state.sets.step(state, [truss], 0, Run.WAVE_TICKS, Vector2.ZERO)
	_check(state.sets.adjust_speed(enemy, 60.0) < 60.0, "Rigging prop slows a nearby enemy")

func _test_pressure() -> void:
	var count: int
	var previous_travel: float
	for wave: int in range(1, Run.WAVE_COUNT + 1):
		var state := State.new()
		state.prepare(State.Fighter.Kind.KNOX, 2590)
		state.run.wave = wave - 1
		state.run.offers = [State.Catalog.films()[1]]
		state.begin_scene(0)
		var current: int = 0
		for frame: int in range(Run.WAVE_TICKS):
			state.tick = frame
			state.run.wave_tick = frame
			state._update_wave()
			current += state.enemies.size()
			state.enemies.clear()
		_check(current > count, "Later wave spawns more regular enemies (%d → %d)" % [count, current])
		count = current
		state.enemies.clear()
		state.add_enemy(Vector2(140, 180), false)
		var enemy: State.Enemy = state.enemies.back()
		state._move_enemy(enemy, Vector2.RIGHT, 10000.0, 52.0)
		var travel: float = enemy.position.x - 140.0
		_check(travel > previous_travel, "Same melee type is quicker in later waves")
		previous_travel = travel
		_check(enemy.health == [1, 1, 2, 2, 3, 3, 3, 4, 4, 4][wave - 1], "Documented health curve")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
