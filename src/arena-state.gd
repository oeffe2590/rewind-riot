extends RefCounted

const Settings = preload("res://src/arena-settings.gd")
const Tape = preload("res://src/echo-tape.gd")
const Fighter = preload("res://src/fighter.gd")
const Knox = preload("res://src/knox.gd")
const Roxy = preload("res://src/roxy.gd")
const FIELD := Rect2(16, 52, 608, 258)
const STEP_SECONDS: float = 1.0 / 60.0
const GRID_SIZE: int = 32
const ENEMY_RADIUS: float = 7.0
const MAX_FLYING_ENEMIES: int = 4
const KNOX_SHIELD_TICKS: int = 26

enum Faction { PLAYER, ECHO, HOSTILE }
enum EnemyPattern { STANDARD, CHARGER, STRAFER, REVENANT, ELITE, INTERCEPTOR, MAGNET, SPLITTER, SHIELD_BEARER, TRAPPER, SHARD }

signal combat_effect(effect: StringName)

class Enemy:
	var damage_remainder: int
	var has_been_puppet: bool
	var special_tick: int
	var special_target: Vector2
	var position: Vector2
	var is_ranged: bool
	var pattern: EnemyPattern
	var maneuver_tick: int
	var charge_direction: Vector2
	var health: int
	var shot_tick: int
	var hit_ticks: int = 0
	var knockback: Vector2
	var flight_ticks: int
	var previous_position: Vector2
	var last_dash_tick: int = -1
	var next_ram_tick: int
	var hit_wall: bool
	var next_ball_hit_tick: int
	var is_captured: bool
	var capture_protected_until: int

class Projectile:
	var position: Vector2
	var velocity: Vector2
	var faction: Faction
	var damage: int
	var weapon_damage_units: int

var settings: Settings
var tape := Tape.new()
var fighter: Fighter.Kind
var variant: int
var max_health: int
var knox := Knox.new()
var roxy := Roxy.new()
var pile_enemies: Array[Enemy] = []
var chain_enemies: Array[Enemy] = []
var flying_enemies: Array[Enemy] = []
var effect_origin: Vector2
var effect_radius: float
var effect_ticks: int
var shield_ticks: int
var ability_count: int
var ability_hits: int
var rng := RandomNumberGenerator.new()
var enemies: Array[Enemy] = []
var projectiles: Array[Projectile] = []
var crystals := PackedVector2Array()
var field: Rect2 = FIELD
var grid_columns: int
var grid_rows: int
var grid: Array[Array] = []
var occupied_cells: PackedInt32Array
var player_position: Vector2
var player_facing: Vector2
var health: int
var experience: int
var kills: int
var wave: int
var tick: int
var hit_ticks: int
var next_shot_tick: int
var next_spawn_tick: int
var wave_remaining: int
var next_wave_tick: int
var is_dead: bool
var spawns_enabled: bool = true

func _init() -> void:
	_resize_grid()

func _set_field(bounds: Rect2) -> void:
	if field != bounds:
		field = bounds
		_resize_grid()

func _resize_grid() -> void:
	grid_columns = ceili(field.end.x / GRID_SIZE)
	grid_rows = ceili(field.end.y / GRID_SIZE)
	occupied_cells.clear()
	grid.clear()
	for index: int in range(grid_columns * grid_rows):
		grid.append([])

func reset(next_settings: Settings, mode: int, next_fighter: Fighter.Kind = Fighter.Kind.ECHO) -> void:
	settings = next_settings
	fighter = next_fighter
	variant = mode
	max_health = settings.max_health
	match fighter:
		Fighter.Kind.KNOX: max_health += 2
	rng.seed = settings.seed_value
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	player_position = field.get_center()
	_reset_ability()
	ability_count = 0
	ability_hits = 0
	player_facing = Vector2.RIGHT
	health = max_health
	experience = 0
	kills = 0
	tick = 0
	hit_ticks = 0
	next_shot_tick = 0
	is_dead = false
	spawns_enabled = true
	_start_wave(settings.start_wave)

func change_mode(mode: int) -> void:
	variant = mode
	_reset_ability()
	var survivors: int = 0
	for projectile: Projectile in projectiles:
		if projectile.faction != Faction.ECHO:
			projectiles[survivors] = projectile
			survivors += 1
	projectiles.resize(survivors)

func _release_captives(captives: Array[Enemy]) -> void:
	for enemy: Enemy in captives:
		enemy.is_captured = false
		enemy.shot_tick = maxi(enemy.shot_tick, tick + 25)
	captives.clear()

func release_chain_hold() -> void:
	if fighter == Fighter.Kind.ROXY and variant == Roxy.Mode.CLOTHESLINE:
		roxy.set_chain_hold(false)

