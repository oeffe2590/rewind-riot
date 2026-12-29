extends SceneTree

const State = preload("res://src/director-state.gd")
const Profile = State.Profile
const Run = State.Run
const Fighter = State.Fighter

var state := State.new()
var checks: int
var failures: int

func _initialize() -> void:
	var sizes: Array[Vector2] = [Vector2(608, 258), Vector2(704, 352), Vector2(864, 432)]
	var limits: Array[int] = [38, 50, 64]
	var previous_opening: int
	var previous_final: int
	var reference_films: Array[StringName] = []
	for index: int in [0, 1, 2, 0]:
		var profile: Profile.Kind = index as Profile.Kind
		state.prepare(Fighter.Kind.ECHO, 2590, profile)
		var offers: Array[StringName] = []
		for card: Run.Catalog.Card in state.run.offers:
			offers.append(card.id)
		if reference_films.is_empty():
			reference_films.assign(offers)
		_check(offers == reference_films, "Same seed gives the same opening film offers")
		_check(state.field.size == sizes[index], "Profile uses its requested world dimensions")
		_check(state.player_position == state.field.get_center(), "Run starts in the center")
		_check(state.grid_columns == ceili(state.field.end.x / State.GRID_SIZE)
			and state.grid_rows == ceili(state.field.end.y / State.GRID_SIZE), "Grid resizes on every profile change")
		_check(state.occupied_cells.is_empty(), "Previous grid occupancy is cleared")
		state.begin_scene(0)
		_test_edges()
		_test_echo(profile)
		_test_knox(profile)
		_test_roxy(profile)
		_test_hazards(profile)
		_test_limit(profile, limits[index])
		var opening: int = _count_spawns(profile, 1)
		var final: int = _count_spawns(profile, 10)
		_check(final > opening, "Later waves send more reinforcements")
		if index > 0:
			_check(opening > previous_opening and final > previous_final, "Larger stages spawn more enemies even below the cap")
			_check(float(final) / (sizes[index].x * sizes[index].y) <
				float(previous_final) / (sizes[index - 1].x * sizes[index - 1].y), "Space per reinforcement grows with the arena")
		print("%s · regular cap %d · W1 produced %d · W10 produced %d" %
			[Profile.NAMES[profile], limits[index], opening, final])
		previous_opening = opening
		previous_final = final
	print("Director profiles: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_edges() -> void:
	state.spawns_enabled = false
	state.player_position = state.field.end - Vector2.ONE * 10
	for frame: int in range(10):
		state.step(Vector2.ONE.normalized(), Vector2.UP)
	_check(state.player_position == state.field.end - Vector2.ONE * 9, "Player clamps at the far corner")
	var edge: Vector2 = state.field.end - Vector2(12, 12)
	state.add_enemy(edge, false)
	state._update_enemies(false)
	_check(state._find_hit(edge - Vector2(20, 0), edge + Vector2(20, 0)) == state.enemies.back(),
		"Projectile sweep finds the enemy in the last occupied corner cells")
	state.projectiles.clear()
	state.add_projectile(Vector2(state.field.end.x + 1, state.field.get_center().y),
		Vector2.RIGHT * 300, State.Faction.ECHO, 1)
	state._update_projectiles()
	_check(state.projectiles.is_empty(), "Projectile leaves play beyond this field's margin")

func _test_echo(profile: Profile.Kind) -> void:
	_start(Fighter.Kind.ECHO, profile, &"gravity")
	state.spawns_enabled = false
	var position: Vector2 = state.field.end - Vector2(30, 30)
	state.player_position = position
	for frame: int in range(72):
		state.step(Vector2.ZERO, Vector2.UP)
	_check(not state.tape.copies.is_empty() and state.tape.copies[0] == position,
		"Echo copies replay the recorded world position at the far corner")

func _test_knox(profile: Profile.Kind) -> void:
	_start(Fighter.Kind.KNOX, profile, &"gravity")
	state.spawns_enabled = false
	var edge: Vector2 = state.field.end - Vector2(22, 18)
	state.player_position = edge - Vector2(85, 0)
	state.add_enemy(edge, false)
	var enemy: State.Enemy = state.enemies.back()
	enemy.health = 20
	for frame: int in range(45):
		state.step(Vector2.RIGHT, Vector2.ZERO)
		if enemy.is_captured:
			break
	_check(enemy.is_captured and state.risk.pushing != null and state.risk.pushing.captives.has(enemy),
		"Knox gathers an actual enemy near the bottom-right of " + Profile.NAMES[profile])

func _test_roxy(profile: Profile.Kind) -> void:
	_start(Fighter.Kind.ROXY, profile, &"gravity")
	state.spawns_enabled = false
	state.player_position = state.field.end - Vector2(60, 42)
	state._reset_ability()
	state.step(Vector2.ZERO, Vector2.ZERO, true, true)
	var ball: State.Roxy.Ball = state.roxy.balls[0]
	var anchor: Vector2 = ball.position
	state.add_enemy(state.player_position.lerp(anchor, 0.45), false)
	var enemy: State.Enemy = state.enemies.back()
	for frame: int in range(7):
		state.step(Vector2.LEFT, Vector2.ZERO, false, true)
	_check(enemy.is_captured and ball.position.is_equal_approx(anchor) and state.field.has_point(anchor),
		"Roxy holds a world-space anchor and catches an enemy at the far corner")

func _test_hazards(profile: Profile.Kind) -> void:
	_start(Fighter.Kind.ECHO, profile, &"stampede")
	state.player_position = state.field.end - Vector2(78, 20)
	state.run.wave_tick = 75
	state.films.step(state, state.run)
	_check(state.films.cues.size() == 3, "Stampede announces three lanes")
	for cue: State.Films.Cue in state.films.cues:
		var expected_y: float = state.field.position.y + 2.0 if cue.direction.y > 0.0 else state.field.end.y - 2.0
		_check(cue.position.y == expected_y and cue.position.x > state.field.get_center().x,
			"Stampede warnings follow the selected bounds")
	_start(Fighter.Kind.ECHO, profile, &"pinball")
	var edge: Vector2 = Vector2(state.field.end.x - 9.0, state.field.end.y - 36.0)
	state.films._bounce(edge, Vector2.RIGHT * 220.0, false)
	state.films._step_balls(state)
	var ball: State.Films.Ball = state.films.balls[0]
	_check(ball.velocity.x < 0 and ball.position.x == state.field.end.x - 8.0,
		"Pinball reflects at the selected arena's right wall")
	var gate: Vector2 = state.elite._gate(state, 2)
	_check(gate == state.field.end - Vector2(54, 16) or gate == state.field.position + Vector2(54, 13),
		"Elite gate and fallback use the selected field corners")
	var locations: Array[Run.LevelSet.Set] = Run.LevelSet.catalog()
	var detail: Run.LevelSet.Set = locations[1]
	var expected: Vector2 = state.field.position + state.field.size * ((detail.position - State.FIELD.position) / State.FIELD.size)
	state.sets.step(state, [detail], 0, Run.WAVE_TICKS, Vector2.ZERO)
	_check(state.sets.active_position.is_equal_approx(expected) and state.sets.active.radius == detail.radius,
		"Set moves with the arena while keeping its effect radius")

func _test_limit(profile: Profile.Kind, limit: int) -> void:
	_start(Fighter.Kind.ECHO, profile, &"gravity")
	for index: int in range(limit - 1):
		state.add_enemy(state.field.get_center(), false)
	state.tick = state.next_spawn_tick
	state._update_wave()
	_check(state.enemies.size() == limit, "Last free regular spawn is allowed")
	state.tick = state.next_spawn_tick
	state._update_wave()
	_check(state.enemies.size() == limit, "Regular spawns stop at the profile limit")

func _count_spawns(profile: Profile.Kind, wave: int) -> int:
	_start(Fighter.Kind.ECHO, profile, &"gravity", wave)
	state.elite.schedule.clear()
	var total: int
	for frame: int in range(Run.WAVE_TICKS):
		state.run.wave_tick = frame
		state.tick = frame
		state._update_wave()
		total += state.enemies.size()
		state.enemies.clear()
	return total

func _start(fighter: Fighter.Kind, profile: Profile.Kind, film: StringName, wave: int = 1) -> void:
	state.prepare(fighter, 2590, profile)
	state.run.wave = wave - 1
	for card: Run.Catalog.Card in Run.Catalog.films():
		if card.id == film:
			state.run.offers = [card]
			break
	state.begin_scene(0)

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
