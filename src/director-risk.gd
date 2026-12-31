extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const Knox = Arena.Knox
const Loadout = preload("res://src/director-loadout.gd")
const Roxy = Arena.Roxy
const FRACTURE_STEPS: int = 8
const FRACTURE_WARNING_TICKS: int = 32
const ECHO_RECOVERY_TICKS: int = 150
const PILE_FRONT_DOT: float = 0.56
const MAX_ROLLING_PILES: int = 6

enum ChainTension { BUILDING, READY, CRITICAL }

class Pile:
	var captives: Array[Arena.Enemy] = []
	var position: Vector2
	var direction: Vector2
	var age: int
	var boost_until: int
	var protected_until: int
	var bounces_left: int
	var is_player_inside: bool
	var previous_position: Vector2
	var is_split: bool
	var has_suction: bool
	var suction_until: int
	var momentum: float = 0.6
	var push_steps: int

var meter: float
var recovery: int
var overcharge: int
var last_overload_tick: int = -100
var fracture: PackedVector2Array
var fracture_index: int
var fracture_warning: int
var fracture_position: Vector2
var fracture_hits: Dictionary[Arena.Enemy, bool] = {}
var fracture_hit_player: bool
var pushing: Pile
var piles: Array[Pile] = []
var snap_position: Vector2
var snap_direction: Vector2
var snap_travel: float
var snap_delay: int
var snap_damage: int
var snap_hits: Dictionary[Arena.Enemy, bool] = {}
var snap_hit_player: bool
var pushback: Vector2
var surge: float
var surge_count: int
var last_knox_danger_tick: int = -100
var fracture_chase_ticks: int
var bowling_alley: bool
var critical_mass: bool
var gravity_assist: bool
var cannonball_ready_at: int
var split_count: int
var critical_count: int
var critical_splits: int
var next_capture_guard_tick: int
var cannonball_count: int

func reset() -> void:
	meter = 0.0
	recovery = 0
	overcharge = 0
	last_overload_tick = -100
	fracture.clear()
	fracture_warning = 0
	fracture_hits.clear()
	pushing = null
	piles.clear()
	snap_direction = Vector2.ZERO
	snap_hits.clear()
	pushback = Vector2.ZERO
	surge = 0.0
	surge_count = 0
	last_knox_danger_tick = -100
	fracture_chase_ticks = 0
	cannonball_ready_at = 0
	split_count = 0
	critical_count = 0
	critical_splits = 0
	next_capture_guard_tick = 0
	cannonball_count = 0

func echo_input(arena: Arena, pressed: bool, held: bool, stabilizer: int) -> int:
	overcharge = maxi(0, overcharge - 1)
	if recovery > 0:
		recovery -= 1
		meter = float(recovery) / ECHO_RECOVERY_TICKS
		return 0
	var interval: int = 15 if pressed else 30
	if (pressed or held) and arena.tick - last_overload_tick >= interval and arena.tape.history_size > 0:
		last_overload_tick = arena.tick
		arena.ability_count += 1
		meter += 0.32 - 0.08 * stabilizer
		overcharge = 145
		if meter >= 1.0:
			_open_fracture(arena)
			return 0
	elif arena.tick - last_overload_tick > 65:
		meter = maxf(0.0, meter - 0.0037)
	return arena.settings.copy_count

func _open_fracture(arena: Arena) -> void:
	var length: int = mini(180, arena.tape.history_size)
	for frame: int in range(arena.tick - length, arena.tick):
		fracture.append(arena.tape.positions[frame % Arena.Tape.HISTORY_TICKS])
	fracture.append(arena.player_position)
	fracture_position = fracture[0]
	fracture_index = 0
	fracture_hits.clear()
	fracture_hit_player = false
	fracture_warning = FRACTURE_WARNING_TICKS
	recovery = ECHO_RECOVERY_TICKS
	meter = 1.0
	overcharge = 0
	arena.change_mode(Arena.Tape.Mode.ORIGINAL)

