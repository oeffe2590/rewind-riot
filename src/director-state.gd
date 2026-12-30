extends "res://src/arena-state.gd"

const Run = preload("res://src/director-run.gd")
const Catalog = Run.Catalog
const Loadout = preload("res://src/director-loadout.gd")
const Risk = preload("res://src/director-risk.gd")
const Films = preload("res://src/film-effects.gd")
const Props = preload("res://src/director-props.gd")
const Enemies = preload("res://src/director-enemies.gd")
const Elite = preload("res://src/elite-encounter.gd")
const Profile = preload("res://src/arena-profile.gd")
const WAVE_SPEED_BONUS: Array[float] = [0.0, 3.0, 6.0, 9.0, 11.0, 13.0, 15.0, 18.0, 21.0, 23.0]
const WAVE_HEALTH_BONUS: Array[int] = [0, 0, 1, 1, 1, 2, 2, 2, 3, 3]
const OPENING_XP: int = 5
const DAMAGE_UNITS_PER_HP: int = Loadout.DAMAGE_UNITS_PER_HP
const DEFAULTS = preload("res://src/default-settings.tres")

var profile: Profile.Kind = Profile.Kind.CLASSIC
var run := Run.new()
var risk := Risk.new()
var props := Props.new()
var films := Films.new()
var enemy_roles := Enemies.new()
var elite := Elite.new()
var sets := Run.LevelSet.new()
var previous_player_position: Vector2
var pending_kills: Array[Enemy] = []
var anchor_needs_release: bool
var dodge_rng := RandomNumberGenerator.new()
var dodge_count: int
var dodge_flash_until: int

func prepare(kind: Fighter.Kind, run_seed: int, arena_profile: Profile.Kind = Profile.Kind.CLASSIC) -> void:
	profile = arena_profile
	_set_field(Profile.field(profile))
	var rules: Settings = DEFAULTS.duplicate()
	rules.seed_value = run_seed
	rules.max_health = 12 if kind == Fighter.Kind.ROXY else 10
	rules.player_speed = 143.0
	rules.shots_per_second = 5.0
	rules.delay_seconds = 0.85
	var core: int = [Tape.Mode.ORIGINAL, Knox.PILE_UP, Roxy.Mode.CLOTHESLINE][kind]
	run.prepare(kind, run_seed)
	dodge_rng.seed = run_seed + 81173
	dodge_count = 0
	dodge_flash_until = 0
	films.reset_run(run_seed)
	elite.prepare(run_seed)
	enemy_roles.reset()
	pending_kills.clear()
	sets.reset()
	risk.reset()
	props.reset()
	anchor_needs_release = false
	roxy.anchor_limit = Roxy.MAX_CHAIN_LENGTH
	reset(rules, core, kind)

func begin_scene(index: int) -> bool:
	if not run.begin_scene(index):
		return false
	films.reset_scene()
	elite.reset_scene()
	enemy_roles.reset()
	shield_ticks = 0
	pending_kills.clear()
	sets.reset()
	risk.reset()
	props.reset()
	anchor_needs_release = false
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	player_position = field.get_center()
	_reset_ability()
	_start_wave(run.wave)
	risk.bowling_alley = run.rank(&"bowling_alley") > 0
	risk.critical_mass = run.rank(&"critical_mass") > 0
	risk.gravity_assist = run.has_stunt(&"gravity")
	hit_ticks = 40
	if run.has_stunt(&"backlot"):
		shield_ticks = 60 * (run.stunt_rank(&"backlot") + 3)
	return true

func step(move: Vector2, aim: Vector2, ability_pressed: bool = false, ability_held: bool = false) -> void:
	if run.phase != Run.Phase.PLAY:
		return
	var before: int = kills
	enemy_roles.step(self)
	var copy_count: int = settings.copy_count
	if fighter == Fighter.Kind.ECHO:
		var has_butterfly: bool = run.rank(&"butterfly") > 0
		var copies: PackedVector2Array = tape.copies.duplicate() if has_butterfly else PackedVector2Array()
		settings.copy_count = risk.echo_input(self, ability_pressed, ability_held, run.rank(&"stability"))
		if risk.fracture_warning == Risk.FRACTURE_WARNING_TICKS:
			props.break_copies(self, copies, has_butterfly)
	elif fighter == Fighter.Kind.KNOX and ability_pressed and run.rank(&"human_cannonball") > 0:
		risk.launch_knox(self)
	if not ability_held:
		anchor_needs_release = false
	var can_anchor: bool = not anchor_needs_release and risk.recovery == 0
	previous_player_position = player_position
	var movement: Vector2 = films.move_player(self, run, move)
	var set_movement: Vector2 = sets.step(self, run.active_sets, run.wave_tick, Run.WAVE_TICKS, movement)
	var speed: float = settings.player_speed
	if films.crosswind_boost > 0:
		settings.player_speed *= 1.22 + 0.06 * (run.stunt_rank(&"crosswind") - 1)
	if set_movement.length_squared() > movement.length_squared():
		settings.player_speed *= 1.22
	super.step(movement, aim, ability_pressed, ability_held and can_anchor)
	settings.player_speed = speed
	var recorded: int = before
	while not pending_kills.is_empty():
		var defeated: Array[Enemy] = pending_kills.duplicate()
		pending_kills.clear()
		for enemy: Enemy in defeated:
			if enemy.pattern == EnemyPattern.SPLITTER:
				enemy_roles.split(self, enemy)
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
			health = mini(max_health, health + cut_recovery())
		if wave == 1:
			experience += OPENING_XP
		run.finish_scene(experience, health < max_health)