func _reset_ability() -> void:
	_release_captives(pile_enemies)
	_release_captives(chain_enemies)
	tape.reset(variant as Tape.Mode if fighter == Fighter.Kind.ECHO else Tape.Mode.SOLO)
	knox.reset()
	if fighter == Fighter.Kind.ROXY:
		roxy.reset(player_position, variant, field)
		for enemy: Enemy in enemies:
			enemy.next_ball_hit_tick = 0
			enemy.knockback = Vector2.ZERO
	else:
		roxy.reset_chain()
	flying_enemies.clear()
	effect_ticks = 0
	shield_ticks = 0
	if fighter == Fighter.Kind.KNOX:
		for enemy: Enemy in enemies:
			enemy.knockback = Vector2.ZERO
			enemy.flight_ticks = 0
			enemy.last_dash_tick = -1
			enemy.next_ram_tick = 0

func step(move: Vector2, aim: Vector2, ability_pressed: bool = false,
		ability_held: bool = false) -> void:
	if is_dead:
		return
	var before_ability: int = ability_count
	var before_health: int = health
	var before_experience: int = experience
	var delay_ticks: int = roundi(settings.delay_seconds * Tape.TICKS_PER_SECOND)
	if fighter == Fighter.Kind.ECHO and ability_pressed:
		var was_recording: bool = tape.recording
		tape.action(tick, settings.copy_count, delay_ticks)
		if was_recording != tape.recording or (not tape.clips.is_empty() and tape.clips[0].start_tick == tick):
			combat_effect.emit(&"time")
	if hit_ticks > 0:
		hit_ticks -= 1
	var old_position: Vector2 = player_position
	shield_ticks = maxi(0, shield_ticks - 1)
	effect_ticks = maxi(0, effect_ticks - 1)
	var knox_attacking: bool = false
	var pulse_radius: float = 0.0
	var pulse_damage: int = 0
	var pulse_protection: int = KNOX_SHIELD_TICKS
	if fighter == Fighter.Kind.KNOX:
		if ability_pressed and knox.recovery_ticks == 0:
			match variant:
				1:
					knox.dash_start_tick = tick
					knox.dash_direction = _ability_direction(move, aim)
					knox.dash_ticks = 13 + roundi(knox.charge * 16)
					knox.attack_force = 3 + roundi(knox.charge * 3)
					knox.charge = 0.0
					knox.velocity = Vector2.ZERO
					knox.recovery_ticks = 37
					ability_count += 1
				3:
					pulse_radius = 40.0 + knox.charge * 36.0
					pulse_damage = 2 + roundi(knox.charge * 4)
					knox.charge = 0.0
					knox.velocity = Vector2.ZERO
					knox.recovery_ticks = 28
				4:
					pulse_radius = 36.0 + knox.charge * 20.0 + knox.counter_hits * 9.0
					pulse_damage = 2 + roundi(knox.charge * 2) + knox.counter_hits * 2
					pulse_protection = 7 + roundi(knox.charge * 7) + knox.counter_hits * 4
					knox.counter_hits = 0
					knox.charge = 0.0
					knox.recovery_ticks = 30
		knox_attacking = knox.dash_ticks > 0
		if pulse_radius == 0.0 or variant == 4:
			player_position += knox.move(move, settings.player_speed * Knox.SPEED_FACTOR, STEP_SECONDS, variant == Knox.PILE_UP)
	else:
		player_position += move.limit_length() * settings.player_speed * STEP_SECONDS
	var bounded: Vector2 = player_position.clamp(field.position + Vector2.ONE * 9, field.end - Vector2.ONE * 9)
	if fighter == Fighter.Kind.ROXY and variant == Roxy.Mode.CLOTHESLINE:
		var was_anchored: bool = roxy.chain_phase == Roxy.ChainPhase.ANCHORED
		if roxy.set_chain_hold(ability_held):
			ability_count += 1
		if was_anchored and roxy.chain_phase == Roxy.ChainPhase.REELING:
			combat_effect.emit(&"chain-reel")
		bounded = roxy.constrain_chain_walk(bounded)
	if knox_attacking and bounded != player_position:
		knox.dash_ticks = 0
		knox_attacking = not bounded.is_equal_approx(old_position)
	player_position = bounded
	if fighter == Fighter.Kind.KNOX and pulse_radius == 0.0 and not knox_attacking:
		knox.charge_travel(player_position.distance_to(old_position), settings.player_speed * Knox.SPEED_FACTOR, STEP_SECONDS)
	if fighter != Fighter.Kind.ECHO and player_position != old_position:
		player_facing = (player_position - old_position).normalized()
	elif aim != Vector2.ZERO:
		player_facing = aim.normalized()
	_update_wave()
	if fighter == Fighter.Kind.KNOX:
		_update_enemies(false)
		if variant == Knox.PILE_UP:
			_update_pile(old_position, move)
			_check_player_contacts()
		else:
			_knox_attacks(old_position, knox_attacking, pulse_radius, pulse_damage, pulse_protection)
	elif fighter == Fighter.Kind.ROXY:
		_update_enemies(false)
		_roxy_attacks(old_position, move, aim, ability_pressed)
	else:
		_update_enemies()
	if fighter == Fighter.Kind.ECHO:
		var fired: Vector2 = Vector2.ZERO
		if tick >= next_shot_tick:
			var direction: Vector2 = player_facing if aim != Vector2.ZERO else _aim_at_enemy(player_position)
			if _fire(player_position, direction, Faction.PLAYER):
				player_facing = direction
				fired = direction
				next_shot_tick = tick + maxi(1, roundi(Tape.TICKS_PER_SECOND / settings.shots_per_second))
		tape.step(tick, player_position, fired, settings.copy_count, delay_ticks, _echo_bonus_copies())
		for index: int in range(tape.shot_directions.size()):
			var origin: Vector2 = tape.shot_positions[index]
			var direction: Vector2 = tape.shot_directions[index]
			if tape.mode == Tape.Mode.RETARGET:
				direction = _aim_at_enemy(origin)
			_fire(origin, direction, Faction.ECHO, tape.shot_slots[index])
	_update_projectiles()
	_collect_crystals()
	if experience > before_experience:
		combat_effect.emit(&"experience")
	if health < before_health:
		combat_effect.emit(&"damage")
	if ability_count > before_ability:
		if fighter == Fighter.Kind.KNOX:
			combat_effect.emit(&"avalanche")
		elif fighter == Fighter.Kind.ROXY:
			combat_effect.emit(&"slingshot" if variant == Roxy.Mode.SLINGSHOT else &"chain")
	is_dead = health <= 0
	if is_dead and ((fighter == Fighter.Kind.KNOX and variant == Knox.PILE_UP) \
			or (fighter == Fighter.Kind.ROXY and variant == Roxy.Mode.CLOTHESLINE)):
		_reset_ability()
	tick += 1

