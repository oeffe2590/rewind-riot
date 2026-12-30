extends RefCounted

const Arena = preload("res://src/arena-state.gd")
const Pattern = Arena.EnemyPattern
const SNARE_RADIUS: float = 25.0
const MAGNET_RADIUS: float = 82.0
const INTRODUCTIONS: Array[Pattern] = [Pattern.STANDARD, Pattern.INTERCEPTOR, Pattern.SPLITTER,
	Pattern.MAGNET, Pattern.SHIELD_BEARER, Pattern.TRAPPER]

class Snare:
	var position: Vector2
	var arms_at: int
	var expires_at: int
	var spent: bool

var snares: Array[Snare] = []
var next_pack: int
var pack_positions: PackedVector2Array

static func discovery_id(enemy: Arena.Enemy) -> String:
	if enemy.pattern == Pattern.STANDARD:
		return "shooter" if enemy.is_ranged else "extra"
	return String(Pattern.keys()[enemy.pattern]).to_lower()

static func collection_entries() -> Array[Dictionary]:
	return [
		{"id": "extra", "name": "Statist", "hint": "Verfolgt dich direkt und schadet im Kontakt."},
		{"id": "shooter", "name": "Schütze", "hint": "Hält Abstand und schießt regelmäßige Einzelfeuer."},
		{"id": "charger", "name": "Charger", "hint": "Zeigt den Anlauf an und stürmt auf gerader Bahn."},
		{"id": "strafer", "name": "Strafer", "hint": "Umkreist dich beim Schießen."},
		{"id": "revenant", "name": "Wiedergänger", "hint": "Kehrt bei Midnight Massacre an einer früheren Kampfposition zurück."},
		{"id": "interceptor", "name": "Interceptor", "hint": "Markiert einen Punkt auf deinem Laufweg. Wechsle nach der Warnung die Richtung."},
		{"id": "splitter", "name": "Splitter", "hint": "Zerfällt beim Tod in zwei schnelle Fragmente."},
		{"id": "shard", "name": "Fragment", "hint": "Hat einen LP und bringt keine weiteren Credits oder EP."},
		{"id": "magnet", "name": "Magnet", "hint": "Sein violetter Ring zieht die umliegende Gruppe zusammen."},
		{"id": "shield_bearer", "name": "Shield Bearer", "hint": "Blockt Frontschüsse und deckt Verfolger in seinem Rücken."},
		{"id": "trapper", "name": "Trapper", "hint": "Verlass orange markierte Fallen, bevor sie rot werden."},
		{"id": "bulldozer", "name": "Bulldozer", "hint": "Weiche seitlich von der markierten Anlaufspur ab."},
		{"id": "sweeper", "name": "Sweeper", "hint": "Zeichnet den Fächer vor dem Schuss. Laufe durch eine Lücke."},
		{"id": "finale", "name": "Final Cut", "hint": "Wechselt zwischen Anlauf und Fächer. Sein Fall ist Pflicht für den VI-Sieg."},
	]

func reset() -> void:
	snares.clear()
	next_pack = 420
	pack_positions.clear()

func select_pattern(wave: int, wave_tick: int, roll: float) -> Pattern:
	if wave >= 2 and wave <= INTRODUCTIONS.size() and wave_tick < 40:
		return INTRODUCTIONS[wave - 1]
	if wave >= 2 and roll >= 0.94:
		return Pattern.INTERCEPTOR
	if wave >= 3 and roll >= 0.88 and roll < 0.94:
		return Pattern.SPLITTER
	if wave >= 4 and roll >= 0.81 and roll < 0.88:
		return Pattern.MAGNET
	if wave >= 5 and roll >= 0.73 and roll < 0.81:
		return Pattern.SHIELD_BEARER
	if wave >= 6 and roll >= 0.65 and roll < 0.73:
		return Pattern.TRAPPER
	return Pattern.STANDARD

func featured_pack_role(wave: int, index: int) -> Pattern:
	match index:
		0: return Pattern.SHIELD_BEARER if wave >= 5 else Pattern.INTERCEPTOR
		1: return Pattern.MAGNET
		2: return Pattern.TRAPPER if wave >= 6 else Pattern.SPLITTER
	return Pattern.STANDARD

func configure(enemy: Arena.Enemy, pattern: Pattern, tick: int) -> void:
	enemy.pattern = pattern
	enemy.special_tick = tick + 38
	match pattern:
		Pattern.MAGNET, Pattern.SHIELD_BEARER:
			enemy.health += 1
		Pattern.SHARD:
			enemy.health = 1