func step_fracture(arena: Arena, damage_bonus: int, chase: bool = false) -> void:
	if fracture.is_empty():
		return
	if fracture_warning > 0:
		fracture_warning -= 1
		return
	if chase and fracture_index == fracture.size() - 1:
		var next: Vector2 = fracture_position.move_toward(arena.player_position, 2.85)
		_fracture_strike(arena, fracture_position, next, damage_bonus)
		fracture_position = next
		fracture_chase_ticks += 1
		if fracture_chase_ticks < 48:
			return
	var end: int = mini(fracture.size() - 1, fracture_index + FRACTURE_STEPS)
	for index: int in range(fracture_index, end):
		var origin: Vector2 = fracture[index]
		var destination: Vector2 = fracture[index + 1]
		_fracture_strike(arena, origin, destination, damage_bonus)
	fracture_index = end
	if fracture_chase_ticks == 0:
		fracture_position = fracture[end]
	if end == fracture.size() - 1 and (not chase or fracture_chase_ticks >= 48):
		arena._show_effect(27.0, fracture_position)
		fracture.clear()
		fracture_hits.clear()
		fracture_chase_ticks = 0

func _fracture_strike(arena: Arena, origin: Vector2, destination: Vector2, damage_bonus: int) -> void:
	for enemy: Arena.Enemy in arena.enemies:
		if not fracture_hits.has(enemy) and arena._hit_fraction(origin, destination, enemy.position, 16.0) <= 1.0:
			fracture_hits[enemy] = true
			arena._knock_enemy(enemy, Vector2.ZERO, Loadout.FRACTURE_BASE_DAMAGE + damage_bonus, 0.0, 0)
	if not fracture_hit_player and arena._hit_fraction(origin, destination, arena.player_position, 13.0) <= 1.0:
		fracture_hit_player = true
		_risk_damage(arena, 2)