func _echo_bonus_copies() -> int:
	return 0

func _start_wave(number: int) -> void:
	wave = number
	wave_remaining = roundi((6 + wave * 4) * settings.enemy_density)
	next_spawn_tick = tick
	next_wave_tick = -1

func _update_wave() -> void:
	if not spawns_enabled:
		return
	if wave_remaining > 0 and tick >= next_spawn_tick:
		var inset := field.grow(-8.0)
		var side: int = rng.randi_range(0, 3)
		var fraction: float = rng.randf()
		var spawn: Vector2
		match side:
			0: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.position.y)
			1: spawn = Vector2(inset.end.x, lerpf(inset.position.y, inset.end.y, fraction))
			2: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.end.y)
			_: spawn = Vector2(inset.position.x, lerpf(inset.position.y, inset.end.y, fraction))
		add_enemy(spawn, rng.randf() < minf(0.20 + wave * 0.045, 0.5))
		wave_remaining -= 1
		var interval: float = Tape.TICKS_PER_SECOND / (settings.spawns_per_second * (1.0 + wave * 0.08))
		next_spawn_tick = tick + maxi(1, roundi(interval))
	if wave_remaining == 0 and (enemies.is_empty() or tick >= next_spawn_tick + 15 * Tape.TICKS_PER_SECOND):
		if next_wave_tick < 0:
			next_wave_tick = tick + 90
		if tick >= next_wave_tick:
			_start_wave(wave + 1)

func add_enemy(position: Vector2, is_ranged: bool) -> void:
	var enemy := Enemy.new()
	enemy.position = position
	enemy.is_ranged = is_ranged
	enemy.health = (2 if is_ranged else 1) + mini(int((wave - 1) / 4.0), 6)
	enemy.shot_tick = tick + rng.randi_range(40, 100)
	enemies.append(enemy)

func _clear_grid() -> void:
	for index: int in occupied_cells:
		grid[index].clear()
	occupied_cells.clear()

