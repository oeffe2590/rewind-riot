extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const CATALOG = Run.Catalog
var checks: int
var failures: int

func _initialize() -> void:
	for card: CATALOG.Card in CATALOG.films():
		_test_film(card)
		_test_film_ranks(card)
	_test_combination()
	_test_enemy_patterns()
	_test_combat_order()
	print("Director films: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_film(card: CATALOG.Card) -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.KNOX, 2590)
	state.run.offers = [card]
	state.begin_scene(0)
	state.spawns_enabled = false
	match card.id:
		&"gravity", &"frozen":
			state.step(Vector2.ZERO, Vector2.ZERO)
			state.player_position = state.films.field_center + Vector2(20, 0)
			var affected: Vector2 = state.films.move_player(state, state.run, Vector2.RIGHT)
			_check(affected.x < 0.6, "Local field changes movement")
			if card.id == &"gravity":
				state.add_enemy(state.player_position + Vector2(45, 0), false)
				var enemy: State.Enemy = state.enemies.back()
				var before: float = enemy.position.x
				state.films.manipulate_enemy(state, state.run, enemy, 55.0)
				_check(enemy.position.x < before, "Gravity stunt gathers enemies")
			else:
				state.step(Vector2.ZERO, Vector2.ZERO)
				state.add_enemy(state.films.wake[0], false)
				_check(state.films.manipulate_enemy(state, state.run, state.enemies.back(), 55.0) < 55.0,
					"Frozen stunt slows an enemy")
		&"canyon", &"action", &"blackout", &"stampede":
			var cue_tick: int = {&"canyon": 90, &"action": 85, &"blackout": 82, &"stampede": 75}[card.id]
			state.run.wave_tick = cue_tick
			state.step(Vector2.ZERO, Vector2.ZERO)
			_check(not state.films.cues.is_empty(), "Film telegraphs its threat: " + card.title)
			if not state.films.cues.is_empty():
				var cue: State.Films.Cue = state.films.cues[0]
				state.run.wave_tick = cue.due
				if cue.radius > 0.0:
					state.player_position = cue.position
				var health: int = state.health
				state.hit_ticks = 0
				state.step(Vector2.ZERO, Vector2.ZERO)
				_check(state.films.cues.is_empty() and (state.health < health or not state.projectiles.is_empty()),
					"Telegraphed threat resolves into combat: " + card.title)
			if card.id == &"blackout":
				state.run.wave_tick = 425
				state.step(Vector2.ZERO, Vector2.ZERO)
				_check(state.shield_ticks == 85, "Blackout stunt shields periodically")
			if card.id == &"stampede":
				state.add_enemy(state.player_position + Vector2(15, 0), false)
				var enemy: State.Enemy = state.enemies.back()
				state.films.running_contact(state, state.run, state.player_position - Vector2(5, 0), enemy)
				_check(enemy.health <= 0, "Stampede stunt damages on a running contact")
		&"midnight":
			var enemy := State.Enemy.new()
			enemy.position = Vector2(110, 100)
			state.films.on_kill(state, state.run, enemy, 4)
			state.run.wave_tick = 110
			state.step(Vector2.ZERO, Vector2.ZERO)
			_check(state.enemies.back().pattern == State.EnemyPattern.REVENANT, "Midnight brings back a fallen enemy")
			_check(not state.films.allies.is_empty() and not state.projectiles.is_empty(), "Midnight ally fires")
		&"pinball":
			state.run.wave_tick = 65
			state.step(Vector2.ZERO, Vector2.ZERO)
			state.run.wave_tick = 75
			state.step(Vector2.ZERO, Vector2.ZERO)
			_check(state.films.balls.size() == 2 and not state.films.balls[0].friendly and state.films.balls[1].friendly,
				"Pinball has distinct hostile and friendly balls")
			state.films.balls[0].position.x = State.FIELD.end.x - 8.0
			state.step(Vector2.ZERO, Vector2.ZERO)
			_check(state.films.balls[0].velocity.x < 0.0, "Pinball reflects from a wall")

func _test_film_ranks(base: CATALOG.Card) -> void:
	var stunts: Array[float] = []
	var hazards: Array[float] = []
	for rank: int in range(1, Run.MAX_FILM_RANK + 1):
		var state := State.new()
		state.prepare(State.Fighter.Kind.ROXY, 2590)
		var card: CATALOG.Card = CATALOG.film_variant(base, rank)
		state.run.offers = [card]
		state.begin_scene(0)
		state.spawns_enabled = false
		var position: Vector2 = state.player_position
		var enemy := State.Enemy.new()
		enemy.position = position + Vector2(48, 0)
		enemy.health = 20
		match card.id:
			&"gravity":
				state.films.move_player(state, state.run, Vector2.ZERO)
				state.films.manipulate_enemy(state, state.run, enemy, 55.0)
				hazards.append(state.films.field_radius)
				stunts.append(48.0 - enemy.position.distance_to(position))
			&"frozen":
				state.films.move_player(state, state.run, Vector2.ZERO)
				state.films.wake.append(enemy.position)
				hazards.append(state.films.field_radius)
				stunts.append(55.0 - state.films.manipulate_enemy(state, state.run, enemy, 55.0))
			&"crosswind":
				state.player_position.x += 100.0
				hazards.append(1.0 - state.films.move_player(state, state.run, Vector2.RIGHT).x)
				state.films.crosswind_boost = 20
				for frame: int in range(19):
					state.step(Vector2.UP, Vector2.ZERO)
				stunts.append(position.y - state.player_position.y)
			&"canyon":
				state.films.on_kill(state, state.run, enemy, 3)
				stunts.append(state.projectiles.back().damage)
			&"action", &"hot_set":
				state.enemies.append(enemy)
				state.films.on_kill(state, state.run, enemy, 5 if card.id == &"action" else 8)
				stunts.append(20 - enemy.health)
			&"midnight":
				state.films.on_kill(state, state.run, enemy, 4)
				stunts.append(state.films.allies.back().remaining)
			&"pinball":
				state.run.wave_tick = 65
				state.films.step(state, state.run)
				hazards.append(state.films.balls.back().velocity.length())
				state.run.wave_tick = 75
				state.films.step(state, state.run)
				stunts.append(state.films.balls.back().damage)
			&"blackout":
				state.run.wave_tick = 65
				state.films.step(state, state.run)
				stunts.append(state.shield_ticks)
			&"stampede":
				enemy.position = position + Vector2(12, 0)
				state.films.running_contact(state, state.run, position - Vector2(5, 0), enemy)
				stunts.append(20 - enemy.health)
			&"strobe":
				state.crystals.append(position)
				state._collect_crystals()
				stunts.append(state.shield_ticks)
			&"backlot":
				stunts.append(state.shield_ticks)
		var timing: Vector2i = {
			&"canyon": Vector2i(225, 90), &"action": Vector2i(210, 85), &"blackout": Vector2i(200, 82),
			&"stampede": Vector2i(230, 75), &"hot_set": Vector2i(275, 105), &"strobe": Vector2i(255, 78),
			&"backlot": Vector2i(310, 110), &"midnight": Vector2i(148, 110),
		}.get(card.id, Vector2i.ZERO)
		if timing != Vector2i.ZERO:
			var first_repeat: int = timing.y + timing.x - (rank - 1) * 16
			for frame: int in [first_repeat - 1, first_repeat]:
				var before: int = state.films.cues.size() + state.enemies.size()
				state.run.wave_tick = frame
				state.films.step(state, state.run)
				_check((state.films.cues.size() + state.enemies.size() > before) == (frame == first_repeat),
					card.display_name() + " triggers on its own intensified schedule")
			hazards.append(-first_repeat)
	_check(stunts.size() == 3 and stunts[0] < stunts[1] and stunts[1] < stunts[2],
		base.title + " grants an increasingly strong stunt")
	_check(hazards.size() == 3 and hazards[0] < hazards[1] and hazards[1] < hazards[2],
		base.title + " grants an increasingly intense scene hazard")

func _test_combination() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.ROXY, 2590)
	var cards: Array[CATALOG.Card] = CATALOG.films()
	for index: int in [0, 4, 6, 5]:
		state.run.offers = [cards[index]]
		state.run.phase = Run.Phase.FILM
		state.begin_scene(0)
	state.spawns_enabled = false
	state.add_enemy(Vector2(148, 166), false)
	var enemy: State.Enemy = state.enemies.back()
	state.films.on_kill(state, state.run, enemy, 3)
	state.films.on_kill(state, state.run, enemy, 5)
	_check(state.projectiles.size() == 1 and enemy.health <= 0, "Canyon and Action stack for Roxy")
	state.run.wave_tick = 65
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.films.cues.is_empty() and state.films.balls.size() == 1 and state.shield_ticks == 85,
		"Old threats expire while Blackout and Pinball stunts work together")

