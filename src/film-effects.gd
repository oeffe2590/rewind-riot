extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const Run = preload("res://src/director-run.gd")

enum CueKind { SALVO, BARREL, BLACKOUT, STAMPEDE, EXTRA }

class Cue:
	var kind: CueKind
	var position: Vector2
	var direction: Vector2
	var due: int
	var radius: float

class Ball:
	var position: Vector2
	var velocity: Vector2
	var bounces: int
	var damage: int
	var friendly: bool

class Ally:
	var position: Vector2
	var remaining: int = 170
	var next_shot: int
	var shot_interval: int = 46

var cues: Array[Cue] = []
var balls: Array[Ball] = []
var allies: Array[Ally] = []
var fallen: PackedVector2Array
var wake: PackedVector2Array
var activated: Dictionary[StringName, int] = {}
var field_center: Vector2
var field_radius: float
var field_id: StringName
var previous_move: Vector2
var crosswind_boost: int
var crosswind_ready_at: int
var rng := RandomNumberGenerator.new()

func reset_run(run_seed: int) -> void:
	rng.seed = run_seed + 197
	activated.clear()
	reset_scene()

func reset_scene() -> void:
	cues.clear()
	balls.clear()
	allies.clear()
	fallen.clear()
	wake.clear()
	field_id = &""
	previous_move = Vector2.ZERO
	crosswind_boost = 0
	crosswind_ready_at = 0

func move_player(arena: Arena, run: Run, move: Vector2) -> Vector2:
	var danger: int = run.film_danger_rank() - 1
	if run.film.id == &"crosswind":
		var wind: float = -1.0 if run.wave_tick % 480 < 240 else 1.0
		field_id = &"crosswind"
		field_center = Vector2(arena.field.get_center().x, wind)
		if (arena.player_position.x - field_center.x) * wind < 0 and move.x * wind < 0:
			move.x *= 0.58 - 0.06 * danger
	crosswind_boost = maxi(0, crosswind_boost - 1)
	if run.has_stunt(&"crosswind") and move.length_squared() > 0.25:
		var direction: Vector2 = move.normalized()
		if previous_move != Vector2.ZERO and direction.dot(previous_move) < 0.35 and arena.tick >= crosswind_ready_at:
			crosswind_boost = 20
			crosswind_ready_at = arena.tick + 110
			_register(&"crosswind")
		previous_move = direction
	if run.film.id == &"gravity" or run.film.id == &"frozen":
		var previous: StringName = field_id
		field_id = run.film.id
		field_radius = (66.0 if field_id == &"gravity" else 53.0) + 8.0 * danger
		if previous != field_id or run.wave_tick % 240 == 0:
			field_center = Vector2(rng.randf_range(arena.field.position.x + 89.0, arena.field.end.x - 89.0),
				rng.randf_range(arena.field.position.y + 64.0, arena.field.end.y - 64.0))
		var offset: Vector2 = field_center - arena.player_position
		if offset.length_squared() <= field_radius * field_radius:
			if field_id == &"gravity":
				return (move * 0.79 + offset.normalized() * 0.42).limit_length()
			return move * 0.56
	return move

func manipulate_enemy(arena: Arena, run: Run, enemy: Arena.Enemy, speed: float) -> float:
	if not wake.is_empty():
		var slow: float = 0.68 - 0.08 * (run.stunt_rank(&"frozen") - 1)
		for patch: Vector2 in wake:
			if enemy.position.distance_squared_to(patch) <= 23.0 * 23.0:
				speed *= slow
				break
	var gravity: int = run.stunt_rank(&"gravity")
	if gravity > 0:
		var offset: Vector2 = arena.player_position - enemy.position
		# The ring bunches enemies for sweeping attacks and gives the player room inside.
		var distance: float = offset.length()
		if distance > 29.0 and distance < 91.0 + 9.0 * (gravity - 1):
			enemy.position += offset.normalized() * (0.42 + 0.12 * (gravity - 1))
	return speed