func step_knox(arena: Arena, old_position: Vector2, move: Vector2, helmet: int, metal: int,
		impact_bonus: int, damage_bonus: int) -> void:
	var travel: Vector2 = arena.player_position - old_position
	var direction: Vector2 = travel.normalized()
	var full_step: float = arena.settings.player_speed * Knox.SPEED_FACTOR * Arena.STEP_SECONDS
	if pushing != null and (move == Vector2.ZERO or move.normalized().dot(pushing.direction) < 0.57
			or pushing.push_steps >= 110):
		pushing.bounces_left = mini(1, _tier(pushing.captives.size())) + metal
		pushing.protected_until = arena.tick + 21
		piles.append(pushing)
		pushing = null
		arena.ability_count += 1

	if pushing == null and piles.size() < MAX_ROLLING_PILES and arena.knox.can_ram(Knox.PILE_CHARGE, travel, full_step):
		var candidate := Pile.new()
		candidate.position = arena.player_position
		candidate.direction = direction
		_gather(arena, candidate, old_position, arena.player_position + direction * 15.0, 18.0, direction)
		if not candidate.captives.is_empty():
			pushing = candidate
			candidate.momentum = clampf(travel.length() / full_step, 0.4, 1.0)
			if arena.tick >= next_capture_guard_tick:
				arena.shield_ticks = maxi(arena.shield_ticks, 12)
				next_capture_guard_tick = arena.tick + 52
	if pushing != null:
		var radius: float = arena.knox.pile_radius(pushing.captives.size())
		var destination: Vector2 = arena.player_position + pushing.direction * Knox.PILE_OFFSET
		if travel.length() >= full_step * 0.62 and direction.dot(pushing.direction) > 0.7:
			_gather(arena, pushing, old_position, arena.player_position + direction * 15.0, 18.0, direction)
		pushing.push_steps += 1
		pushing.momentum = move_toward(pushing.momentum, minf(1.0, travel.length() / full_step), 0.055)
		if _advance(arena, pushing, destination, radius):
			var wall: Vector2 = (destination - pushing.position).sign()
			if not _split(arena, pushing, wall):
				_explode(arena, pushing, radius, impact_bonus, damage_bonus)
			pushing = null

	for pile: Pile in piles.duplicate():
		if not piles.has(pile):
			continue
		var radius: float = arena.knox.pile_radius(pile.captives.size())
		pile.previous_position = pile.position
		var coast: float = minf(1.0, float(pile.age) / Knox.PILE_COAST_TICKS)
		var speed_factor: float = lerpf(0.88, 0.58, coast) * lerpf(0.83, 1.0, pile.momentum)
		var boost: float = 1.32 if arena.tick < pile.boost_until else 1.0
		var destination: Vector2 = pile.position + pile.direction * full_step * speed_factor * boost
		pile.age += 1
		pile.momentum = maxf(0.28, pile.momentum - 0.0025)
		var hit_wall: bool = _advance(arena, pile, destination, radius)
		if hit_wall and _split(arena, pile, (destination - pile.position).sign()):
			continue
		if pile.age >= (125 if pile.is_split else 425) or (hit_wall and pile.bounces_left == 0):
			_explode(arena, pile, radius, impact_bonus, damage_bonus)
			piles.erase(pile)
		elif hit_wall:
			var wall: Vector2 = (destination - pile.position).sign()
			pile.direction = Vector2(pile.direction.x if wall.x == 0.0 else -pile.direction.x,
				pile.direction.y if wall.y == 0.0 else -pile.direction.y)
			pile.bounces_left -= 1
			pile.momentum *= 0.70
			arena._show_effect(radius + 14.0, pile.position)
	_resolve_pile_collision(arena, helmet, impact_bonus, damage_bonus)
	for pile: Pile in piles:
		var radius: float = arena.knox.pile_radius(pile.captives.size())
		_contact_pile(arena, pile, old_position, direction, radius, travel.length() >= full_step * 0.42, helmet)
	if pushback != Vector2.ZERO:
		var bounds: Rect2 = arena.field.grow(-9.0)
		arena.player_position = (arena.player_position + pushback * Arena.STEP_SECONDS).clamp(bounds.position, bounds.end)
		pushback = pushback.move_toward(Vector2.ZERO, 25.0)
	meter = 0.0
	for pile: Pile in piles:
		meter = maxf(meter, 0.25 + 0.25 * _tier(pile.captives.size()))

func _contact_pile(arena: Arena, pile: Pile, old_position: Vector2, direction: Vector2, radius: float,
		is_running: bool, helmet: int) -> void:
	var relative_start: Vector2 = old_position - pile.previous_position
	var relative_end: Vector2 = arena.player_position - pile.position
	var approach: Vector2 = relative_start.normalized()
	var overlapped: bool = arena._hit_fraction(relative_start, relative_end, Vector2.ZERO, radius + 10.0) <= 1.0
	var was_inside: bool = pile.is_player_inside
	pile.is_player_inside = overlapped
	if not overlapped or arena.tick < pile.protected_until:
		return
	var alignment: float = approach.dot(pile.direction)
	if alignment > PILE_FRONT_DOT:
		if not was_inside and arena.tick >= last_knox_danger_tick + 25:
			last_knox_danger_tick = arena.tick
			_risk_damage(arena, maxi(0, _front_damage(pile.captives.size()) - helmet))
			pushback = pile.direction * 245.0
		return
	if is_running and direction.dot(-approach) > 0.48:
		if alignment > -0.65:
			pile.direction = direction
		else:
			pile.boost_until = arena.tick + 36
		if not pile.is_split:
			pile.age = 0
		pile.momentum = minf(1.0, pile.momentum + 0.45)
		pile.protected_until = arena.tick + 21
		arena.ability_count += 1
		arena.shield_ticks = maxi(arena.shield_ticks, 16)
		arena._show_effect(radius + 14.0, pile.position)