func _update_enemies(check_contacts: bool = true) -> void:
	_clear_grid()
	var tracks_sweeps: bool = fighter == Fighter.Kind.ROXY
	for enemy: Enemy in enemies:
		if enemy.health <= 0 or enemy.is_captured:
			continue
		if tracks_sweeps:
			enemy.previous_position = enemy.position
		var offset: Vector2 = player_position - enemy.position
		var distance_squared: float = offset.length_squared()
		var direction: Vector2 = offset.normalized()
		var speed: float = (36.0 if enemy.is_ranged else 52.0) + minf(wave * 2.0, 42.0)
		if enemy.knockback != Vector2.ZERO:
			enemy.previous_position = enemy.position
			enemy.position += enemy.knockback * STEP_SECONDS
			enemy.knockback = enemy.knockback.move_toward(Vector2.ZERO, 700.0 * STEP_SECONDS)
		else:
			_move_enemy(enemy, direction, distance_squared, speed)
		if enemy.health <= 0:
			continue
		var bounded: Vector2 = enemy.position.clamp(field.position + Vector2.ONE * 7, field.end - Vector2.ONE * 7)
		enemy.hit_wall = enemy.flight_ticks > 0 and bounded != enemy.position
		enemy.position = bounded
		if enemy.is_ranged and enemy.flight_ticks == 0 and tick >= enemy.shot_tick and distance_squared < 200.0 * 200.0:
			_fire(enemy.position, direction, Faction.HOSTILE)
			enemy.shot_tick = tick + maxi(35, 100 - wave * 4)
		if enemy.hit_ticks > 0:
			enemy.hit_ticks -= 1
		if check_contacts and enemy.position.distance_squared_to(player_position) <= 14.0 * 14.0:
			_hurt_player(1)
		var cell: int = int(enemy.position.x / GRID_SIZE) + grid_columns * int(enemy.position.y / GRID_SIZE)
		if grid[cell].is_empty():
			occupied_cells.append(cell)
		grid[cell].append(enemy)

func _move_enemy(enemy: Enemy, direction: Vector2, distance_squared: float, speed: float) -> void:
	if not enemy.is_ranged or distance_squared > 108.0 * 108.0:
		enemy.position += direction * speed * STEP_SECONDS
	elif distance_squared < 76.0 * 76.0:
		enemy.position -= direction * speed * STEP_SECONDS

func _on_enemy_killed(_enemy: Enemy) -> void:
	pass

func _ability_direction(move: Vector2, aim: Vector2) -> Vector2:
	if aim != Vector2.ZERO:
		return aim.normalized()
	if move != Vector2.ZERO:
		return move.normalized()
	return player_facing

func _knox_attacks(old_position: Vector2, is_dashing: bool, radius: float, damage: int, protection: int) -> void:
	var travel: Vector2 = player_position - old_position
	var direction: Vector2 = travel.normalized() if travel != Vector2.ZERO else knox.dash_direction
	var ram_threshold: float = Knox.DOMINO_CHARGE if variant == 2 else Knox.RAM_CHARGE
	var full_step: float = settings.player_speed * Knox.SPEED_FACTOR * STEP_SECONDS
	var can_ram: bool = (variant == 0 or variant == 2) and knox.can_ram(ram_threshold, travel, full_step)
	if radius > 0.0:
		_show_effect(radius)
		ability_count += 1
		for enemy: Enemy in enemies:
			var offset: Vector2 = enemy.position - player_position
			if offset.length_squared() <= radius * radius:
				_knock_enemy(enemy, offset.normalized(), damage, 195.0, protection)
	elif is_dashing or can_ram:
		var ram_hits: int = 0
		var ram_damage: int = 2 + roundi(knox.charge * 3)
		for enemy: Enemy in enemies:
			if enemy.health <= 0 or enemy.flight_ticks > 0:
				continue
			if (enemy.position - old_position).dot(direction) < 0.0:
				continue
			if _hit_fraction(old_position, player_position, enemy.position, 17.0) > 1.0:
				continue
			if is_dashing:
				if enemy.last_dash_tick != knox.dash_start_tick:
					enemy.last_dash_tick = knox.dash_start_tick
					_knock_enemy(enemy, direction, knox.attack_force)
					_show_effect(24.0)
				continue
			if enemy.next_ram_tick > tick:
				continue
			enemy.next_ram_tick = tick + 25
			ram_hits += 1
			if variant == 2 and flying_enemies.size() < MAX_FLYING_ENEMIES:
				enemy.knockback = direction * (280.0 + knox.charge * 165.0)
				enemy.flight_ticks = 24
				enemy.hit_ticks = 8
				flying_enemies.append(enemy)
				ability_hits += 1
				shield_ticks = maxi(shield_ticks, KNOX_SHIELD_TICKS)
			else:
				_knock_enemy(enemy, direction, ram_damage)
		if ram_hits > 0:
			ability_count += 1
			knox.charge = maxf(0.0, knox.charge - (0.10 if variant == 2 else 0.045))
			_show_effect(25.0)
	_update_flying_enemies()
	_check_player_contacts()

