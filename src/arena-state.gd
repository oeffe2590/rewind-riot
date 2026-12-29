extends RefCounted

const Settings = preload("res://src/arena-settings.gd")
const Tape = preload("res://src/echo-tape.gd")
const Fighter = preload("res://src/fighter.gd")
const Knox = preload("res://src/knox.gd")
const Jinx = preload("res://src/jinx.gd")
const FIELD := Rect2(16, 52, 608, 258)
const STEP_SECONDS: float = 1.0 / 60.0
const GRID_SIZE: int = 32
const GRID_COLUMNS: int = 20
const GRID_ROWS: int = 11
const ENEMY_RADIUS: float = 7.0
const MAX_FLYING_ENEMIES: int = 4

enum Faction { PLAYER, ECHO, HOSTILE, ABILITY }

class Enemy:
	var position: Vector2
	var is_ranged: bool
	var health: int
	var shot_tick: int
	var hit_ticks: int = 0
	var knockback: Vector2
	var flight_ticks: int
	var previous_position: Vector2
	var last_dash_tick: int = -1
	var next_ram_tick: int
	var hit_wall: bool
	var was_stolen: bool

class Projectile:
	var position: Vector2
	var velocity: Vector2
	var faction: Faction
	var damage: int

var settings: Settings
var tape := Tape.new()
var fighter: Fighter.Kind
var variant: int
var max_health: int
var knox := Knox.new()
var jinx := Jinx.new()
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
	for index: int in range(GRID_COLUMNS * GRID_ROWS):
		grid.append([])

func reset(next_settings: Settings, mode: int, next_fighter: Fighter.Kind = Fighter.Kind.ECHO) -> void:
	settings = next_settings
	fighter = next_fighter
	variant = mode
	max_health = settings.max_health
	match fighter:
		Fighter.Kind.KNOX: max_health += 2
		Fighter.Kind.JINX: max_health = maxi(1, max_health - 2)
	rng.seed = settings.seed_value
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	_reset_ability()
	ability_count = 0
	ability_hits = 0
	jinx.steal_count = 0
	player_position = FIELD.get_center()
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
		if projectile.faction != Faction.ECHO and projectile.faction != Faction.ABILITY:
			projectiles[survivors] = projectile
			survivors += 1
	projectiles.resize(survivors)

func _reset_ability() -> void:
	tape.reset(variant as Tape.Mode if fighter == Fighter.Kind.ECHO else Tape.Mode.SOLO)
	knox.reset()
	jinx.reset()
	flying_enemies.clear()
	effect_ticks = 0
	shield_ticks = 0
	if fighter == Fighter.Kind.KNOX:
		for enemy: Enemy in enemies:
			enemy.knockback = Vector2.ZERO
			enemy.flight_ticks = 0
			enemy.last_dash_tick = -1
			enemy.next_ram_tick = 0