func _advance(arena: Arena, pile: Pile, destination: Vector2, radius: float) -> bool:
	var previous: Vector2 = pile.position
	var bounds: Rect2 = arena.field.grow(-radius)
	pile.position = destination.clamp(bounds.position, bounds.end)
	if pile.momentum >= 0.36:
		_gather(arena, pile, previous, pile.position, radius, Vector2.ZERO)
	if critical_mass and pile.captives.size() >= 15 and pile.suction_until == 0 and not pile.is_split:
		pile.has_suction = true
		pile.suction_until = arena.tick + (108 if gravity_assist else 80)
		critical_count += 1
	pile.has_suction = arena.tick < pile.suction_until
	if pile.has_suction:
		var suction_radius: float = suction_radius_for(pile)
		for enemy: Arena.Enemy in arena.enemies:
			if not enemy.is_captured and enemy.health > 0 and enemy.position.distance_squared_to(pile.position) < suction_radius * suction_radius:
				enemy.position = enemy.position.move_toward(pile.position, 1.65 if gravity_assist else 1.15)
	var enemy_bounds: Rect2 = arena.field.grow(-Arena.ENEMY_RADIUS)
	for index: int in range(pile.captives.size()):
		var enemy: Arena.Enemy = pile.captives[index]
		var slot: Vector2 = pile.position + Vector2.from_angle(index * 2.4) * sqrt(float(index)) * 6.5
		enemy.position = enemy.position.move_toward(slot.clamp(enemy_bounds.position, enemy_bounds.end), 9.0)
	return (destination - pile.position).dot(pile.direction) > 0.01

func suction_radius_for(pile: Pile) -> float:
	var radius: float = 78.0 if gravity_assist else 54.0
	return radius * 0.72 if pile.is_split else radius

func launch_knox(arena: Arena) -> void:
	if arena.tick < cannonball_ready_at:
		return
	for pile: Pile in piles:
		var offset: Vector2 = arena.player_position - pile.position
		if offset.length() > arena.knox.pile_radius(pile.captives.size()) + 26.0 or offset == Vector2.ZERO:
			continue
		var away: Vector2 = offset.normalized()
		if away.dot(pile.direction) > PILE_FRONT_DOT:
			continue
		pushback = away * 435.0
		arena.knox.charge = maxf(arena.knox.charge, 0.51)
		arena._show_effect(33.0)
		cannonball_ready_at = arena.tick + 98
		cannonball_count += 1
		arena.ability_count += 1
		return

func _split(arena: Arena, parent: Pile, wall: Vector2) -> bool:
	if not bowling_alley or parent.is_split or parent.captives.size() < 2 or parent.momentum < 0.47:
		return false
	var is_rolling: bool = piles.has(parent)
	if piles.size() + (1 if is_rolling else 2) > MAX_ROLLING_PILES:
		return false
	piles.erase(parent)
	var inward := Vector2(-wall.x, -wall.y).normalized()
	var children: Array[Pile] = []
	for side: int in [-1, 1]:
		var child := Pile.new()
		child.is_split = true
		child.has_suction = parent.has_suction
		child.suction_until = arena.tick + (54 if gravity_assist else 35) if child.has_suction else 0
		child.momentum = parent.momentum * 0.79
		child.position = parent.position
		child.previous_position = child.position
		child.direction = inward.rotated(side * 0.93)
		child.bounces_left = 1 if child.has_suction and gravity_assist else 0
		child.protected_until = arena.tick + 22
		child.boost_until = arena.tick + 22
		children.append(child)
		piles.append(child)
	for index: int in range(parent.captives.size()):
		children[index % 2].captives.append(parent.captives[index])
	parent.captives.clear()
	split_count += 1
	if parent.has_suction and gravity_assist:
		critical_splits += 1
	arena._show_effect(44.0, parent.position)
	return true

