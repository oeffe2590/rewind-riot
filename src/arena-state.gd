extends RefCounted

const Settings = preload("res://src/arena-settings.gd")
const Tape = preload("res://src/echo-tape.gd")
const FIELD := Rect2(16, 52, 608, 258)
const STEP_SECONDS: float = 1.0 / 60.0
const GRID_SIZE: int = 32
const GRID_COLUMNS: int = 20
const GRID_ROWS: int = 11
const ENEMY_RADIUS: float = 7.0

enum Faction { PLAYER, ECHO, HOSTILE }

class Enemy:
	var position: Vector2
	var is_ranged: bool
	var health: int
	var shot_tick: int
	var hit_ticks: int = 0

class Projectile:
	var position: Vector2
	var velocity: Vector2
	var faction: Faction
	var damage: int

var settings: Settings
var tape := Tape.new()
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

func reset(next_settings: Settings, mode: Tape.Mode) -> void:
	settings = next_settings
	rng.seed = settings.seed_value
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	tape.reset(mode)
	player_position = FIELD.get_center()
	player_facing = Vector2.RIGHT
	health = settings.max_health
	experience = 0
	kills = 0
	tick = 0
	hit_ticks = 0
	next_shot_tick = 0
	is_dead = false
	spawns_enabled = true
	_start_wave(settings.start_wave)

func change_mode(mode: Tape.Mode) -> void:
	tape.reset(mode)
	for index: int in range(projectiles.size() - 1, -1, -1):
		if projectiles[index].faction == Faction.ECHO:
			projectiles.remove_at(index)

func step(move: Vector2, aim: Vector2, echo_action: bool = false) -> void:
	if is_dead:
		return
	var delay_ticks: int = roundi(settings.delay_seconds * Tape.TICKS_PER_SECOND)
	if echo_action:
		tape.action(tick, settings.copy_count, delay_ticks)
	if hit_ticks > 0:
		hit_ticks -= 1
	player_position += move.limit_length() * settings.player_speed * STEP_SECONDS
	player_position = player_position.clamp(FIELD.position + Vector2.ONE * 9, FIELD.end - Vector2.ONE * 9)
	if aim != Vector2.ZERO:
		player_facing = aim.normalized()
	_update_wave()
	_update_enemies()
	var fired: Vector2 = Vector2.ZERO
	if tick >= next_shot_tick:
		var direction: Vector2 = player_facing if aim != Vector2.ZERO else _aim_at_enemy(player_position)
		if _fire(player_position, direction, Faction.PLAYER):
			player_facing = direction
			fired = direction
			next_shot_tick = tick + maxi(1, roundi(Tape.TICKS_PER_SECOND / settings.shots_per_second))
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

func _update_enemies() -> void:
	_clear_grid()
	for enemy: Enemy in enemies:
		var offset: Vector2 = player_position - enemy.position
		var distance_squared: float = offset.length_squared()
		var direction: Vector2 = offset.normalized()
		var speed: float = (36.0 if enemy.is_ranged else 52.0) + minf(wave * 2.0, 42.0)
		if not enemy.is_ranged or distance_squared > 108.0 * 108.0:
			enemy.position += direction * speed * STEP_SECONDS
		elif distance_squared < 76.0 * 76.0:
			enemy.position -= direction * speed * STEP_SECONDS
		enemy.position = enemy.position.clamp(FIELD.position + Vector2.ONE * 7, FIELD.end - Vector2.ONE * 7)
		if enemy.is_ranged and tick >= enemy.shot_tick and distance_squared < 200.0 * 200.0:
			_fire(enemy.position, direction, Faction.HOSTILE)
			enemy.shot_tick = tick + maxi(35, 100 - wave * 4)
		if enemy.hit_ticks > 0:
			enemy.hit_ticks -= 1
		if enemy.position.distance_squared_to(player_position) <= 14.0 * 14.0:
			_hurt_player(1)
		var cell: int = int(enemy.position.x / GRID_SIZE) + GRID_COLUMNS * int(enemy.position.y / GRID_SIZE)
		if grid[cell].is_empty():
			occupied_cells.append(cell)
		grid[cell].append(enemy)

func _aim_at_enemy(origin: Vector2) -> Vector2:
	var closest: float = INF
	var direction: Vector2 = Vector2.ZERO
	for enemy: Enemy in enemies:
		if enemy.health <= 0:
			continue
		var offset: Vector2 = enemy.position - origin
		var squared: float = offset.length_squared()
		if squared < closest:
			closest = squared
			direction = offset
	return direction.normalized() if direction != Vector2.ZERO or closest == INF else player_facing

func _fire(position: Vector2, direction: Vector2, faction: Faction) -> bool:
	if direction == Vector2.ZERO:
		return false
	var speed: float = 121.0 if faction == Faction.HOSTILE else settings.projectile_speed
	var damage: int = 1 if faction == Faction.HOSTILE else settings.damage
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

func _find_hit(origin: Vector2, end: Vector2) -> Enemy:
	var floor_bound := origin.min(end) - Vector2.ONE * ENEMY_RADIUS
	var ceiling_bound := origin.max(end) + Vector2.ONE * ENEMY_RADIUS
	var first_column: int = maxi(0, int(floor_bound.x / GRID_SIZE))
	var last_column: int = mini(GRID_COLUMNS - 1, int(ceiling_bound.x / GRID_SIZE))
	var first_row: int = maxi(0, int(floor_bound.y / GRID_SIZE))
	var last_row: int = mini(GRID_ROWS - 1, int(ceiling_bound.y / GRID_SIZE))
	var result: Enemy
	var best: float = 2.0
	for row: int in range(first_row, last_row + 1):
		for column: int in range(first_column, last_column + 1):
			for enemy: Enemy in grid[row * GRID_COLUMNS + column]:
				if enemy.health <= 0:
					continue
				var position: Vector2 = enemy.position
				if position.x < floor_bound.x or position.x > ceiling_bound.x \
						or position.y < floor_bound.y or position.y > ceiling_bound.y:
					continue
				var fraction: float = _hit_fraction(origin, end, position, ENEMY_RADIUS)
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
	if hit_ticks == 0:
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
