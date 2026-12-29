extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Pattern = State.EnemyPattern

var failures: int
var checks: int

func _initialize() -> void:
	_crosswind()
	_shield_bearer()
	_interceptor()
	_splitter()
	_magnet()
	_trapper()
	_echo_damage()
	_knox_momentum()
	_echo_props()
	_knox_props()
	_roxy_props()
	print("Director expansion: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _scene(kind: State.Fighter.Kind, film: int = 0, wave: int = 1) -> State:
	var state := State.new()
	state.prepare(kind, 2590)
	state.run.wave = wave - 1
	state.run.offers = [State.Catalog.films()[film]]
	state.begin_scene(0)
	state.spawns_enabled = false
	return state

func _add(state: State, pattern: Pattern, pos: Vector2) -> State.Enemy:
	state.add_enemy(pos, false)
	var enemy: State.Enemy = state.enemies.back()
	state.enemy_roles.configure(enemy, pattern, state.tick)
	return enemy

func _crosswind() -> void:
	for kind: State.Fighter.Kind in [State.Fighter.Kind.ECHO, State.Fighter.Kind.ROXY]:
		var boosted: State = _scene(kind)
		var normal: State = _scene(kind)
		boosted.run.stunts.append(State.Catalog.films()[8])
		for state: State in [boosted, normal]:
			for frame: int in range(10):
				state.step(Vector2.RIGHT, Vector2.ZERO)
			for frame: int in range(20):
				state.step(Vector2.UP, Vector2.ZERO)
		_check(normal.player_position.y - boosted.player_position.y >= 10.0 and boosted.films.activated.get(&"crosswind", 0) == 1,
			"Crosswind adds real travel after a full-input 90-degree turn")
		boosted.step(Vector2.LEFT, Vector2.ZERO)
		_check(boosted.films.activated.get(&"crosswind", 0) == 1, "Crosswind turn boost has a cooldown")

func _shield_bearer() -> void:
	var state: State = _scene(State.Fighter.Kind.ECHO, 0, 5)
	var bearer: State.Enemy = _add(state, Pattern.SHIELD_BEARER, Vector2(335, 170))
	var protected: State.Enemy = _add(state, Pattern.STANDARD, Vector2(350, 177))
	bearer.charge_direction = Vector2.LEFT
	bearer.special_tick = state.tick - 50
	var hp: int = protected.health
	var shot := State.Projectile.new()
	shot.velocity = Vector2.RIGHT * 220.0
	shot.damage = 2
	state._hit_enemy_with_projectile(protected, shot)
	_check(protected.health == hp and bearer.hit_ticks == 0, "Bearer absorbs a front shot aimed at the enemy in its cover")
	state.player_position = bearer.position + Vector2.UP * 43.0
	state.step(Vector2.ZERO, Vector2.UP)
	_check(bearer.charge_direction.dot(Vector2.LEFT) > 0.96, "Bearer leaves a flank open while braced")
	shot.velocity = Vector2.DOWN * 220.0
	var bearer_hp: int = bearer.health
	state._hit_enemy_with_projectile(bearer, shot)
	state._hit_enemy_with_projectile(protected, shot)
	_check(bearer.health == bearer_hp - 2 and protected.health == hp - 2,
		"Side shots can damage the bearer and its formerly protected ally")

func _interceptor() -> void:
	var state: State = _scene(State.Fighter.Kind.KNOX, 0, 2)
	var enemy: State.Enemy = _add(state, Pattern.INTERCEPTOR, state.player_position + Vector2(0, -89))
	enemy.special_tick = 25
	for frame: int in range(27):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	var target: Vector2 = enemy.special_target
	var start: Vector2 = enemy.position
	_check(target.x > state.player_position.x + 30.0 and enemy.special_tick - state.tick > 108,
		"Interceptor locks a point ahead of movement and warns before advancing")
	for frame: int in range(31):
		state.step(Vector2.LEFT, Vector2.ZERO)
	_check(enemy.special_target == target and enemy.position.distance_to(target) < start.distance_to(target),
		"Doubling back avoids the committed intercept path")

func _splitter() -> void:
	var state: State = _scene(State.Fighter.Kind.KNOX, 0, 3)
	var parent: State.Enemy = _add(state, Pattern.SPLITTER, Vector2(112, 150))
	state._knock_enemy(parent, Vector2.ZERO, parent.health)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.enemies.size() == 2 and state.kills == 1 and state.crystals.size() == 1, "Splitter creates two bounded shards")
	for shard: State.Enemy in state.enemies:
		_check(shard.pattern == Pattern.SHARD and shard.health == 1, "Shard is small, weak and terminal")
		state._knock_enemy(shard, Vector2.ZERO, 1)
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.enemies.is_empty() and state.kills == 1 and state.crystals.size() == 1, "Shards create no rewards or descendants")