func _gather(arena: Arena, pile: Pile, start: Vector2, end: Vector2, radius: float, frontal: Vector2) -> void:
	var first: Vector2i = arena._grid_cell(start.min(end) - Vector2.ONE * radius)
	var last: Vector2i = arena._grid_cell(start.max(end) + Vector2.ONE * radius)
	for row: int in range(first.y, last.y + 1):
		for column: int in range(first.x, last.x + 1):
			for enemy: Arena.Enemy in arena.grid[row * arena.grid_columns + column]:
				if pile.captives.size() >= (12 if pile.is_split else Knox.MAX_PILE_ENEMIES):
					return
				if enemy.health > 0 and not enemy.is_captured and arena.tick >= enemy.capture_protected_until \
						and (enemy.position - start).dot(frontal) >= 0.0 \
						and arena._hit_fraction(start, end, enemy.position, radius) <= 1.0:
					arena._capture(enemy, pile.captives)

func _resolve_pile_collision(arena: Arena, helmet: int, impact_bonus: int, damage_bonus: int) -> void:
	for left_index: int in range(piles.size()):
		var left: Pile = piles[left_index]
		var left_radius: float = arena.knox.pile_radius(left.captives.size())
		for right_index: int in range(left_index + 1, piles.size()):
			var right: Pile = piles[right_index]
			var right_radius: float = arena.knox.pile_radius(right.captives.size())
			if left.is_split and right.is_split and (left.age < 55 or right.age < 55):
				continue
			if left.position.distance_to(right.position) > left_radius + right_radius:
				continue
			var center: Vector2 = (left.position + right.position) * 0.5
			_explode(arena, left, left_radius, impact_bonus, damage_bonus)
			_explode(arena, right, right_radius, impact_bonus, damage_bonus)
			piles.erase(left)
			piles.erase(right)
			arena._show_effect(55.0 + impact_bonus, center)
			if arena.player_position.distance_to(center) <= 44.0 and (
					arena.tick >= last_knox_danger_tick + 25):
				last_knox_danger_tick = arena.tick
				_risk_damage(arena, maxi(0, 2 - helmet))
				pushback = (arena.player_position - center).normalized() * 270.0
			return

func _explode(arena: Arena, pile: Pile, radius: float, impact_bonus: int, damage_bonus: int) -> void:
	var captives: Array[Arena.Enemy] = pile.captives.duplicate()
	var impact: int = 1 + roundi(2.0 * pile.momentum) + (1 if pile.momentum >= 0.76 and captives.size() >= 8 else 0)
	if damage_bonus > 0 and pile.momentum >= 0.65 and not captives.is_empty():
		arena.shield_ticks = maxi(arena.shield_ticks, 12 + 6 * damage_bonus)
	var captive_damage: int = maxi(1, impact + damage_bonus - (1 if pile.is_split else 0))
	for enemy: Arena.Enemy in captives:
		var inward: Vector2 = (arena.field.get_center() - enemy.position).normalized()
		var away: Vector2 = (enemy.position - arena.player_position).normalized()
		var escape: Vector2 = (inward + away * 0.45).normalized()
		arena._knock_enemy(enemy, escape, captive_damage, 218.0, 0)
		if enemy.health > 0:
			enemy.capture_protected_until = arena.tick + 62
	arena._release_captives(pile.captives)
	var blast: float = radius + (10.0 if pile.is_split else 17.0) + impact_bonus + 10.0 * pile.momentum
	for enemy: Arena.Enemy in arena.enemies:
		if not enemy.is_captured and not captives.has(enemy) and enemy.position.distance_squared_to(pile.position) <= blast * blast:
			arena._knock_enemy(enemy, (enemy.position - pile.position).normalized(), maxi(1, captive_damage - 1), 135.0, 0)
	arena._show_effect(blast + 8.0, pile.position)
	arena.combat_effect.emit(&"avalanche")

func _tier(count: int) -> int:
	if count >= 20:
		return 3
	if count >= 10:
		return 2
	return 1 if count >= 5 else 0

func _front_damage(count: int) -> int:
	return maxi(1, _tier(count))