class OfferPreview:
	var card: Catalog.Card
	var location: Run.LevelSet.Set
	var before: Dictionary[StringName, float]
	var after: Dictionary[StringName, float]
	var projected_ranks: Dictionary[StringName, int]
	var price: int
	var balance: int
	var next_reroll_price: int
	var can_confirm: bool
	var was_bought: bool
	var unavailable_reason: String

func current_loadout() -> Loadout:
	var loadout := Loadout.new()
	loadout.health = health
	loadout.max_health = max_health
	loadout.speed = settings.player_speed
	loadout.shot_rate = settings.shots_per_second
	loadout.copies = settings.copy_count
	loadout.anchor_limit = roxy.anchor_limit
	loadout.ranks = run.upgrades.duplicate()
	return loadout

func preview_offer(index: int) -> OfferPreview:
	if run.phase not in [Run.Phase.SHOP, Run.Phase.LEVEL] or index < 0 or index >= run.offers.size():
		return null
	var preview := OfferPreview.new()
	preview.card = run.offers[index]
	var loadout: Loadout = current_loadout()
	preview.before = loadout.values(fighter)
	preview.balance = run.credits
	preview.next_reroll_price = run.reroll_price()
	var can_project: bool
	if run.phase == Run.Phase.SHOP:
		preview.was_bought = run.purchased.has(preview.card.id)
		preview.price = run.item_price(preview.card) if not preview.was_bought else 0
		preview.can_confirm = run.can_buy(preview.card, health < max_health)
		can_project = not preview.was_bought and run.is_shop_offer_usable(preview.card, health < max_health)
		if preview.was_bought:
			preview.unavailable_reason = "Bereits gekauft"
		elif preview.card.id == &"heal_now" and health >= max_health:
			preview.unavailable_reason = "LP bereits voll"
		elif not can_project:
			preview.unavailable_reason = "Limit erreicht oder nicht mehr verfügbar"
		elif run.credits < preview.price:
			preview.unavailable_reason = "Es fehlen %d Cr" % (preview.price - run.credits)
	else:
		preview.can_confirm = run.level_offer(index) != null
		can_project = preview.can_confirm
		if index < run.set_offers.size():
			preview.location = run.set_offers[index]
		if not preview.can_confirm:
			preview.unavailable_reason = "Upgrade nicht verfügbar"
	if can_project:
		Run.grant_rank(loadout.ranks, preview.card)
		loadout.apply_physical_effect(preview.card, fighter)
		if preview.can_confirm and run.phase == Run.Phase.SHOP:
			preview.balance -= preview.price
			preview.next_reroll_price = run.reroll_price(1)
	preview.after = loadout.values(fighter)
	preview.projected_ranks = loadout.ranks
	return preview

func apply_card(card: Catalog.Card) -> void:
	if card == null:
		return
	var loadout: Loadout = current_loadout()
	loadout.apply_physical_effect(card, fighter)
	health = loadout.health
	max_health = loadout.max_health
	settings.player_speed = loadout.speed
	settings.shots_per_second = loadout.shot_rate
	settings.copy_count = loadout.copies
	roxy.anchor_limit = loadout.anchor_limit