func step(arena: Arena, run: Run) -> void:
	var frame: int = run.wave_tick
	var danger: int = run.film_danger_rank() - 1
	var interval_reduction: int = 16 * danger
	match run.film.id:
		&"canyon":
			if frame % (225 - interval_reduction) == 90:
				var lane_y: float = clampf(arena.player_position.y, arena.field.position.y + 42.0, arena.field.end.y - 43.0)
				var from_left: bool = rng.randf() > 0.5
				for lane: int in [-1, 0, 1]:
					_cue(CueKind.SALVO, Vector2(arena.field.position.x + 2.0 if from_left else arena.field.end.x - 2.0, lane_y + 29.0 * lane),
						Vector2.RIGHT if from_left else Vector2.LEFT, frame + 50, 0.0)
		&"action":
			if frame % (210 - interval_reduction) == 85:
				_cue(CueKind.BARREL, _target(arena), Vector2.ZERO, frame + 54, 51.0)
		&"blackout":
			if frame % (200 - interval_reduction) == 82:
				_cue(CueKind.BLACKOUT, _target(arena), Vector2.ZERO, frame + 49, 55.0)
		&"stampede":
			if frame % (230 - interval_reduction) == 75:
				var x: float = clampf(arena.player_position.x, arena.field.position.x + 54.0, arena.field.end.x - 54.0)
				var direction: Vector2 = Vector2.DOWN if rng.randf() < 0.5 else Vector2.UP
				for lane: int in [-1, 0, 1]:
					_cue(CueKind.STAMPEDE, Vector2(x + lane * 27.0, arena.field.position.y + 2.0 if direction.y > 0 else arena.field.end.y - 2.0),
						direction, frame + 47, 0.0)
		&"pinball":
			if frame % (219 - interval_reduction) == 65:
				var spawn: Vector2 = arena.field.position + Vector2(12, 20)
				var direction := Vector2(2.0, rng.randf_range(0.7, 1.4))
				# Alternate entry corners on larger stages without consuming extra randomness.
				if arena.field != Arena.FIELD:
					@warning_ignore("integer_division")
					var corner: int = (run.wave + frame / (219 - interval_reduction)) % 4
					if corner & 1:
						spawn.x = arena.field.end.x - 12.0
						direction.x *= -1.0
					if corner & 2:
						spawn.y = arena.field.end.y - 20.0
						direction.y *= -1.0
				_bounce(spawn, direction.normalized() * (205.0 + 18.0 * danger), false)
		&"hot_set":
			if frame % (275 - interval_reduction) == 105:
				for offset: Vector2 in [Vector2(-39, 0), Vector2(39, 0)]:
					_cue(CueKind.BARREL, _target(arena) + offset, Vector2.ZERO, frame + 55, 27.0)
		&"strobe":
			if frame % (255 - interval_reduction) == 78:
				_cue(CueKind.BLACKOUT, _target(arena) + arena.player_facing * 21.0, Vector2.ZERO, frame + 48, 39.0)
		&"backlot":
			if frame % (310 - interval_reduction) == 110:
				var entry: Vector2 = arena.player_position.lerp(arena.field.get_center(), 0.35)
				for offset: Vector2 in [Vector2(-57, -22), Vector2(57, 22)]:
					_cue(CueKind.EXTRA, entry + offset, Vector2.ZERO, frame + 53, 17.0)
		&"aftershock":
			if frame % (276 - interval_reduction) == 90:
				var target: Vector2 = _target(arena)
				var axis: Vector2 = arena.player_facing.orthogonal()
				for side: int in [-1, 1]:
					_cue(CueKind.BARREL, target + axis * side * 33.0, Vector2.ZERO,
						frame + (53 if side == -1 else 77), 31.0)
		&"second_unit":
			if frame % (322 - interval_reduction) == 105:
				var bounds: Rect2 = arena.field.grow(-27.0)
				var center: Vector2 = arena.player_position.lerp(arena.field.get_center(), 0.4)
				for side: int in [-1, 1]:
					var position: Vector2 = (center + arena.player_facing * side * 66.0).clamp(bounds.position, bounds.end)
					_cue(CueKind.EXTRA, position, Vector2.ZERO, frame + 58, 15.0)
		&"midnight":
			if not fallen.is_empty() and frame % maxi(111, 148 - interval_reduction) == 110:
				arena.add_enemy(fallen[0], false)
				arena.enemies.back().health += 1
				arena.enemies.back().pattern = Arena.EnemyPattern.REVENANT
				fallen.remove_at(0)
	for cue: Cue in cues.duplicate():
		if frame >= cue.due:
			_fire_cue(arena, cue)
			cues.erase(cue)
	if frame % 15 == 0 and run.has_stunt(&"frozen"):
		wake.append(arena.player_position)
		if wake.size() > 7 + 2 * (run.stunt_rank(&"frozen") - 1):
			wake.remove_at(0)
	if frame % 240 == 75:
		var pinball: int = run.stunt_rank(&"pinball")
		if pinball > 0:
			_bounce(arena.player_position, arena.player_facing.rotated(0.41) * (247.0 + 20.0 * (pinball - 1)), true, pinball + 2)
			_register(&"pinball")
	if frame % 360 == 65 and run.has_stunt(&"blackout"):
		arena.shield_ticks = maxi(arena.shield_ticks, 85 + 18 * (run.stunt_rank(&"blackout") - 1))
		_register(&"blackout")
	_step_balls(arena)
	_step_allies(arena)

