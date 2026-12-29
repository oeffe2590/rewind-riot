extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const Run = preload("res://src/director-run.gd")

class Afterimage:
	var position: Vector2
	var aim: Vector2
	var born: int
	var fired: bool

class Web:
	var start: Vector2
	var end: Vector2
	var expires: int
	var caught: Dictionary[Arena.Enemy, bool] = {}

class Puppet:
	var enemy: Arena.Enemy
	var expires: int
	var next_hit: int

var afterimages: Array[Afterimage] = []
var shatter: PackedVector2Array
var shatter_until: int
var next_afterimage: int
var webs: Array[Web] = []
var puppets: Array[Puppet] = []
var was_reeling: bool
var small_ball: Arena.Roxy.Ball
var afterimage_count: int
var shatter_count: int
var shade_shatter_count: int
var web_catch_count: int
var web_recruit_count: int
var puppet_hits: int

func reset() -> void:
	afterimages.clear()
	shatter.clear()
	shatter_until = 0
	next_afterimage = 0
	webs.clear()
	puppets.clear()
	was_reeling = false
	small_ball = null
	afterimage_count = 0
	shatter_count = 0
	shade_shatter_count = 0
	web_catch_count = 0
	web_recruit_count = 0
	puppet_hits = 0

func step_afterimages(arena: Arena, can_create: bool) -> void:
	if can_create and arena.tick >= next_afterimage and afterimages.size() < 4 and not arena.tape.shot_positions.is_empty():
		var image := Afterimage.new()
		image.position = arena.tape.shot_positions[0]
		image.aim = arena.tape.shot_directions[0]
		image.born = arena.tick
		afterimages.append(image)
		next_afterimage = arena.tick + 20
		afterimage_count += 1
	for image: Afterimage in afterimages.duplicate():
		if arena.tick >= image.born + 65:
			afterimages.erase(image)
		elif not image.fired and arena.tick >= image.born + 12:
			image.fired = true
			arena.add_projectile(image.position, image.aim * 252.0, Arena.Faction.ECHO, 1)
			arena.projectiles.back().weapon_damage_units = arena._weapon_damage_units(
				Arena.Faction.ECHO, arena.settings.copy_count + 2)

func break_copies(arena: Arena, copies: PackedVector2Array, can_burst: bool) -> void:
	if can_burst:
		shatter = copies.duplicate()
		shade_shatter_count += afterimages.size()
		for image: Afterimage in afterimages:
			shatter.append(image.position)
		shatter_count += shatter.size()
		shatter_until = arena.tick + 19
		for enemy: Arena.Enemy in arena.enemies:
			for origin: Vector2 in shatter:
				if enemy.position.distance_squared_to(origin) <= 34.0 * 34.0:
					arena._knock_enemy(enemy, (enemy.position - origin).normalized(), 3, 125.0, 0)
					break
	afterimages.clear()

func step_roxy(arena: Arena, run: Run, is_reeling: bool) -> void:
	if is_reeling and not was_reeling:
		var start: Vector2 = arena.roxy.balls[0].position
		if run.rank(&"spiderweb") > 0 and start.distance_squared_to(arena.player_position) >= 20.0 * 20.0:
			if webs.size() == 2:
				webs.pop_front()
			var web := Web.new()
			web.start = start
			web.end = arena.player_position
			web.expires = arena.tick + 142
			webs.append(web)
		if run.rank(&"puppeteer") > 0:
			for enemy: Arena.Enemy in arena.chain_enemies.duplicate():
				if puppets.size() >= (1 if not webs.is_empty() else 2):
					break
				if _recruit(arena, enemy):
					arena.chain_enemies.erase(enemy)
	was_reeling = is_reeling
	for web: Web in webs.duplicate():
		if arena.tick >= web.expires:
			webs.erase(web)
			continue
		for enemy: Arena.Enemy in arena.enemies:
			if web.caught.size() >= 12:
				break
			if enemy.is_captured or enemy.health <= 0 or web.caught.has(enemy):
				continue
			var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.position, web.start, web.end)
			if enemy.position.distance_squared_to(closest) <= 12.0 * 12.0:
				web.caught[enemy] = true
				web_catch_count += 1
				arena._knock_enemy(enemy, (closest - enemy.position).normalized(), 1, 46.0, 0)
				if run.rank(&"puppeteer") > 0 and _recruit(arena, enemy):
					web_recruit_count += 1
	for puppet: Puppet in puppets.duplicate():
		var fighter: Arena.Enemy = puppet.enemy
		if arena.tick >= puppet.expires or fighter.health <= 0:
			fighter.is_captured = false
			fighter.capture_protected_until = arena.tick + 110
			fighter.shot_tick = maxi(fighter.shot_tick, arena.tick + 70)
			fighter.knockback = (fighter.position - arena.player_position).normalized() * 110.0
			puppets.erase(puppet)
			continue
		var closest: Arena.Enemy = null
		var distance: float = 72.0 * 72.0
		for enemy: Arena.Enemy in arena.enemies:
			if enemy.health > 0 and not enemy.is_captured:
				var candidate: float = enemy.position.distance_squared_to(fighter.position)
				if candidate < distance:
					closest = enemy
					distance = candidate
		if closest != null:
			var offset: Vector2 = closest.position - fighter.position
			if distance > 20.0 * 20.0:
				fighter.position += offset.normalized() * 1.9
			elif arena.tick >= puppet.next_hit:
				arena._knock_enemy(closest, offset.normalized(), 2 + run.rank(&"damage"), 103.0, 0)
				arena._show_effect(18.0, fighter.position)
				puppet.next_hit = arena.tick + 24
				puppet_hits += 1

func entangles(enemy: Arena.Enemy) -> bool:
	for web: Web in webs:
		if web.caught.has(enemy):
			return true
	return false

func _recruit(arena: Arena, enemy: Arena.Enemy) -> bool:
	if puppets.size() >= 2 or enemy.health <= 0 or enemy.has_been_puppet or enemy.pattern == Arena.EnemyPattern.ELITE:
		return false
	var puppet := Puppet.new()
	puppet.enemy = enemy
	puppet.expires = arena.tick + 150
	puppet.next_hit = arena.tick
	enemy.has_been_puppet = true
	enemy.is_captured = true
	enemy.knockback = Vector2.ZERO
	puppets.append(puppet)
	return true

func swing_small_ball(arena: Arena, travel: Vector2) -> void:
	var main: Arena.Roxy.Ball = arena.roxy.balls[0]
	var arm: Vector2 = arena.player_position - main.position
	var direction: Vector2 = arm.normalized() if arm.length_squared() > 25.0 else arena.player_facing.orthogonal()
	var bounds: Rect2 = Arena.FIELD.grow(-6.0)
	var target: Vector2 = (arena.player_position + direction.rotated(0.52) * 29.0).clamp(bounds.position, bounds.end)
	if small_ball == null:
		small_ball = Arena.Roxy.Ball.new()
		small_ball.position = target
	small_ball.previous_position = small_ball.position
	small_ball.position = small_ball.position.move_toward(target, 7.0 if travel.length_squared() > 0.01 else 1.0)
	small_ball.swing_speed = small_ball.position.distance_to(small_ball.previous_position) / Arena.STEP_SECONDS
	arena._sweep_ball(small_ball)