func chain_tension(edge_rank: int) -> ChainTension:
	if meter >= 0.9:
		return ChainTension.CRITICAL
	if meter >= Loadout.surge_threshold(edge_rank):
		return ChainTension.READY
	return ChainTension.BUILDING

func update_tension(arena: Arena, old_position: Vector2, stability: int, edge: int, damage_bonus: int) -> void:
	var ball: Roxy.Ball = arena.roxy.balls[0]
	match arena.roxy.chain_phase:
		Roxy.ChainPhase.ANCHORED:
			var arm: Vector2 = arena.player_position - ball.position
			var length_ratio: float = arm.length() / arena.roxy.anchor_limit
			var pull: float = maxf(0.0, (arena.player_position - old_position).dot(arm.normalized()))
			var strain: float = 0.14 + minf(0.52, arena.chain_enemies.size() * 0.085) + length_ratio * 0.45 + pull * 0.16
			meter = minf(1.0, meter + strain * (1.0 - 0.24 * stability) * Arena.STEP_SECONDS)
			if meter >= 1.0:
				_snap(arena, ball, arm, edge, damage_bonus)

func apply_surge(arena: Arena, edge: int, damage_bonus: int) -> void:
	if not arena.roxy.chain_caught_up:
		return
	if surge >= Loadout.surge_threshold(edge):
		surge_count += 1
		var radius: float = 33.0 + surge * 28.0
		for enemy: Arena.Enemy in arena.enemies:
			if not enemy.is_captured and enemy.position.distance_squared_to(arena.player_position) <= radius * radius:
				arena._knock_enemy(enemy, (enemy.position - arena.player_position).normalized(),
					2 + roundi(surge * 2.0) + damage_bonus, 220.0, 12)
		arena._show_effect(radius)
	surge = 0.0

func _snap(arena: Arena, ball: Roxy.Ball, arm: Vector2, edge: int, damage_bonus: int) -> void:
	snap_position = ball.position
	snap_direction = arm.normalized() if arm.length_squared() > 0.01 else arena.player_facing
	snap_travel = arm.length() + 96.0
	snap_delay = 15
	snap_damage = Loadout.snap_damage(edge, damage_bonus)
	snap_hits.clear()
	snap_hit_player = false
	recovery = 105
	arena._release_captives(arena.chain_enemies)
	arena.roxy.reset_chain()
	arena._show_effect(33.0, snap_position)
	arena.ability_count += 1

func step_snap(arena: Arena) -> void:
	if recovery > 0:
		recovery -= 1
		meter = float(recovery) / 105.0
	if snap_direction == Vector2.ZERO:
		return
	var ball: Roxy.Ball = arena.roxy.balls[0]
	ball.position = snap_position
	ball.previous_position = snap_position
	if snap_delay > 0:
		snap_delay -= 1
		return
	var distance: float = minf(8.5, snap_travel)
	var next: Vector2 = snap_position + snap_direction * distance
	for enemy: Arena.Enemy in arena.enemies:
		if not snap_hits.has(enemy) and arena._hit_fraction(snap_position, next, enemy.position, 20.0) <= 1.0:
			snap_hits[enemy] = true
			arena._knock_enemy(enemy, snap_direction, snap_damage, 255.0, 0)
	if not snap_hit_player and arena._hit_fraction(snap_position, next, arena.player_position, 16.0) <= 1.0:
		snap_hit_player = true
		_risk_damage(arena, 2)
	snap_position = next
	ball.position = next
	snap_travel -= distance
	if snap_travel <= 0.0 or not arena.field.has_point(next):
		snap_direction = Vector2.ZERO
		snap_hits.clear()
		arena.roxy.reset(arena.player_position, arena.variant, arena.field)

func _risk_damage(arena: Arena, damage: int) -> void:
	# Character hazards have their own contact gates. Attack protection is for ordinary enemy hits.
	if damage > 0:
		arena.health = maxi(0, arena.health - damage)
		arena.hit_ticks = maxi(arena.hit_ticks, 35)
		arena.combat_effect.emit(&"damage")