func _magnet() -> void:
	var state: State = _scene(State.Fighter.Kind.KNOX, 0, 4)
	var magnet: State.Enemy = _add(state, Pattern.MAGNET, Vector2(190, 161))
	var follower: State.Enemy = _add(state, Pattern.STANDARD, Vector2(116, 161))
	magnet.special_tick = state.tick
	var distance: float = magnet.position.distance_to(follower.position)
	for frame: int in range(15):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(magnet.position.distance_to(follower.position) < distance - 25.0, "Active magnet bunches nearby enemies")
	magnet.health = 0
	var position: Vector2 = follower.position
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(follower.position.distance_to(position) < 2.0, "Defeated magnet stops pulling immediately")

func _trapper() -> void:
	var state: State = _scene(State.Fighter.Kind.ROXY, 0, 6)
	var enemy: State.Enemy = _add(state, Pattern.TRAPPER, state.player_position + Vector2(58, 0))
	enemy.special_tick = state.tick
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.enemy_roles.snares.size() == 1, "Trapper places a warned snare")
	var snare: State.Enemies.Snare = state.enemy_roles.snares[0]
	enemy.health = 0
	var hp: int = state.health
	state.hit_ticks = 0
	state.player_position = snare.position
	while state.tick < snare.arms_at:
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp, "Warning is harmless")
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp - 1 and snare.spent, "Standing in the armed snare hurts once")
	while state.tick <= snare.expires_at:
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp - 1 and state.enemy_roles.snares.is_empty(), "Snare cannot be a persistent damaging area")

func _echo_damage() -> void:
	var state: State = _scene(State.Fighter.Kind.ECHO)
	var primary: int = state._weapon_damage_units(State.Faction.PLAYER, -1)
	_check(primary == 7800, "Primary Echo shot deals 0.78 HP")
	var previous: int = primary
	for slot: int in range(5):
		var units: int = state._weapon_damage_units(State.Faction.ECHO, slot)
		_check(units > 0 and units < previous, "Each stable copy slot, including overcharge, fires a weaker shot")
		previous = units
	state.run.upgrades[&"damage"] = 1
	_check(state._weapon_damage_units(State.Faction.PLAYER, -1) == 10200
		and state._weapon_damage_units(State.Faction.ECHO, 1) - 3398 < 1200, "Hard Cut is attenuated for copies")
	var tape: State.Tape = state.tape
	for frame: int in range(3):
		tape.step(frame, Vector2.ONE, Vector2.RIGHT if frame == 0 else Vector2.ZERO, 2, 1)
	_check(tape.shot_slots.size() == 1 and tape.shot_slots[0] == 1, "Silent first copy does not renumber the second")
	state.run.upgrades.clear()
	var target: State.Enemy = _add(state, Pattern.STANDARD, Vector2(510, 160))
	state._fire(Vector2(500, 160), Vector2.RIGHT, State.Faction.PLAYER)
	var shot: State.Projectile = state.projectiles.back()
	state._hit_enemy_with_projectile(target, shot)
	_check(target.health == 1 and target.damage_remainder == primary, "Fractional damage is kept on the individual target")
	state._hit_enemy_with_projectile(target, shot)
	_check(target.health == 0, "Two sub-HP shots defeat a 1 HP target")
	var film_target: State.Enemy = _add(state, Pattern.STANDARD, Vector2(480, 160))
	film_target.health = 4
	state.add_projectile(Vector2(470, 160), Vector2.RIGHT, State.Faction.ECHO, 3)
	state._hit_enemy_with_projectile(film_target, state.projectiles.back())
	_check(film_target.health == 1 and film_target.damage_remainder == 0, "Film projectiles retain full stated damage")

