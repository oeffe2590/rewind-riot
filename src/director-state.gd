extends "res://src/arena-state.gd"

const Run = preload("res://src/director-run.gd")
const Catalog = Run.Catalog
const Risk = preload("res://src/director-risk.gd")
const Films = preload("res://src/film-effects.gd")
const Elite = preload("res://src/elite-encounter.gd")
const SPAWN_INTERVALS: Array[int] = [86, 74, 63, 53, 39]
const WAVE_SPEED_BONUS: Array[float] = [0.0, 3.0, 6.0, 9.0, 13.0]
const WAVE_HEALTH_BONUS: Array[int] = [0, 0, 1, 1, 2]
const OPENING_XP: int = 5
const DEFAULTS = preload("res://src/default-settings.tres")

var run := Run.new()
var risk := Risk.new()
var films := Films.new()
var elite := Elite.new()
var sets := Run.LevelSet.new()
var previous_player_position: Vector2
var pending_kills: Array[Enemy] = []
var anchor_needs_release: bool

func prepare(kind: Fighter.Kind, run_seed: int) -> void:
	var rules: Settings = DEFAULTS.duplicate()
	rules.seed_value = run_seed
	rules.max_health = 12 if kind == Fighter.Kind.ROXY else 10
	rules.player_speed = 143.0
	rules.shots_per_second = 5.0
	rules.delay_seconds = 0.85
	var core: int = [Tape.Mode.ORIGINAL, Knox.PILE_UP, Roxy.Mode.CLOTHESLINE][kind]
	run.prepare(kind, run_seed)
	films.reset_run(run_seed)
	elite.prepare(run_seed)
	pending_kills.clear()
	sets.reset()
	risk.reset()
	anchor_needs_release = false
	roxy.anchor_limit = Roxy.MAX_CHAIN_LENGTH
	reset(rules, core, kind)

func begin_scene(index: int) -> bool:
	if not run.begin_scene(index):
		return false
	films.reset_scene()
	elite.reset_scene()
	pending_kills.clear()
	sets.reset()
	risk.reset()
	anchor_needs_release = false
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	player_position = FIELD.get_center()
	_reset_ability()
	_start_wave(run.wave)
	hit_ticks = 40
	return true

func step(move: Vector2, aim: Vector2, ability_pressed: bool = false, ability_held: bool = false) -> void:
	if run.phase != Run.Phase.PLAY:
		return
	var before: int = kills
	var copy_count: int = settings.copy_count
	if fighter == Fighter.Kind.ECHO:
		settings.copy_count = risk.echo_input(self, ability_pressed, ability_held, run.rank(&"stability"))
	if not ability_held:
		anchor_needs_release = false
	var can_anchor: bool = not anchor_needs_release and risk.recovery == 0
	previous_player_position = player_position
	var movement: Vector2 = films.move_player(self, run, move)
	var set_movement: Vector2 = sets.step(self, run.active_sets, run.wave_tick, Run.WAVE_TICKS, movement)
	var speed: float = settings.player_speed
	if set_movement.length_squared() > movement.length_squared():
		settings.player_speed *= 1.22
	super.step(movement, aim, ability_pressed, ability_held and can_anchor)
	settings.player_speed = speed
	var recorded: int = before
	while not pending_kills.is_empty():
		var defeated: Array[Enemy] = pending_kills.duplicate()
		pending_kills.clear()
		for enemy: Enemy in defeated:
			recorded += 1
			films.on_kill(self, run, enemy, recorded)
		_remove_defeated_enemies()
	settings.copy_count = copy_count
	run.register_kills(kills - before)
	run.wave_tick += 1
	if is_dead:
		run.phase = Run.Phase.LOST
	elif run.wave_tick >= Run.WAVE_TICKS:
		if wave < Run.WAVE_COUNT:
			health = mini(max_health, health + 3 + run.rank(&"heal"))
		if wave == 1:
			experience += OPENING_XP
		run.finish_scene(experience)

func apply_card(card: Catalog.Card) -> void:
	if card == null:
		return
	match card.id:
		&"health":
			max_health += 1
			health += 1
		&"heal_now": health = mini(max_health, health + 3)
		&"speed": settings.player_speed += 8.0
		&"damage": settings.damage += 1
		&"rate": settings.shots_per_second += 1.0
		&"copies": settings.copy_count += 1
		&"reach": roxy.anchor_limit += 16.0

func _update_wave() -> void:
	if spawns_enabled:
		elite.update(self, run.wave_tick)
	if not spawns_enabled or tick < next_spawn_tick:
		return
	var inset: Rect2 = FIELD.grow(-8.0)
	var side: int = rng.randi_range(0, 3)
	var fraction: float = rng.randf()
	var spawn: Vector2
	match side:
		0: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.position.y)
		1: spawn = Vector2(inset.end.x, lerpf(inset.position.y, inset.end.y, fraction))
		2: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.end.y)
		_: spawn = Vector2(inset.position.x, lerpf(inset.position.y, inset.end.y, fraction))
	if spawn.distance_to(player_position) < 70.0:
		spawn = FIELD.get_center() * 2.0 - spawn
	var roll: float = rng.randf()
	var ranged: bool = wave > 1 and roll < 0.12 + wave * 0.04
	add_enemy(spawn, ranged)
	var enemy: Enemy = enemies.back()
	if wave >= 3 and ranged and roll < 0.11:
		enemy.pattern = EnemyPattern.STRAFER
	elif wave >= 2 and roll >= (0.73 if wave < 5 else 0.59):
		enemy.pattern = EnemyPattern.CHARGER
		enemy.health += 1
	next_spawn_tick = tick + SPAWN_INTERVALS[wave - 1]