func _test_enemy_patterns() -> void:
	var state := State.new()
	state.prepare(State.Fighter.Kind.KNOX, 2590)
	state.begin_scene(0)
	state.spawns_enabled = false
	state.add_enemy(state.player_position + Vector2(70, 0), false)
	var charger: State.Enemy = state.enemies.back()
	charger.pattern = State.EnemyPattern.CHARGER
	var x: float = charger.position.x
	for frame: int in range(23):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(charger.position.x == x and charger.maneuver_tick > state.tick, "Charger pauses to show its route")
	for frame: int in range(18):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(charger.position.x < x - 30.0, "Charger then rushes along the marked route")
	state.add_enemy(state.player_position + Vector2(90, 0), true)
	var strafer: State.Enemy = state.enemies.back()
	strafer.pattern = State.EnemyPattern.STRAFER
	var y: float = strafer.position.y
	for frame: int in range(18):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(absf(strafer.position.y - y) > 10.0, "Strafer circles while ranged enemies stand at distance")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)

func _test_combat_order() -> void:
	var cards: Array[CATALOG.Card] = CATALOG.films()
	var state := State.new()
	state.prepare(State.Fighter.Kind.ECHO, 2590)
	state.run.offers = [cards[6]]
	state.begin_scene(0)
	state.spawns_enabled = false
	state.run.wave_tick = 65
	state.step(Vector2.ZERO, Vector2.ZERO)
	for frame: int in range(86):
		state.step(Vector2.ZERO, Vector2.ZERO)
	var hp: int = state.health
	state.add_projectile(state.player_position, Vector2.ZERO, State.Faction.HOSTILE, 1)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp - 1, "Blackout shield expires for Echo and allows damage again")
	state.run.stunts.append(cards[7])
	state.hit_ticks = 0
	state.add_enemy(state.player_position + Vector2(17, 0), true)
	var shooter: State.Enemy = state.enemies.back()
	shooter.health = 1
	shooter.shot_tick = state.tick
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(shooter.health <= 0 and not state.projectiles.any(func(shot: State.Projectile) -> bool:
		return shot.faction == State.Faction.HOSTILE), "Enemy killed by Stampede cannot shoot in its death step")
	for wave: int in [1, Run.WAVE_COUNT]:
		state.prepare(State.Fighter.Kind.ECHO, 2590)
		state.run.wave = wave - 1
		state.run.offers = [cards[4]]
		state.begin_scene(0)
		state.spawns_enabled = false
		state.kills = 4
		state.run.kills_towards_pay = Run.kills_per_pay(state.fighter) - 2
		state.add_enemy(Vector2(160, 155), false)
		state.add_enemy(Vector2(185, 155), false)
		state.enemies.back().health = 3
		state.add_projectile(Vector2(159, 155), Vector2.RIGHT * 220.0, State.Faction.PLAYER, 4)
		state.run.wave_tick = Run.WAVE_TICKS - 1
		state.step(Vector2.ZERO, Vector2.ZERO)
		_check(state.kills == 6 and state.crystals.size() == 2 and state.run.credits >= 1,
			"Action follow-up kill grants its payout on the last tick of wave %d" % wave)
		_check(state.run.phase == (Run.Phase.WON if wave == Run.WAVE_COUNT else Run.Phase.LEVEL), "Wave finishes after kill settlement")