func step(move: Vector2, aim: Vector2, ability_pressed: bool = false) -> void:
	if is_dead:
		return
	var delay_ticks: int = roundi(settings.delay_seconds * Tape.TICKS_PER_SECOND)
	if fighter == Fighter.Kind.ECHO and ability_pressed:
		tape.action(tick, settings.copy_count, delay_ticks)
	if hit_ticks > 0:
		hit_ticks -= 1
	var old_position: Vector2 = player_position
	if fighter != Fighter.Kind.ECHO:
		shield_ticks = maxi(0, shield_ticks - 1)
		effect_ticks = maxi(0, effect_ticks - 1)
	var knox_attacking: bool = false
	var pulse_radius: float = 0.0
	var pulse_damage: int = 0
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
					knox.counter_hits = 0
					knox.charge = 0.0
					knox.recovery_ticks = 21
		knox_attacking = knox.dash_ticks > 0
		if pulse_radius == 0.0 or variant == 4:
			player_position += knox.move(move, settings.player_speed * Knox.SPEED_FACTOR, STEP_SECONDS)
	else:
		var speed: float = settings.player_speed
		if fighter == Fighter.Kind.JINX:
			speed *= 1.24
			if jinx.active_morph(tick) == Jinx.Power.PULSE:
				speed *= 1.21
		player_position += move.limit_length() * speed * STEP_SECONDS
	player_position = player_position.clamp(FIELD.position + Vector2.ONE * 9, FIELD.end - Vector2.ONE * 9)
	if fighter == Fighter.Kind.KNOX and pulse_radius == 0.0 and not knox_attacking:
		knox.charge_travel(player_position.distance_to(old_position), settings.player_speed * Knox.SPEED_FACTOR, STEP_SECONDS)
	if fighter == Fighter.Kind.KNOX and player_position != old_position:
		player_facing = (player_position - old_position).normalized()
	elif aim != Vector2.ZERO:
		player_facing = aim.normalized()
	_update_wave()
	if fighter == Fighter.Kind.KNOX:
		_update_enemies(false)
		_knox_attacks(old_position, knox_attacking, pulse_radius, pulse_damage)
	else:
		_update_enemies()
		if fighter == Fighter.Kind.JINX and health > 0:
			_jinx_actions(old_position, aim, ability_pressed)
	var fired: Vector2 = Vector2.ZERO
	if fighter != Fighter.Kind.KNOX and tick >= next_shot_tick:
		var approach: Vector2 = move.normalized() if _can_reserve_target() else Vector2.ZERO
		var direction: Vector2 = player_facing if aim != Vector2.ZERO else _aim_at_enemy(player_position, approach)
		var is_jinx: bool = fighter == Fighter.Kind.JINX
		var is_fan: bool = is_jinx and jinx.active_morph(tick) == Jinx.Power.FAN
		var is_boosted: bool = is_jinx and tick < jinx.buff_until
		var faction: Faction = Faction.ABILITY if is_fan or is_boosted else Faction.PLAYER
		if _fire(player_position, direction, faction, settings.damage * 2 if is_boosted else 0):
			player_facing = direction
			fired = direction
			var rate: float = settings.shots_per_second
			if is_fan:
				rate *= 1.6
				_fire(player_position, direction.rotated(-0.15), Faction.ABILITY)
				_fire(player_position, direction.rotated(0.15), Faction.ABILITY)
			next_shot_tick = tick + maxi(1, roundi(Tape.TICKS_PER_SECOND / rate))
	if fighter == Fighter.Kind.ECHO:
		tape.step(tick, player_position, fired, settings.copy_count, delay_ticks)
		for index: int in range(tape.shot_directions.size()):
			var origin: Vector2 = tape.shot_positions[index]
			var direction: Vector2 = tape.shot_directions[index]
			if tape.mode == Tape.Mode.RETARGET:
				direction = _aim_at_enemy(origin)
			_fire(origin, direction, Faction.ECHO)
	_update_projectiles()
	_collect_crystals()
	is_dead = health <= 0
	tick += 1

func _start_wave(number: int) -> void:
	wave = number
	wave_remaining = roundi((6 + wave * 4) * settings.enemy_density)
	next_spawn_tick = tick
	next_wave_tick = -1

func _update_wave() -> void:
	if not spawns_enabled:
		return
	if wave_remaining > 0 and tick >= next_spawn_tick:
		var inset := FIELD.grow(-8.0)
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
	for enemy: Enemy in enemies:
		var offset: Vector2 = player_position - enemy.position
		var distance_squared: float = offset.length_squared()
		var direction: Vector2 = offset.normalized()
		var speed: float = (36.0 if enemy.is_ranged else 52.0) + minf(wave * 2.0, 42.0)
		if enemy.knockback != Vector2.ZERO:
			enemy.previous_position = enemy.position
			enemy.position += enemy.knockback * STEP_SECONDS
			enemy.knockback = enemy.knockback.move_toward(Vector2.ZERO, 700.0 * STEP_SECONDS)
		elif not enemy.is_ranged or distance_squared > 108.0 * 108.0:
			enemy.position += direction * speed * STEP_SECONDS
		elif distance_squared < 76.0 * 76.0:
			enemy.position -= direction * speed * STEP_SECONDS
		var bounded: Vector2 = enemy.position.clamp(FIELD.position + Vector2.ONE * 7, FIELD.end - Vector2.ONE * 7)
		enemy.hit_wall = enemy.flight_ticks > 0 and bounded != enemy.position
		enemy.position = bounded
		if enemy.is_ranged and tick >= enemy.shot_tick and distance_squared < 200.0 * 200.0:
			_fire(enemy.position, direction, Faction.HOSTILE)
			enemy.shot_tick = tick + maxi(35, 100 - wave * 4)
		if enemy.hit_ticks > 0:
			enemy.hit_ticks -= 1
		if check_contacts and enemy.position.distance_squared_to(player_position) <= 14.0 * 14.0:
			_hurt_player(1)
		var cell: int = int(enemy.position.x / GRID_SIZE) + GRID_COLUMNS * int(enemy.position.y / GRID_SIZE)
		if grid[cell].is_empty():
			occupied_cells.append(cell)
		grid[cell].append(enemy)

func _ability_direction(move: Vector2, aim: Vector2) -> Vector2:
	if aim != Vector2.ZERO:
		return aim.normalized()
	if move != Vector2.ZERO:
		return move.normalized()
	return player_facing