func on_kill(arena: Arena, run: Run, enemy: Arena.Enemy, kill_number: int) -> void:
	var origin: Vector2 = enemy.position
	if run.film.id == &"midnight" and enemy.pattern != Arena.EnemyPattern.REVENANT and kill_number % 4 == 0:
		if fallen.size() < 4:
			fallen.append(origin)
	if run.has_stunt(&"canyon") and kill_number % 3 == 0:
		var x: float = arena.field.position.x + 3.0 if origin.x < arena.field.get_center().x else arena.field.end.x - 3.0
		var rim := Vector2(x, clampf(origin.y + 11.0, arena.field.position.y + 8.0, arena.field.end.y - 10.0))
		arena.add_projectile(rim, (origin - rim).normalized() * 260.0, Arena.Faction.ECHO, 2 + run.stunt_rank(&"canyon"))
		_register(&"canyon")
	if run.has_stunt(&"midnight") and kill_number % 4 == 0:
		var ally := Ally.new()
		ally.position = origin
		var rank: int = run.stunt_rank(&"midnight")
		ally.remaining += 30 * (rank - 1)
		ally.shot_interval -= 5 * (rank - 1)
		allies.append(ally)
		_register(&"midnight")
	if run.has_stunt(&"hot_set") and kill_number % 8 == 0:
		var rank: int = run.stunt_rank(&"hot_set")
		_blast(arena, origin, 57.0 + 6.0 * (rank - 1), rank, false)
		_register(&"hot_set")
	if run.has_stunt(&"action") and kill_number % 5 == 0:
		var rank: int = run.stunt_rank(&"action")
		_blast(arena, origin, 47.0 + 6.0 * (rank - 1), 2 + rank, false)
		_register(&"action")
	if kill_number % 6 == 0:
		var aftershock: int = run.stunt_rank(&"aftershock")
		if aftershock > 0:
			arena.shield_ticks = maxi(arena.shield_ticks, 18 + 7 * (aftershock - 1))
			_register(&"aftershock")
		var second_unit: int = run.stunt_rank(&"second_unit")
		if second_unit > 0:
			var y: float = clampf(origin.y + 14.0, arena.field.position.y + 7.0, arena.field.end.y - 7.0)
			for x: float in [arena.field.position.x + 3.0, arena.field.end.x - 3.0]:
				var entry := Vector2(x, y)
				arena.add_projectile(entry, (origin - entry).normalized() * 260.0, Arena.Faction.ECHO, second_unit)
			_register(&"second_unit")

func running_contact(arena: Arena, run: Run, old_position: Vector2, enemy: Arena.Enemy) -> void:
	if enemy.is_captured or arena.tick < enemy.next_ram_tick:
		return
	var stampede: int = run.stunt_rank(&"stampede")
	if stampede == 0:
		return
	var travel: Vector2 = arena.player_position - old_position
	if travel.length() < arena.settings.player_speed * Arena.STEP_SECONDS * 0.67:
		return
	if arena._hit_fraction(old_position, arena.player_position, enemy.position, 23.0) <= 1.0:
		enemy.next_ram_tick = arena.tick + 30
		arena._knock_enemy(enemy, travel.normalized(), 1 + stampede, 185.0 + 25.0 * (stampede - 1), 8)
		_register(&"stampede")