func add_enemy(position: Vector2, is_ranged: bool) -> void:
	super.add_enemy(position, is_ranged)
	enemies.back().health = (2 if is_ranged else 1) + WAVE_HEALTH_BONUS[wave - 1]

func _hurt_player(amount: int) -> void:
	var before: int = health
	super._hurt_player(amount)
	if health < before:
		hit_ticks += run.rank(&"guard") * 7

func _collect_crystals() -> void:
	var radius: float = 46.0 + run.rank(&"magnet") * 12.0
	var survivors: int = 0
	for position: Vector2 in crystals:
		if position.distance_squared_to(player_position) <= radius * radius:
			experience += 1
		else:
			crystals[survivors] = position
			survivors += 1
	crystals.resize(survivors)

func _update_pile(old_position: Vector2, move: Vector2) -> void:
	risk.step_knox(self, old_position, move, run.rank(&"helmet"), run.rank(&"metal"),
		run.rank(&"impact") * 9, run.rank(&"damage"))

func _roxy_attacks(old_position: Vector2, move: Vector2, aim: Vector2, pressed: bool) -> void:
	if risk.snap_direction != Vector2.ZERO:
		risk.step_snap(self)
		_check_player_contacts()
		return
	if roxy.chain_phase == Roxy.ChainPhase.REELING:
		risk.surge = maxf(risk.surge, risk.meter)
		risk.meter = 0.0
	super._roxy_attacks(old_position, move, aim, pressed)
	risk.update_tension(self, old_position, run.rank(&"stability"), run.rank(&"edge"), run.rank(&"damage"))
	risk.apply_surge(self, run.rank(&"edge"), run.rank(&"damage"))
	if risk.snap_direction != Vector2.ZERO:
		anchor_needs_release = true
	elif risk.recovery > 0:
		risk.step_snap(self)

func _ball_damage(ball: Roxy.Ball) -> int:
	return super._ball_damage(ball) + run.rank(&"damage")

func _update_projectiles() -> void:
	if fighter == Fighter.Kind.ECHO:
		risk.step_fracture(self, run.rank(&"paradox") * 3)
	films.step(self, run)
	super._update_projectiles()

func _on_enemy_killed(enemy: Enemy) -> void:
	pending_kills.append(enemy)
	if enemy.pattern == EnemyPattern.ELITE:
		run.credits += 3
		experience += 2
		_show_effect(52.0, enemy.position)

func _echo_bonus_copies() -> int:
	return 2 if risk.overcharge > 0 and risk.recovery == 0 else 0

func _chain_reel_damage(enemy: Enemy) -> int:
	if enemy.pattern == EnemyPattern.ELITE:
		return 2 + floori(risk.surge * 2.0) + run.rank(&"damage")
	return super._chain_reel_damage(enemy)

func _capture(enemy: Enemy, captives: Array[Enemy]) -> void:
	super._capture(enemy, captives)
	if enemy.pattern == EnemyPattern.ELITE:
		elite.capture(self)

func _release_captives(captives: Array[Enemy]) -> void:
	for enemy: Enemy in captives:
		if enemy.pattern == EnemyPattern.ELITE and enemy.health > 0:
			enemy.capture_protected_until = tick + 72
			var direction: Vector2 = (enemy.position - player_position).normalized()
			if direction == Vector2.ZERO or not FIELD.grow(-14.0).has_point(enemy.position + direction * 34.0):
				direction = (FIELD.get_center() - enemy.position).normalized()
			enemy.knockback = direction * 240.0
			elite.capture(self)
	super._release_captives(captives)

func _move_enemy(enemy: Enemy, direction: Vector2, distance_squared: float, speed: float) -> void:
	speed = films.manipulate_enemy(self, run, enemy, speed + WAVE_SPEED_BONUS[wave - 1])
	speed = sets.adjust_speed(enemy, speed)
	if enemy.pattern == EnemyPattern.ELITE:
		films.running_contact(self, run, previous_player_position, enemy)
		elite.move(self, direction, distance_squared, speed)
		return
	if enemy.pattern == EnemyPattern.CHARGER:
		if enemy.maneuver_tick == 0 and distance_squared < 95.0 * 95.0:
			enemy.maneuver_tick = tick + 26
			enemy.charge_direction = direction
		if enemy.maneuver_tick > 0:
			if tick < enemy.maneuver_tick:
				return
			if tick < enemy.maneuver_tick + 23:
				enemy.position += enemy.charge_direction * 184.0 * STEP_SECONDS
				return
			if tick < enemy.maneuver_tick + 62:
				speed *= 0.55
			else:
				enemy.maneuver_tick = 0
	elif enemy.pattern == EnemyPattern.STRAFER:
		var sign_of_orbit: float = -1.0 if enemy.shot_tick % 2 == 0 else 1.0
		enemy.position += direction.orthogonal() * sign_of_orbit * 49.0 * STEP_SECONDS
	elif enemy.pattern == EnemyPattern.REVENANT:
		speed *= 1.38
	films.running_contact(self, run, previous_player_position, enemy)
	super._move_enemy(enemy, direction, distance_squared, speed)