func _update_pile(old_position: Vector2, move: Vector2) -> void:
	var travel: Vector2 = player_position - old_position
	var direction: Vector2 = travel.normalized()
	var full_step: float = settings.player_speed * Knox.SPEED_FACTOR * STEP_SECONDS
	var can_catch: bool = knox.can_ram(Knox.PILE_CHARGE, travel, full_step)
	if knox.pile_phase == Knox.PilePhase.PUSHING:
		if move == Vector2.ZERO or move.normalized().dot(knox.pile_direction) < 0.57:
			knox.pile_phase = Knox.PilePhase.ROLLING
			knox.pile_roll_age = 0
			knox.redirect_after = tick + Knox.PILE_REDIRECT_TICKS
			ability_count += 1
			_show_effect(34.0, knox.pile_position)

	if knox.pile_phase == Knox.PilePhase.FREE:
		if not can_catch:
			return
		var nose: Vector2 = player_position + direction * 13.0
		_gather_pile(old_position, nose, 15.0, direction)
		if pile_enemies.is_empty():
			return
		knox.pile_phase = Knox.PilePhase.PUSHING
		knox.pile_direction = direction
		knox.pile_position = player_position

	var previous: Vector2 = knox.pile_position
	var radius: float = knox.pile_radius(pile_enemies.size())
	var destination: Vector2
	if knox.pile_phase == Knox.PilePhase.PUSHING:
		destination = player_position + knox.pile_direction * Knox.PILE_OFFSET
	else:
		var approach: Vector2 = (previous - old_position).normalized()
		if tick >= knox.redirect_after and travel.length() >= full_step * 0.45 \
				and direction.dot(approach) > 0.53 and absf(approach.dot(knox.pile_direction)) < 0.73 \
				and absf(direction.dot(knox.pile_direction)) < 0.80 \
				and _hit_fraction(old_position, player_position, previous, radius + 10.0) <= 1.0:
			knox.pile_direction = direction
			knox.pile_roll_age = 0
			knox.redirect_after = tick + Knox.PILE_REDIRECT_TICKS
			ability_count += 1
			_show_effect(radius + 14.0, previous)
		# Knox can overtake a rolling pile to reach its flank.
		var coast: float = minf(1.0, float(knox.pile_roll_age) / Knox.PILE_COAST_TICKS)
		var speed_ratio: float = lerpf(Knox.PILE_START_SPEED_FACTOR, Knox.PILE_END_SPEED_FACTOR, coast)
		destination = previous + knox.pile_direction * settings.player_speed * Knox.SPEED_FACTOR * speed_ratio * STEP_SECONDS
		knox.pile_roll_age = mini(knox.pile_roll_age + 1, Knox.PILE_COAST_TICKS)

	var border: Rect2 = field.grow(-radius)
	knox.pile_position = destination.clamp(border.position, border.end)
	_gather_pile(previous, knox.pile_position, radius, Vector2.ZERO)
	_position_pile()
	var hit_wall: bool = (destination - knox.pile_position).dot(knox.pile_direction) > 0.01
	if hit_wall:
		_impact_pile(radius)

func _gather_pile(start: Vector2, end: Vector2, radius: float, frontal: Vector2) -> void:
	var first: Vector2i = _grid_cell(start.min(end) - Vector2.ONE * radius)
	var last: Vector2i = _grid_cell(start.max(end) + Vector2.ONE * radius)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			for enemy: Enemy in grid[row * grid_columns + column]:
				if pile_enemies.size() >= Knox.MAX_PILE_ENEMIES:
					return
				if enemy.health <= 0 or enemy.is_captured:
					continue
				if frontal != Vector2.ZERO and (enemy.position - start).dot(frontal) < 0.0:
					continue
				if _hit_fraction(start, end, enemy.position, radius) <= 1.0:
					_capture(enemy, pile_enemies)

func _position_pile() -> void:
	var bounds: Rect2 = field.grow(-ENEMY_RADIUS)
	for index: int in range(pile_enemies.size()):
		var enemy: Enemy = pile_enemies[index]
		var offset: Vector2 = Vector2.from_angle(index * 2.4) * sqrt(float(index)) * 6.5
		var slot: Vector2 = knox.pile_position + offset
		enemy.position = enemy.position.move_toward(slot.clamp(bounds.position, bounds.end), 9.0)

func _impact_pile(radius: float) -> void:
	for enemy: Enemy in pile_enemies:
		_knock_enemy(enemy, knox.pile_direction, enemy.health, 0.0)
	_release_captives(pile_enemies)
	var impact_radius: float = radius + 19.0
	var center: Vector2 = knox.pile_position
	var first: Vector2i = _grid_cell(center - Vector2.ONE * impact_radius)
	var last: Vector2i = _grid_cell(center + Vector2.ONE * impact_radius)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			for enemy: Enemy in grid[row * grid_columns + column]:
				if enemy.position.distance_squared_to(center) <= impact_radius * impact_radius:
					_knock_enemy(enemy, (enemy.position - center).normalized(), 4)
	_show_effect(impact_radius + 12.0, center)
	knox.pile_phase = Knox.PilePhase.FREE

func _capture(enemy: Enemy, captives: Array[Enemy]) -> void:
	enemy.is_captured = true
	enemy.knockback = Vector2.ZERO
	enemy.hit_ticks = 0
	captives.append(enemy)

func _check_player_contacts() -> void:
	for enemy: Enemy in enemies:
		if enemy.health > 0 and not enemy.is_captured and enemy.flight_ticks == 0 \
				and enemy.position.distance_squared_to(player_position) <= 14.0 * 14.0:
			_hurt_player(1)
			break