func step(arena: Arena) -> void:
	for snare: Snare in snares.duplicate():
		if arena.tick >= snare.expires_at:
			snares.erase(snare)
		elif not snare.spent and arena.tick >= snare.arms_at and 				snare.position.distance_squared_to(arena.player_position) <= SNARE_RADIUS * SNARE_RADIUS:
			snare.spent = true
			arena._hurt_player(1)
			arena._show_effect(SNARE_RADIUS, snare.position)
	for magnet: Arena.Enemy in arena.enemies:
		if magnet.pattern != Pattern.MAGNET or magnet.health <= 0 or magnet.is_captured:
			continue
		var cycle: int = posmod(arena.tick - magnet.special_tick, 168)
		if cycle >= 42 or arena.tick < magnet.special_tick:
			continue
		for enemy: Arena.Enemy in arena.enemies:
			if enemy == magnet or enemy.pattern in [Pattern.MAGNET, Pattern.ELITE] or enemy.is_captured or enemy.health <= 0:
				continue
			var distance: float = enemy.position.distance_squared_to(magnet.position)
			if distance < MAGNET_RADIUS * MAGNET_RADIUS and distance > 15.0 * 15.0:
				enemy.position = enemy.position.move_toward(magnet.position, 2.4)

func move(arena: Arena, enemy: Arena.Enemy, direction: Vector2, distance_squared: float,
		speed: float, travel: Vector2, speed_factor: float = 1.0) -> bool:
	match enemy.pattern:
		Pattern.INTERCEPTOR:
			if arena.tick >= enemy.special_tick and distance_squared < 178.0 * 178.0:
				var bounds: Rect2 = arena.field.grow(-10.0)
				enemy.special_target = (arena.player_position + (travel * 34.0).limit_length(94.0)).clamp(bounds.position, bounds.end)
				enemy.special_tick = arena.tick + 138
			var remaining: int = enemy.special_tick - arena.tick
			if remaining > 108:
				return true
			if remaining > 70:
				enemy.position = enemy.position.move_toward(enemy.special_target, 3.4 * speed_factor)
				return true
			speed *= 0.84
		Pattern.MAGNET:
			speed *= 0.76
		Pattern.SPLITTER:
			speed *= 0.88
		Pattern.SHARD:
			speed *= 1.33
		Pattern.SHIELD_BEARER:
			var facing: Vector2 = enemy.charge_direction
			if facing == Vector2.ZERO:
				enemy.charge_direction = direction
			elif direction != Vector2.ZERO and (arena.tick - enemy.special_tick) % 80 < 40:
				enemy.charge_direction = facing.rotated(clampf(facing.angle_to(direction), -0.035, 0.035))
			speed *= 0.76
		Pattern.TRAPPER:
			if arena.tick >= enemy.special_tick and distance_squared < 160.0 * 160.0 and snares.size() < 3:
				enemy.special_tick = arena.tick + 184
				var snare := Snare.new()
				snare.position = enemy.position
				snare.arms_at = arena.tick + 35
				snare.expires_at = snare.arms_at + 86
				snares.append(snare)
			speed *= 0.88
		_:
			return false
	enemy.position += direction * speed * Arena.STEP_SECONDS
	return true

func split(arena: Arena, defeated: Arena.Enemy) -> void:
	var bounds: Rect2 = arena.field.grow(-10.0)
	var flank: Vector2 = (arena.player_position - defeated.position).normalized().orthogonal()
	if flank == Vector2.ZERO:
		flank = Vector2.RIGHT
	for side: int in [-1, 1]:
		var position: Vector2 = (defeated.position + flank * side * 13.0).clamp(bounds.position, bounds.end)
		arena.add_enemy(position, false)
		var shard: Arena.Enemy = arena.enemies.back()
		configure(shard, Pattern.SHARD, arena.tick)
		shard.knockback = flank * side * 68.0
	arena._show_effect(30.0, defeated.position)

func projectile_target(arena: Arena, target: Arena.Enemy, travel: Vector2) -> Arena.Enemy:
	if target.pattern == Pattern.SHIELD_BEARER:
		return target
	for bearer: Arena.Enemy in arena.enemies:
		if bearer.pattern != Pattern.SHIELD_BEARER or bearer.health <= 0 or bearer.is_captured:
			continue
		var behind: Vector2 = target.position - bearer.position
		if behind.length_squared() <= 39.0 * 39.0 and behind.normalized().dot(travel) > 0.78 				and bearer.charge_direction.dot(travel) < -0.65:
			return bearer
	return target