func _knox_attacks(old_position: Vector2, is_dashing: bool, radius: float, damage: int) -> void:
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
				_knock_enemy(enemy, offset.normalized(), damage)
	elif is_dashing or can_ram:
		var ram_hits: int = 0
		var ram_damage: int = 2 + roundi(knox.charge * 3)
		for enemy: Enemy in enemies:
			if enemy.health <= 0 or enemy.flight_ticks > 0:
				continue
			if _hit_fraction(old_position, player_position, enemy.position, 17.0) > 1.0:
				continue
			if is_dashing:
				if enemy.last_dash_tick != knox.dash_start_tick:
					enemy.last_dash_tick = knox.dash_start_tick
					_knock_enemy(enemy, direction, knox.attack_force)
					_show_effect(24.0)
				continue
			if enemy.next_ram_tick > tick or (enemy.position - old_position).dot(direction) < 0.0:
				continue
			enemy.next_ram_tick = tick + 25
			ram_hits += 1
			if variant == 2 and flying_enemies.size() < MAX_FLYING_ENEMIES:
				enemy.knockback = direction * (280.0 + knox.charge * 165.0)
				enemy.flight_ticks = 24
				enemy.hit_ticks = 8
				flying_enemies.append(enemy)
				ability_hits += 1
				shield_ticks = maxi(shield_ticks, 26)
			else:
				_knock_enemy(enemy, direction, ram_damage)
		if ram_hits > 0:
			ability_count += 1
			knox.charge = maxf(0.0, knox.charge - (0.10 if variant == 2 else 0.045))
			_show_effect(25.0)
	_update_flying_enemies()
	for enemy: Enemy in enemies:
		if enemy.health > 0 and enemy.flight_ticks == 0 and enemy.position.distance_squared_to(player_position) <= 14.0 * 14.0:
			_hurt_player(1)
			break

func _knock_enemy(enemy: Enemy, direction: Vector2, damage: int) -> void:
	if enemy.health <= 0:
		return
	ability_hits += 1
	enemy.health -= damage
	enemy.hit_ticks = 8
	enemy.knockback = direction * 195.0
	shield_ticks = maxi(shield_ticks, 26)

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

func _jinx_actions(old_position: Vector2, aim: Vector2, ability_pressed: bool) -> void:
	var pulse_count: int = 0
	var fan_count: int = 0
	if variant == 4:
		if ability_pressed and tick >= jinx.recharge_tick:
			var radius: float = settings.jinx_steal_radius + Jinx.GROUP_RADIUS_BONUS
			for enemy: Enemy in enemies:
				if enemy.health <= 0 or enemy.was_stolen:
					continue
				if enemy.position.distance_squared_to(player_position) > radius * radius:
					continue
				if enemy.is_ranged and fan_count < 3:
					fan_count += 1
					_mark_stolen(enemy)
				elif not enemy.is_ranged and pulse_count < 3:
					pulse_count += 1
					_mark_stolen(enemy)
			if pulse_count + fan_count > 0:
				jinx.recharge_tick = tick + Jinx.GROUP_COOLDOWN
				_use_jinx_loot(aim, pulse_count, fan_count, radius)
		return

	var limit: int = jinx.capacity(variant)
	if jinx.loot.size() < limit and player_position != old_position:
		for enemy: Enemy in enemies:
			if enemy.health <= 0 or enemy.was_stolen:
				continue
			if _hit_fraction(old_position, player_position, enemy.position, settings.jinx_steal_radius) > 1.0:
				continue
			jinx.loot.append(Jinx.Power.FAN if enemy.is_ranged else Jinx.Power.PULSE)
			_mark_stolen(enemy)
			_show_effect(settings.jinx_steal_radius)
			if jinx.loot.size() == limit:
				break
	if ability_pressed and not jinx.loot.is_empty():
		if variant == 2:
			jinx.morph = jinx.loot[0]
			jinx.morph_until = tick + 180
			jinx.next_pulse_tick = tick
			next_shot_tick = tick
			_show_effect(36.0)
			ability_count += 1
		elif variant == 3:
			health = mini(max_health, health + 1)
			jinx.buff_until = tick + 150
			next_shot_tick = tick
			_show_effect(36.0)
			ability_count += 1
		else:
			pulse_count = jinx.loot.count(Jinx.Power.PULSE)
			fan_count = jinx.loot.count(Jinx.Power.FAN)
			_use_jinx_loot(aim, pulse_count, fan_count)
		jinx.loot.clear()
	if jinx.active_morph(tick) == Jinx.Power.PULSE and tick >= jinx.next_pulse_tick:
		if _jinx_pulse(29.0, 2):
			_show_effect(29.0)
			jinx.next_pulse_tick = tick + 20