func _update_wave() -> void:
	if spawns_enabled:
		elite.update(self, run.wave_tick)
	if spawns_enabled and wave >= 4:
		if run.wave_tick == enemy_roles.next_pack - 52 and enemies.size() < Profile.PACK_LIMITS[profile]:
			_warn_pack()
		if run.wave_tick >= enemy_roles.next_pack:
			enemy_roles.next_pack += Profile.PACK_INTERVALS[profile]
			if not enemy_roles.pack_positions.is_empty():
				for position: Vector2 in enemy_roles.pack_positions:
					add_enemy(position, false)
				enemy_roles.pack_positions.clear()
	if not spawns_enabled or tick < next_spawn_tick or enemies.size() >= Profile.SPAWN_LIMITS[profile]:
		return
	var inset: Rect2 = field.grow(-8.0)
	var side: int = rng.randi_range(0, 3)
	var fraction: float = rng.randf()
	var spawn: Vector2
	match side:
		0: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.position.y)
		1: spawn = Vector2(inset.end.x, lerpf(inset.position.y, inset.end.y, fraction))
		2: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.end.y)
		_: spawn = Vector2(inset.position.x, lerpf(inset.position.y, inset.end.y, fraction))
	if spawn.distance_to(player_position) < 70.0:
		spawn = field.get_center() * 2.0 - spawn
	var roll: float = rng.randf()
	var pattern: EnemyPattern = enemy_roles.select_pattern(wave, run.wave_tick, roll)
	var ranged: bool = pattern == EnemyPattern.STANDARD and wave > 1 and roll < minf(0.21, 0.12 + wave * 0.04)
	add_enemy(spawn, ranged)
	var enemy: Enemy = enemies.back()
	if pattern != EnemyPattern.STANDARD:
		enemy_roles.configure(enemy, pattern, tick)
	elif wave >= 3 and ranged and roll < 0.11:
		enemy.pattern = EnemyPattern.STRAFER
	elif wave >= 2 and roll >= (0.73 if wave < 5 else 0.59):
		enemy.pattern = EnemyPattern.CHARGER
		enemy.health += 1
	next_spawn_tick = tick + Profile.spawn_interval(profile, wave)

func _warn_pack() -> void:
	var bounds: Rect2 = field.grow(-10.0)
	var along: Vector2 = (field.get_center() - player_position).normalized()
	if player_position.distance_squared_to(field.get_center()) < 112.0 * 112.0:
		along = Vector2.LEFT if player_position.x > field.get_center().x else Vector2.RIGHT
		if profile != Profile.Kind.CLASSIC:
			var turn: int = roundi(enemy_roles.next_pack / float(Profile.PACK_INTERVALS[profile]))
			along = along.rotated(turn * PI * 0.5).snapped(Vector2.ONE)
	var half_width: int = Profile.PACK_HALF_WIDTHS[profile]
	var center: Vector2 = player_position + along * 126.0
	if profile != Profile.Kind.CLASSIC:
		var margin: Vector2 = along.abs() * 28.0 + along.orthogonal().abs() * half_width * 12.0
		center = center.clamp(bounds.position + margin, bounds.end - margin)
	else:
		center = center.clamp(bounds.position, bounds.end)
	var flank: Vector2 = along.orthogonal()
	for slot: int in range(-half_width, half_width + 1):
		for depth: int in range(3 if wave >= 7 else 2):
			var position: Vector2 = center + flank * slot * 12.0 + along * depth * 14.0
			enemy_roles.pack_positions.append(position.clamp(bounds.position, bounds.end))

func add_enemy(position: Vector2, is_ranged: bool) -> void:
	super.add_enemy(position, is_ranged)
	enemies.back().health = (2 if is_ranged else 1) + WAVE_HEALTH_BONUS[wave - 1]

func cut_recovery() -> int:
	return Loadout.cut_recovery(run.rank(&"heal"), run.rank(&"second_wind"))

func dodge_percent() -> int:
	return Loadout.dodge_percent(run.rank(&"dodge"))

func _hurt_player(amount: int) -> void:
	if amount <= 0 or hit_ticks > 0 or shield_ticks > 0:
		return
	var chance: int = dodge_percent()
	if chance > 0 and dodge_rng.randi_range(0, 99) < chance:
		hit_ticks = 28
		dodge_flash_until = tick + 26
		dodge_count += 1
		return
	var before: int = health
	super._hurt_player(amount)
	if health < before:
		hit_ticks += Loadout.hit_protection_bonus(run.rank(&"guard"))

func _check_player_contacts() -> void:
	if fighter == Fighter.Kind.ECHO:
		super._check_player_contacts()
		return
	if hit_ticks > 0 or shield_ticks > 0:
		return
	# Give the opening pendulum time to catch a pursuer after a near miss.
	var radius: float = 11.0 if fighter == Fighter.Kind.ROXY and wave == 1 else 14.0
	for enemy: Enemy in enemies:
		if enemy.health > 0 and not enemy.is_captured and enemy.flight_ticks == 0 \
				and enemy.position.distance_squared_to(player_position) <= radius * radius:
			_hurt_player(1)
			var away: Vector2 = (enemy.position - player_position).normalized()
			if fighter == Fighter.Kind.KNOX or wave == 1:
				enemy.knockback = (away if away != Vector2.ZERO else -player_facing) * 238.0
			return

func _collect_crystals() -> void:
	var radius: float = Loadout.collection_radius(run.rank(&"magnet"))
	var survivors: int = 0
	for position: Vector2 in crystals:
		if position.distance_squared_to(player_position) <= radius * radius:
			experience += 1
			if run.has_stunt(&"strobe"):
				shield_ticks = maxi(shield_ticks, 13 + 6 * (run.stunt_rank(&"strobe") - 1))
		else:
			crystals[survivors] = position
			survivors += 1
	crystals.resize(survivors)