func _knox_momentum() -> void:
	var state: State = _scene(State.Fighter.Kind.KNOX, 0, 7)
	var target: State.Enemy = _add(state, Pattern.STANDARD, Vector2(392, 181))
	target.health = 8
	for frame: int in range(46):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.risk.pushing != null and target.is_captured and state.shield_ticks == 0,
		"Sustained forward push exhausts brief protection while keeping the captive")
	var pile: State.Risk.Pile = state.risk.pushing
	if pile != null:
		pile.momentum = 0.28
		state.risk._explode(state, pile, 22.0, 0, 0)
		_check(target.health == 6 and not target.is_captured and target.knockback != Vector2.ZERO
			and target.capture_protected_until > state.tick, "Low momentum dents a tough captive and lets it escape safely")
	for wave: int in [4, 7]:
		state.wave = wave
		state.enemy_roles.pack_positions.clear()
		state.risk.critical_mass = false
		state._warn_pack()
		var without_item: PackedVector2Array = state.enemy_roles.pack_positions.duplicate()
		state.enemy_roles.pack_positions.clear()
		state.risk.critical_mass = true
		state._warn_pack()
		_check(state.enemy_roles.pack_positions == without_item and without_item.size() == (15 if wave >= 7 else 10),
			"Regular cast group depends on the wave and stays identical with Critical Mass")

func _echo_props() -> void:
	var state: State = _scene(State.Fighter.Kind.ECHO)
	state.run.upgrades[&"deja_vu"] = 1
	state.run.upgrades[&"butterfly"] = 1
	state.run.upgrades[&"broken_timeline"] = 1
	var target: State.Enemy = _add(state, Pattern.STANDARD, Vector2(285, 194))
	target.health = 100
	for frame: int in range(205):
		state.step(Vector2.ZERO, Vector2.UP, false, frame in range(95, 190))
	_check(state.props.shade_shatter_count > 0 and state.props.shatter_count > state.props.shade_shatter_count,
		"Fracture destroys and detonates primary copies and secondary afterimages")
	var chased: bool
	for frame: int in range(120):
		state.step(Vector2.RIGHT, Vector2.UP)
		chased = chased or state.risk.fracture_chase_ticks > 0
	_check(chased and state.risk.fracture.is_empty() and state.props.afterimages.size() <= 4,
		"Broken Timeline visibly chases, expires and cannot multiply afterimages recursively")

func _knox_props() -> void:
	var state: State = _scene(State.Fighter.Kind.KNOX)
	state.run.upgrades[&"human_cannonball"] = 1
	var pile := State.Risk.Pile.new()
	pile.position = state.player_position + Vector2(30, 0)
	pile.direction = Vector2.RIGHT
	state.risk.piles.append(pile)
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	_check(state.risk.cannonball_count == 1 and state.player_position.x < 317,
		"One ability press from the rear propels Knox away from his rolling pile")
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	_check(state.risk.cannonball_count == 1, "Cannonball has a cooldown")

func _roxy_props() -> void:
	var state: State = _scene(State.Fighter.Kind.ROXY)
	state.run.upgrades[&"double_trouble"] = 1
	for frame: int in range(16):
		state.step(Vector2.RIGHT, Vector2.ZERO, false, true)
	_check(state.props.small_ball != null and state.props.small_ball.swing_speed >= 47.0
		and state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED, "Secondary ball moves while the main ball anchors")
	state.prepare(State.Fighter.Kind.ROXY, 2590)
	_check(state.props.small_ball == null and state.props.webs.is_empty() and state.props.puppets.is_empty(),
		"Run restart clears supplemental Roxy equipment")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