func _mark_stolen(enemy: Enemy) -> void:
	enemy.was_stolen = true
	jinx.steal_count += 1

func _use_jinx_loot(aim: Vector2, pulse_count: int, fan_count: int, raid_radius: float = 0.0) -> void:
	ability_count += 1
	var radius: float = raid_radius if raid_radius > 0.0 else (35.0 + pulse_count * 10.0 if pulse_count > 0 else 28.0)
	if pulse_count > 0:
		_jinx_pulse(radius, 1 + pulse_count)
	if fan_count > 0:
		var direction: Vector2 = aim.normalized() if aim != Vector2.ZERO else _aim_at_enemy(player_position)
		if direction == Vector2.ZERO:
			direction = player_facing
		for index: int in range(-fan_count, fan_count + 1):
			_fire(player_position, direction.rotated(index * 0.16), Faction.ABILITY, 2)
	_show_effect(radius)

func _jinx_pulse(radius: float, damage: int) -> bool:
	var hit: bool = false
	for enemy: Enemy in enemies:
		if enemy.health > 0 and enemy.position.distance_squared_to(player_position) <= radius * radius:
			enemy.health -= damage
			enemy.hit_ticks = 8
			ability_hits += 1
			hit = true
	return hit

func _can_reserve_target() -> bool:
	return fighter == Fighter.Kind.JINX and (
		tick >= jinx.recharge_tick if variant == 4 else jinx.loot.size() < jinx.capacity(variant))

func _aim_at_enemy(origin: Vector2, approach: Vector2 = Vector2.ZERO) -> Vector2:
	var closest: float = INF
	var direction: Vector2 = Vector2.ZERO
	for enemy: Enemy in enemies:
		if enemy.health <= 0 or enemy.flight_ticks > 0:
			continue
		var offset: Vector2 = enemy.position - origin
		var squared: float = offset.length_squared()
		# Keep targets in the player's approach lane for contact abilities.
		if (approach != Vector2.ZERO and squared <= 140.0 * 140.0
				and offset.dot(approach) > sqrt(squared) * 0.70
				and not enemy.was_stolen):
			continue
		if squared < closest:
			closest = squared
			direction = offset
	return direction.normalized() if direction != Vector2.ZERO or closest == INF else player_facing

func _fire(position: Vector2, direction: Vector2, faction: Faction, bonus_damage: int = 0) -> bool:
	if direction == Vector2.ZERO:
		return false
	var speed: float = 121.0 if faction == Faction.HOSTILE else settings.projectile_speed
	var damage: int = 1 if faction == Faction.HOSTILE else maxi(settings.damage, bonus_damage)
	add_projectile(position, direction * speed, faction, damage)
	return true

func add_projectile(position: Vector2, velocity: Vector2, faction: Faction, damage: int) -> void:
	var projectile := Projectile.new()
	projectile.position = position
	projectile.velocity = velocity
	projectile.faction = faction
	projectile.damage = damage
	projectiles.append(projectile)

func _update_projectiles() -> void:
	var survivors: int = 0
	var boundary: Rect2 = FIELD.grow(2.0)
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
				enemy.health -= projectile.damage
				if projectile.faction == Faction.ABILITY:
					ability_hits += 1
				enemy.hit_ticks = 5
				did_hit = true
		if not did_hit and boundary.has_point(end):
			projectile.position = end
			projectiles[survivors] = projectile
			survivors += 1
	projectiles.resize(survivors)
	survivors = 0
	for enemy: Enemy in enemies:
		if enemy.health <= 0:
			crystals.append(enemy.position)
			kills += 1
		else:
			enemies[survivors] = enemy
			survivors += 1
	enemies.resize(survivors)

func _find_hit(origin: Vector2, end: Vector2, ignored: Enemy = null) -> Enemy:
	var radius: float = ENEMY_RADIUS if ignored == null else ENEMY_RADIUS * 2.0
	var floor_bound := origin.min(end) - Vector2.ONE * radius
	var ceiling_bound := origin.max(end) + Vector2.ONE * radius
	var first_column: int = maxi(0, int(floor_bound.x / GRID_SIZE))
	var last_column: int = mini(GRID_COLUMNS - 1, int(ceiling_bound.x / GRID_SIZE))
	var first_row: int = maxi(0, int(floor_bound.y / GRID_SIZE))
	var last_row: int = mini(GRID_ROWS - 1, int(ceiling_bound.y / GRID_SIZE))
	var result: Enemy
	var best: float = 2.0
	for row: int in range(first_row, last_row + 1):
		for column: int in range(first_column, last_column + 1):
			for enemy: Enemy in grid[row * GRID_COLUMNS + column]:
				if enemy.health <= 0 or enemy == ignored or enemy.flight_ticks > 0:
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
