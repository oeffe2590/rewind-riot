extends RefCounted

const State = preload("res://src/director-state.gd")
const Warnings = preload("res://src/director-warnings.gd")
const Run = State.Run
const Fighter = State.Fighter

var rng := RandomNumberGenerator.new()
var warnings := Warnings.new()
var bold: bool
var novice: bool
var move := Vector2.ZERO
var held: bool
var pressed: bool
var next_look: int
var ability_until: int
var next_attempt: int
var attempts: int
var hesitations: int
var reversals: int

func _init(seed_value: int, style: String) -> void:
	bold = style == "bold"
	novice = style == "novice"
	rng.seed = seed_value * 37 + (241 if novice else 19 if bold else 73)

func reset_scene() -> void:
	move = Vector2.ZERO
	held = false
	pressed = false
	next_look = 0
	ability_until = 0
	next_attempt = 0

func react(state: State, visible: Rect2) -> void:
	pressed = false
	if state.tick < next_look:
		return
	if novice:
		_react_as_novice(state, visible)
		return
	next_look = state.tick + rng.randi_range(10, 23)
	var player: Vector2 = state.player_position
	var crowd: Array[Vector2] = []
	var urgent: Array[Vector2] = []
	var nearest := Vector2.ZERO
	var nearest_distance: float = 112.0
	for enemy: State.Enemy in state.enemies:
		if enemy.is_captured or not visible.has_point(enemy.position):
			continue
		var distance: float = player.distance_to(enemy.position)
		if distance < 125.0:
			crowd.append(enemy.position)
		if distance < nearest_distance:
			nearest = enemy.position
			nearest_distance = distance
	for shot: State.Projectile in state.projectiles:
		if shot.faction == State.Faction.HOSTILE and visible.has_point(shot.position) and player.distance_to(shot.position) < 106:
			urgent.append(shot.position + shot.velocity * 0.22)
	for cue: State.Films.Cue in state.films.cues:
		if visible.has_point(cue.position) and player.distance_to(cue.position) < 105:
			urgent.append(cue.position)
	for snare: State.Enemies.Snare in state.enemy_roles.snares:
		if not snare.spent and visible.has_point(snare.position):
			urgent.append(snare.position)
	for pile: State.Risk.Pile in state.risk.piles:
		if visible.has_point(pile.position) and (player - pile.position).normalized().dot(pile.direction) > 0.47:
			urgent.append(pile.position + pile.direction * 27.0)
	if state.risk.fracture_warning > 0:
		for index: int in range(0, state.risk.fracture.size(), 8):
			var point: Vector2 = state.risk.fracture[index]
			if visible.has_point(point) and point.distance_to(player) < 65:
				urgent.append(point)
	if state.risk.snap_direction != Vector2.ZERO:
		var end: Vector2 = state.risk.snap_position + state.risk.snap_direction * state.risk.snap_travel
		var point: Vector2 = Geometry2D.get_closest_point_to_segment(player, state.risk.snap_position, end)
		if visible.has_point(point):
			urgent.append(point)
	var pickup := Vector2.ZERO
	var pickup_distance: float = 90.0 if bold else 68.0
	for crystal: Vector2 in state.crystals:
		var distance: float = crystal.distance_to(player)
		if distance < pickup_distance and visible.has_point(crystal):
			pickup = crystal
			pickup_distance = distance
	var away := Vector2.ZERO
	for marker: Warnings.Marker in warnings.collect(state, visible):
		away -= marker.direction
	var old_move: Vector2 = move
	if rng.randf() < (0.095 if bold else 0.055):
		hesitations += 1
		move = Vector2.ZERO if rng.randf() < 0.5 else move
	else:
		var best: float = -INF
		for index: int in range(8):
			var direction: Vector2 = Vector2.from_angle(index * TAU / 8.0).snapped(Vector2.ONE).normalized()
			var destination: Vector2 = player + direction * 38.0
			var score: float = rng.randf_range(-6.0, 6.0) + direction.dot(old_move) * 9.0 + direction.dot(away) * 16.0
			# Camera crop edges are open. Only walls visible in the crop limit the move.
			var walls: Rect2 = state.field.grow(-25.0)
			score -= destination.distance_to(destination.clamp(walls.position, walls.end)) * 1.8
			for danger: Vector2 in urgent:
				score -= maxf(0.0, 42.0 - destination.distance_to(danger)) * 1.55
			for enemy: Vector2 in crowd:
				score -= maxf(0.0, (27.0 if bold else 38.0) - destination.distance_to(enemy)) * 1.15
			if pickup != Vector2.ZERO:
				score += direction.dot(player.direction_to(pickup)) * (14.0 if bold else 9.0)
			if nearest != Vector2.ZERO and (state.fighter != Fighter.Kind.ECHO or bold):
				var gap: float = 24.0 if state.fighter == Fighter.Kind.KNOX else 57.0
				score -= absf(destination.distance_to(nearest) - gap) * (0.45 if bold else 0.23)
			if state.risk.pushing != null:
				var straight: float = direction.dot(state.risk.pushing.direction)
				var room: float = player.distance_to((player + state.risk.pushing.direction * 57.0).clamp(walls.position, walls.end))
				score += straight * (15.0 if room > 52.0 and state.risk.pushing.captives.size() < 4 else -8.0)
			if score > best:
				best = score
				move = direction
		if old_move.dot(move) < -0.5:
			reversals += 1
	_update_ability(state, nearest_distance)