func _knock_enemy(enemy: Enemy, direction: Vector2, damage: int, force: float = 195.0, protection: int = KNOX_SHIELD_TICKS) -> void:
	if enemy.health <= 0:
		return
	ability_hits += 1
	combat_effect.emit(&"hit")
	enemy.health -= damage
	enemy.hit_ticks = 8
	enemy.knockback = direction * force
	shield_ticks = maxi(shield_ticks, protection)

func _update_flying_enemies() -> void:
	var survivors: int = 0
	for enemy: Enemy in flying_enemies:
		if enemy.health <= 0:
			continue
		enemy.flight_ticks -= 1
		var target: Enemy
		if enemy.flight_ticks < 23:
			var previous_position: Vector2 = enemy.previous_position
			target = _find_hit(previous_position, enemy.position, enemy)
		if target != null:
			_knock_enemy(target, enemy.knockback.normalized(), 4)
			enemy.health = 0
			_show_effect(28.0, enemy.position)
		elif enemy.hit_wall:
			_knock_enemy(enemy, Vector2.ZERO, enemy.health)
			_show_effect(28.0, enemy.position)
		elif enemy.flight_ticks <= 0 or enemy.knockback == Vector2.ZERO:
			enemy.health = 0
		else:
			flying_enemies[survivors] = enemy
			survivors += 1
	flying_enemies.resize(survivors)

func _show_effect(radius: float, origin: Vector2 = Vector2.INF) -> void:
	effect_origin = player_position if origin == Vector2.INF else origin
	effect_radius = radius
	effect_ticks = 16

func _roxy_attacks(old_position: Vector2, move: Vector2, aim: Vector2, ability_pressed: bool) -> void:
	if variant == Roxy.Mode.SLINGSHOT and ability_pressed and roxy.action(_ability_direction(move, aim)):
		ability_count += 1
	roxy.step(player_position, player_position - old_position, settings.player_speed, STEP_SECONDS, tick, variant, field)
	if variant == Roxy.Mode.CLOTHESLINE:
		_update_clothesline(old_position)
	else:
		for ball: Roxy.Ball in roxy.balls:
			_sweep_ball(ball)
	_check_player_contacts()

func _update_clothesline(old_position: Vector2) -> void:
	var ball: Roxy.Ball = roxy.balls[0]
	if roxy.chain_caught_up:
		for enemy: Enemy in chain_enemies:
			_knock_enemy(enemy, (enemy.position - player_position).normalized(), _chain_reel_damage(enemy), 0.0, 16)
		if not chain_enemies.is_empty():
			_show_effect(34.0)
		_release_captives(chain_enemies)
		return
	match roxy.chain_phase:
		Roxy.ChainPhase.FREE:
			_sweep_ball(ball)
		Roxy.ChainPhase.ANCHORED:
			_sweep_chain(old_position, ball.position)
			_position_chain_enemies(ball.position)
		Roxy.ChainPhase.REELING:
			_position_chain_enemies(ball.position)

func _chain_reel_damage(enemy: Enemy) -> int:
	return enemy.health

func _position_chain_enemies(pivot: Vector2) -> void:
	var arm: Vector2 = player_position - pivot
	var flank: Vector2 = arm.normalized().orthogonal()
	var bounds: Rect2 = field.grow(-ENEMY_RADIUS)
	for index: int in range(chain_enemies.size()):
		var fraction: float = (index + 1.0) / (chain_enemies.size() + 1.0)
		var offset: Vector2 = flank * (-4.0 if index % 2 == 0 else 4.0)
		var slot: Vector2 = pivot + arm * fraction + offset
		var enemy: Enemy = chain_enemies[index]
		enemy.position = enemy.position.move_toward(slot.clamp(bounds.position, bounds.end), 9.0)

func _sweep_chain(old_position: Vector2, pivot: Vector2) -> void:
	# The grid holds enemy end positions. Include enemy travel before the relative sweep.
	var margin := Vector2.ONE * (ENEMY_RADIUS + 6.0)
	var first: Vector2i = _grid_cell(old_position.min(player_position).min(pivot) - margin)
	var last: Vector2i = _grid_cell(old_position.max(player_position).max(pivot) + margin)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			for enemy: Enemy in grid[row * grid_columns + column]:
				if chain_enemies.size() >= Roxy.MAX_CHAIN_ENEMIES:
					return
				if enemy.health <= 0 or enemy.is_captured or tick < enemy.capture_protected_until:
					continue
				if _crosses_chain(old_position, pivot, enemy):
					_capture(enemy, chain_enemies)