func _target(arena: Arena) -> Vector2:
	var bounds: Rect2 = arena.field.grow(-28.0)
	var offset: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * 27.0
	return (arena.player_position + offset).clamp(bounds.position, bounds.end)

func _cue(kind: CueKind, position: Vector2, direction: Vector2, due: int, radius: float) -> void:
	var cue := Cue.new()
	cue.kind = kind
	cue.position = position
	cue.direction = direction
	cue.due = due
	cue.radius = radius
	cues.append(cue)

static func lane_speed(kind: CueKind) -> float:
	return 242.0 if kind == CueKind.SALVO else 310.0

func _fire_cue(arena: Arena, cue: Cue) -> void:
	match cue.kind:
		CueKind.SALVO, CueKind.STAMPEDE:
			arena.add_projectile(cue.position, cue.direction * lane_speed(cue.kind),
				Arena.Faction.HOSTILE, 1)
		CueKind.BARREL:
			_blast(arena, cue.position, cue.radius, 4, true)
		CueKind.EXTRA:
			arena.add_enemy(cue.position, false)
		CueKind.BLACKOUT:
			_blast(arena, cue.position, cue.radius, 1, true)

func _blast(arena: Arena, origin: Vector2, radius: float, damage: int, dangerous: bool) -> void:
	if dangerous and origin.distance_squared_to(arena.player_position) <= radius * radius:
		arena._hurt_player(1)
	for enemy: Arena.Enemy in arena.enemies:
		if not enemy.is_captured and enemy.position.distance_squared_to(origin) <= radius * radius:
			arena._knock_enemy(enemy, (enemy.position - origin).normalized(), damage, 170.0, 0)
	arena._show_effect(radius, origin)

func _bounce(position: Vector2, velocity: Vector2, friendly: bool, damage: int = 1) -> void:
	var ball := Ball.new()
	ball.position = position
	ball.velocity = velocity
	ball.friendly = friendly
	ball.bounces = 4
	ball.damage = damage
	balls.append(ball)

func _step_balls(arena: Arena) -> void:
	var bounds: Rect2 = arena.field.grow(-8.0)
	for ball: Ball in balls.duplicate():
		var next: Vector2 = ball.position + ball.velocity * Arena.STEP_SECONDS
		var bounded: Vector2 = next.clamp(bounds.position, bounds.end)
		if next.x != bounded.x:
			ball.velocity.x *= -1.0
		if next.y != bounded.y:
			ball.velocity.y *= -1.0
		if next != bounded:
			ball.bounces -= 1
		if ball.friendly:
			var enemy: Arena.Enemy = arena._find_hit(ball.position, bounded)
			if enemy != null and arena.tick >= enemy.next_ball_hit_tick:
				enemy.next_ball_hit_tick = arena.tick + 24
				arena._knock_enemy(enemy, ball.velocity.normalized(), ball.damage, 160.0, 0)
		elif arena._hit_fraction(ball.position, bounded, arena.player_position, 14.0) <= 1.0:
			arena._hurt_player(1)
		ball.position = bounded
		if ball.bounces <= 0:
			balls.erase(ball)

func _step_allies(arena: Arena) -> void:
	for ally: Ally in allies.duplicate():
		ally.remaining -= 1
		if ally.remaining <= 0:
			allies.erase(ally)
		elif arena.tick >= ally.next_shot:
			var aim: Vector2 = arena._aim_at_enemy(ally.position)
			if aim != Vector2.ZERO and not arena.enemies.is_empty():
				arena.add_projectile(ally.position, aim * 235.0, Arena.Faction.ECHO, 2)
			ally.next_shot = arena.tick + ally.shot_interval

func _register(id: StringName) -> void:
	activated[id] = activated.get(id, 0) + 1
