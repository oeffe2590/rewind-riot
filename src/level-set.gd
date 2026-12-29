extends RefCounted

const Arena = preload("res://src/arena-state.gd")

enum Kind { MEDIC, TURBINE, POWER, DROP, TRUSS, SENTRY }

class Set:
	var kind: Kind
	var title: String
	var description: String
	var color: Color
	var position: Vector2
	var radius: float

	func _init(type: Kind, name: String, detail: String, tint: Color, center: Vector2, reach: float) -> void:
		kind = type
		title = name
		description = detail
		color = tint
		position = center
		radius = reach

var active: Set
var active_position: Vector2
var segment: int = -1
var next_use: int
var spent: bool

static func catalog() -> Array[Set]:
	return [
		Set.new(Kind.MEDIC, "First Aid Set", "Kreuz · Betreten heilt einmal 2 LP.", Color("#72dca7"), Vector2(193, 128), 33.0),
		Set.new(Kind.TURBINE, "Wind Tunnel", "Pfeile · Auf dem Feld läufst du schneller.", Color("#77cde6"), Vector2(423, 234), 67.0),
		Set.new(Kind.POWER, "Power Station", "Ring · Betreten gibt kurz Trefferschutz.", Color("#f3c363"), Vector2(455, 131), 36.0),
		Set.new(Kind.DROP, "Drop Stage", "Klappe · Die markierte Fläche trifft Gegner.", Color("#f88f88"), Vector2(204, 230), 57.0),
		Set.new(Kind.TRUSS, "Rigging Yard", "Gitter · Gegner im Feld laufen langsamer.", Color("#c998f3"), Vector2(405, 151), 69.0),
		Set.new(Kind.SENTRY, "Backlot Tower", "Turm · Schießt regelmäßig auf nahe Gegner.", Color("#f39fd3"), Vector2(250, 214), 117.0),
	]

func reset() -> void:
	active = null
	active_position = Vector2.ZERO
	segment = -1
	next_use = 0
	spent = false

func step(arena: Arena, sets: Array[Set], wave_tick: int, wave_ticks: int, move: Vector2) -> Vector2:
	if sets.is_empty():
		return move
	var index: int = mini(sets.size() - 1, floori(float(wave_tick * sets.size()) / wave_ticks))
	if index != segment:
		active = sets[index]
		active_position = active.position
		if arena.field != Arena.FIELD:
			var relative: Vector2 = (active.position - Arena.FIELD.position) / Arena.FIELD.size
			active_position = arena.field.position + arena.field.size * relative
		segment = index
		next_use = wave_tick
		spent = false
	var is_inside: bool = active_position.distance_squared_to(arena.player_position) <= active.radius * active.radius
	match active.kind:
		Kind.MEDIC:
			if is_inside and not spent and arena.health < arena.max_health:
				arena.health = mini(arena.max_health, arena.health + 2)
				spent = true
				arena._show_effect(38.0, active_position)
		Kind.TURBINE:
			if is_inside:
				return move * 1.22
		Kind.POWER:
			if is_inside and wave_tick >= next_use:
				arena.shield_ticks = maxi(arena.shield_ticks, 80)
				next_use = wave_tick + 240
		Kind.DROP:
			if wave_tick >= next_use:
				var did_hit: bool
				for enemy: Arena.Enemy in arena.enemies:
					if _contains(enemy) and not enemy.is_captured and enemy.health > 0:
						arena._knock_enemy(enemy, (enemy.position - active_position).normalized(), 3, 125.0, 0)
						did_hit = true
				if did_hit:
					arena._show_effect(active.radius, active_position)
					next_use = wave_tick + 80
		Kind.SENTRY:
			if wave_tick >= next_use:
				for enemy: Arena.Enemy in arena.enemies:
					if _contains(enemy) and not enemy.is_captured and enemy.health > 0:
						arena.add_projectile(active_position, (enemy.position - active_position).normalized() * 260.0,
							Arena.Faction.ECHO, 2)
						next_use = wave_tick + 38
						break
	return move

func adjust_speed(enemy: Arena.Enemy, speed: float) -> float:
	return speed * 0.53 if active != null and active.kind == Kind.TRUSS and _contains(enemy) else speed

func _contains(enemy: Arena.Enemy) -> bool:
	return active_position.distance_squared_to(enemy.position) <= active.radius * active.radius