func _crosses_chain(old_position: Vector2, pivot: Vector2, enemy: Enemy) -> bool:
	# Sweep in enemy-relative space so stationary rope also catches moving enemies.
	var old_pivot: Vector2 = pivot - enemy.previous_position
	var old_end: Vector2 = old_position - enemy.previous_position
	var new_pivot: Vector2 = pivot - enemy.position
	var new_end: Vector2 = player_position - enemy.position
	var radius: float = ENEMY_RADIUS + 2.0
	return _hit_fraction(old_pivot, old_end, Vector2.ZERO, radius) <= 1.0 \
		or _hit_fraction(new_pivot, new_end, Vector2.ZERO, radius) <= 1.0 \
		or _hit_fraction(old_end, new_end, Vector2.ZERO, radius) <= 1.0 \
		or _hit_fraction(old_pivot, new_pivot, Vector2.ZERO, radius) <= 1.0 \
		or _inside_chain_triangle(old_pivot, old_end, new_end) \
		or _inside_chain_triangle(old_pivot, new_end, new_pivot)

func _inside_chain_triangle(a: Vector2, b: Vector2, c: Vector2) -> bool:
	if absf((b - a).cross(c - a)) <= 0.001:
		return false
	var ab: float = a.cross(b)
	var bc: float = b.cross(c)
	var ca: float = c.cross(a)
	return (ab >= 0.0 and bc >= 0.0 and ca >= 0.0) or (ab <= 0.0 and bc <= 0.0 and ca <= 0.0)

func _sweep_ball(ball: Roxy.Ball) -> void:
	var hit_radius: float = _ball_radius(ball) + ENEMY_RADIUS
	var overlap_squared: float = hit_radius * hit_radius
	var origin: Vector2 = ball.previous_position
	var end: Vector2 = ball.position
	# Enemies are indexed at the end of their step. Include the maximum shove travel.
	var margin: Vector2 = Vector2.ONE * (hit_radius + 4.0)
	var floor_bound: Vector2 = origin.min(end) - margin
	var ceiling_bound: Vector2 = origin.max(end) + margin
	var first_cell: Vector2i = _grid_cell(floor_bound)
	var last_cell: Vector2i = _grid_cell(ceiling_bound)
	var next_contacts: Dictionary[RefCounted, bool]
	var damage: int = _ball_damage(ball)
	for row: int in range(first_cell.y, last_cell.y + 1):
		for column: int in range(first_cell.x, last_cell.x + 1):
			for enemy: Enemy in grid[row * grid_columns + column]:
				if enemy.health <= 0 or enemy.is_captured:
					continue
				var relative_end: Vector2 = end - enemy.position
				var overlaps: bool = relative_end.length_squared() <= overlap_squared
				if ball.contacts.has(enemy):
					if overlaps:
						next_contacts[enemy] = true
					continue
				if ball.swing_speed < 47.0 or tick < enemy.next_ball_hit_tick:
					continue
				var relative_start: Vector2 = origin - enemy.previous_position
				if _hit_fraction(relative_start, relative_end, Vector2.ZERO, hit_radius) > 1.0:
					continue
				var direction: Vector2 = (end - origin).normalized()
				_knock_enemy(enemy, direction, damage, minf(210.0, 75.0 + ball.swing_speed * 0.31 + roxy.combo * 8.0), 16)
				enemy.next_ball_hit_tick = tick + 12
				if overlaps:
					next_contacts[enemy] = true
				roxy.register_hit(variant, tick)
				_show_effect(24.0, enemy.position)
	ball.contacts = next_contacts

func _ball_radius(_ball: Roxy.Ball) -> float:
	return Roxy.BALL_RADIUS

func _ball_damage(ball: Roxy.Ball) -> int:
	return 2 + floori(ball.swing_speed / 210.0) + floori(roxy.combo / 2.0)

func _grid_cell(position: Vector2) -> Vector2i:
	return Vector2i(clampi(int(position.x / GRID_SIZE), 0, grid_columns - 1),
		clampi(int(position.y / GRID_SIZE), 0, grid_rows - 1))

func _aim_at_enemy(origin: Vector2) -> Vector2:
	var closest: float = INF
	var direction: Vector2 = Vector2.ZERO
	for enemy: Enemy in enemies:
		if enemy.health <= 0 or enemy.flight_ticks > 0:
			continue
		var offset: Vector2 = enemy.position - origin
		var squared: float = offset.length_squared()
		if squared < closest:
			closest = squared
			direction = offset
	return direction.normalized() if direction != Vector2.ZERO or closest == INF else player_facing

func _fire(position: Vector2, direction: Vector2, faction: Faction, copy_slot: int = -1) -> bool:
	if direction == Vector2.ZERO:
		return false
	var speed: float = 121.0 if faction == Faction.HOSTILE else settings.projectile_speed
	var damage: int = 1 if faction == Faction.HOSTILE else settings.damage
	add_projectile(position, direction * speed, faction, damage)
	projectiles.back().weapon_damage_units = _weapon_damage_units(faction, copy_slot)
	if faction != Faction.HOSTILE:
		combat_effect.emit(&"shot" if faction == Faction.PLAYER else &"echo")
	return true