func _react_as_novice(state: State, visible: Rect2) -> void:
	next_look = state.tick + rng.randi_range(19, 44)
	var player: Vector2 = state.player_position
	var nearest := Vector2.ZERO
	var distance: float = 65.0
	for enemy: State.Enemy in state.enemies:
		if enemy.is_captured or not visible.has_point(enemy.position):
			continue
		var gap: float = player.distance_to(enemy.position)
		if gap < distance:
			distance = gap
			nearest = enemy.position
	for shot: State.Projectile in state.projectiles:
		if shot.faction == State.Faction.HOSTILE and visible.has_point(shot.position):
			var gap: float = player.distance_to(shot.position)
			if gap < minf(distance, 33.0):
				distance = gap
				nearest = shot.position
	var old_move: Vector2 = move
	var roll: float = rng.randf()
	if roll < 0.12:
		hesitations += 1
		move = Vector2.ZERO
	elif nearest != Vector2.ZERO and distance < 43.0 and move.dot(player.direction_to(nearest)) > -0.15:
		move = player.direction_to(nearest).orthogonal() * (-1.0 if rng.randf() < 0.5 else 1.0)
	elif move == Vector2.ZERO or roll < 0.29:
		move = Vector2.from_angle(rng.randi_range(0, 7) * TAU / 8.0)
	elif not state.field.grow(-14.0).has_point(player + move * 36.0):
		move = player.direction_to(visible.get_center())
	elif roll > 0.66:
		for crystal: Vector2 in state.crystals:
			if visible.has_point(crystal) and player.distance_to(crystal) < 38.0:
				move = player.direction_to(crystal)
				break
	move = move.snapped(Vector2.ONE).normalized()
	reversals += int(move.dot(old_move) < -0.5)
	if held:
		held = state.tick < ability_until
	elif state.tick >= next_attempt:
		next_attempt = state.tick + rng.randi_range(65, 195)
		if nearest != Vector2.ZERO or rng.randf() < 0.40:
			pressed = true
			attempts += 1
			held = not state.is_slingshot() and state.fighter != Fighter.Kind.KNOX
			ability_until = state.tick + rng.randi_range(14, 177)

func _update_ability(state: State, distance: float) -> void:
	if held:
		var roxy_release: bool = state.fighter == Fighter.Kind.ROXY and not state.is_slingshot() 			and state.risk.meter >= State.Loadout.surge_threshold(state.run.rank(&"edge")) + (0.18 if bold else 0.05)
		if state.tick >= ability_until or roxy_release:
			held = false
		return
	if state.tick < next_attempt:
		return
	var use: bool
	if state.is_slingshot():
		use = state.roxy.charge >= 0.30 and distance < 100 and move != Vector2.ZERO
	elif state.fighter == Fighter.Kind.ROXY:
		use = state.roxy.chain_phase == State.Roxy.ChainPhase.FREE and distance < 95
		ability_until = state.tick + rng.randi_range(49, 126)
	elif state.fighter == Fighter.Kind.ECHO:
		use = distance < 108 and (bold or (state.risk.meter < 0.64 and state.risk.recovery == 0))
		ability_until = state.tick + (rng.randi_range(65, 138) if bold else rng.randi_range(13, 35))
	else:
		use = state.run.rank(&"human_cannonball") > 0 and not state.risk.piles.is_empty()
	next_attempt = state.tick + rng.randi_range(35, 100)
	if use:
		attempts += 1
		pressed = true
		held = not state.is_slingshot() and state.fighter != Fighter.Kind.KNOX
		next_attempt = maxi(next_attempt, ability_until + 20) if held else next_attempt

func choose(state: State) -> int:
	var shop: bool = state.run.phase == Run.Phase.SHOP
	if novice:
		var options := PackedInt32Array()
		for index: int in range(state.run.offers.size()):
			if state.run.phase == Run.Phase.FILM or state.preview_offer(index).can_confirm:
				options.append(index)
		if options.is_empty() or (shop and rng.randf() < 0.18):
			return -1
		return options[rng.randi_range(0, options.size() - 1)]
	var best: float = 2.0 if shop else -INF
	var choice: int = -1
	for index: int in range(state.run.offers.size()):
		var card: Run.Catalog.Card = state.run.offers[index]
		var score: float = rng.randf_range(0, 12)
		if state.run.phase == Run.Phase.FILM:
			score += (4.0 if bold else -3.0) * (card.tier - 1)
			if not bold and state.health * 2 < state.max_health and card.tier > 1:
				score -= 4.0
		else:
			var preview: State.OfferPreview = state.preview_offer(index)
			if not preview.can_confirm:
				continue
			match card.id:
				&"health", &"dodge", &"speed": score += 4.0 if bold else 8.0
				&"damage", &"copies", &"impact", &"reach": score += 8.0 if bold else 4.0
				&"heal", &"heal_now": score += 13.0 * (1.0 - float(state.health) / state.max_health)
			if shop:
				score -= 7.0 * float(preview.price) / maxi(1, state.run.credits)
				if card.id in [&"human_cannonball", &"spiderweb", &"butterfly", &"critical_mass", &"puppeteer"]:
					score += 6.0
		if score > best:
			best = score
			choice = index
	return choice