func _update_pile(old_position: Vector2, move: Vector2) -> void:
	risk.step_knox(self, old_position, move, run.rank(&"helmet"), run.rank(&"metal"),
		Loadout.blast_radius_bonus(run.rank(&"impact")), run.knox_impact_bonus())

func _roxy_attacks(old_position: Vector2, move: Vector2, aim: Vector2, pressed: bool) -> void:
	if risk.snap_direction != Vector2.ZERO:
		risk.step_snap(self)
		props.step_roxy(self, run, false)
		_check_player_contacts()
		return
	var is_reeling: bool = roxy.chain_phase == Roxy.ChainPhase.REELING
	if is_reeling:
		risk.surge = maxf(risk.surge, risk.meter)
		risk.meter = 0.0
	props.step_roxy(self, run, is_reeling)
	super._roxy_attacks(old_position, move, aim, pressed)
	if run.rank(&"double_trouble") > 0:
		props.swing_small_ball(self, player_position - old_position)
	risk.update_tension(self, old_position, run.rank(&"stability"), run.rank(&"edge"), run.rank(&"damage"))
	risk.apply_surge(self, run.rank(&"edge"), run.rank(&"damage"))
	if risk.snap_direction != Vector2.ZERO:
		anchor_needs_release = true
	elif risk.recovery > 0:
		risk.step_snap(self)

func _ball_damage(ball: Roxy.Ball) -> int:
	if ball == props.small_ball:
		return 1 + floori(ball.swing_speed / 240.0) + run.rank(&"damage")
	return super._ball_damage(ball) + run.rank(&"damage")

func _ball_radius(ball: Roxy.Ball) -> float:
	return 5.5 if ball == props.small_ball else super._ball_radius(ball)

func _update_projectiles() -> void:
	if fighter == Fighter.Kind.ECHO:
		var has_chase: bool = run.rank(&"broken_timeline") > 0
		risk.step_fracture(self, Loadout.fracture_bonus(run.rank(&"paradox"), has_chase), has_chase)
		if run.rank(&"deja_vu") > 0:
			props.step_afterimages(self, risk.recovery == 0)
	films.step(self, run)
	super._update_projectiles()

func _weapon_damage_units(faction: Faction, copy_slot: int) -> int:
	if faction == Faction.HOSTILE or fighter != Fighter.Kind.ECHO:
		return 0
	return Loadout.echo_damage(run.rank(&"damage"), copy_slot)

func _hit_enemy_with_projectile(enemy: Enemy, projectile: Projectile) -> void:
	var travel: Vector2 = projectile.velocity.normalized()
	var target: Enemy = enemy_roles.projectile_target(self, enemy, travel)
	if target.pattern == EnemyPattern.SHIELD_BEARER and target.charge_direction.dot(travel) < -0.65:
		_show_effect(15.0, target.position)
		return
	if projectile.weapon_damage_units == 0:
		super._hit_enemy_with_projectile(target, projectile)
		return
	var accumulated: int = target.damage_remainder + projectile.weapon_damage_units
	@warning_ignore("integer_division")
	target.health -= accumulated / DAMAGE_UNITS_PER_HP
	target.damage_remainder = accumulated % DAMAGE_UNITS_PER_HP
	target.hit_ticks = 5

func _grants_kill_reward(enemy: Enemy) -> bool:
	return enemy.pattern != EnemyPattern.SHARD

func _on_enemy_killed(enemy: Enemy) -> void:
	if not _grants_kill_reward(enemy):
		return
	pending_kills.append(enemy)
	if enemy.pattern == EnemyPattern.ELITE:
		run.credits += 3
		experience += 2
		_show_effect(52.0, enemy.position)

func _echo_bonus_copies() -> int:
	return 1 if risk.overcharge > 0 and risk.recovery == 0 else 0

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
			if direction == Vector2.ZERO or not field.grow(-14.0).has_point(enemy.position + direction * 34.0):
				direction = (field.get_center() - enemy.position).normalized()
			enemy.knockback = direction * 240.0
			elite.capture(self)
	super._release_captives(captives)

func _move_enemy(enemy: Enemy, direction: Vector2, distance_squared: float, speed: float) -> void:
	speed = films.manipulate_enemy(self, run, enemy, speed + WAVE_SPEED_BONUS[wave - 1])
	speed = sets.adjust_speed(enemy, speed)
	if props.entangles(enemy):
		speed *= 0.57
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
	if enemy_roles.move(self, enemy, direction, distance_squared, speed, player_position - previous_player_position):
		return
	super._move_enemy(enemy, direction, distance_squared, speed)