func _weapon_damage_units(_faction: Faction, _copy_slot: int) -> int:
	return 0

func add_projectile(position: Vector2, velocity: Vector2, faction: Faction, damage: int) -> void:
	var projectile := Projectile.new()
	projectile.position = position
	projectile.velocity = velocity
	projectile.faction = faction
	projectile.damage = damage
	projectiles.append(projectile)

func _update_projectiles() -> void:
	var survivors: int = 0
	var boundary: Rect2 = field.grow(2.0)
	for projectile: Projectile in projectiles:
		var origin: Vector2 = projectile.position
		var end: Vector2 = origin + projectile.velocity * STEP_SECONDS
		var did_hit: bool = false
		if projectile.faction == Faction.HOSTILE:
			if _hit_fraction(origin, end, player_position, 9.0) <= 1.0:
				_hurt_player(projectile.damage)
				did_hit = true
		else:
			var enemy: Enemy = _find_hit(origin, end)
			if enemy != null:
				_hit_enemy_with_projectile(enemy, projectile)
				did_hit = true
		if not did_hit and boundary.has_point(end):
			projectile.position = end
			projectiles[survivors] = projectile
			survivors += 1
	projectiles.resize(survivors)
	_remove_defeated_enemies()

func _hit_enemy_with_projectile(enemy: Enemy, projectile: Projectile) -> void:
	enemy.health -= projectile.damage
	enemy.hit_ticks = 5
	combat_effect.emit(&"hit")

func _grants_kill_reward(_enemy: Enemy) -> bool:
	return true

func _remove_defeated_enemies() -> void:
	var survivors: int = 0
	for enemy: Enemy in enemies:
		if enemy.health <= 0:
			if _grants_kill_reward(enemy):
				crystals.append(enemy.position)
				kills += 1
			_on_enemy_killed(enemy)
		else:
			enemies[survivors] = enemy
			survivors += 1
	enemies.resize(survivors)

func _find_hit(origin: Vector2, end: Vector2, ignored: Enemy = null) -> Enemy:
	var radius: float = ENEMY_RADIUS if ignored == null else ENEMY_RADIUS * 2.0
	var floor_bound := origin.min(end) - Vector2.ONE * radius
	var ceiling_bound := origin.max(end) + Vector2.ONE * radius
	var first_column: int = maxi(0, int(floor_bound.x / GRID_SIZE))
	var last_column: int = mini(grid_columns - 1, int(ceiling_bound.x / GRID_SIZE))
	var first_row: int = maxi(0, int(floor_bound.y / GRID_SIZE))
	var last_row: int = mini(grid_rows - 1, int(ceiling_bound.y / GRID_SIZE))
	var result: Enemy
	var best: float = 2.0
	for row: int in range(first_row, last_row + 1):
		for column: int in range(first_column, last_column + 1):
			for enemy: Enemy in grid[row * grid_columns + column]:
				if enemy.health <= 0 or enemy.is_captured or enemy == ignored or enemy.flight_ticks > 0:
					continue
				var position: Vector2 = enemy.position
				if position.x < floor_bound.x or position.x > ceiling_bound.x \
						or position.y < floor_bound.y or position.y > ceiling_bound.y:
					continue
				var fraction: float = _hit_fraction(origin, end, position, radius)
				if fraction == 0.0:
					return enemy
				if fraction < best:
					best = fraction
					result = enemy
	return result

func _hit_fraction(origin: Vector2, end: Vector2, center: Vector2, radius: float) -> float:
	var offset: Vector2 = origin - center
	var distance: float = offset.length_squared() - radius * radius
	if distance <= 0.0:
		return 0.0
	var travel: Vector2 = end - origin
	var travel_squared: float = travel.length_squared()
	var approach: float = offset.dot(travel)
	var discriminant: float = approach * approach - travel_squared * distance
	if travel_squared == 0.0 or approach >= 0.0 or discriminant < 0.0:
		return 2.0
	var entry: float = (-approach - sqrt(discriminant)) / travel_squared
	return entry if entry <= 1.0 else 2.0

func _hurt_player(amount: int) -> void:
	if hit_ticks == 0 and shield_ticks == 0:
		if fighter == Fighter.Kind.KNOX and variant == 4:
			knox.counter_hits = mini(3, knox.counter_hits + 1)
		health = maxi(0, health - amount)
		hit_ticks = 35

func _collect_crystals() -> void:
	var survivors: int = 0
	for position: Vector2 in crystals:
		if position.distance_squared_to(player_position) <= 15.0 * 15.0:
			experience += 1
		else:
			crystals[survivors] = position
			survivors += 1
	crystals.resize(survivors)
