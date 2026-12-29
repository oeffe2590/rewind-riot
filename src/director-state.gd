extends "res://src/arena-state.gd"

const Run = preload("res://src/director-run.gd")
const Catalog = Run.Catalog
const Risk = preload("res://src/director-risk.gd")
const DEFAULTS = preload("res://src/default-settings.tres")

var run := Run.new()
var risk := Risk.new()
var anchor_needs_release: bool

func prepare(kind: Fighter.Kind, run_seed: int) -> void:
	var rules: Settings = DEFAULTS.duplicate()
	rules.seed_value = run_seed
	rules.max_health = 10
	rules.player_speed = 143.0
	rules.shots_per_second = 5.0
	rules.delay_seconds = 0.85
	var core: int = [Tape.Mode.ORIGINAL, Knox.PILE_UP, Roxy.Mode.CLOTHESLINE][kind]
	run.prepare(kind, run_seed)
	risk.reset()
	anchor_needs_release = false
	roxy.anchor_limit = Roxy.MAX_CHAIN_LENGTH
	reset(rules, core, kind)

func begin_scene(index: int) -> bool:
	if not run.begin_scene(index):
		return false
	risk.reset()
	anchor_needs_release = false
	enemies.clear()
	projectiles.clear()
	crystals.clear()
	_clear_grid()
	player_position = FIELD.get_center()
	_reset_ability()
	_start_wave(run.wave)
	hit_ticks = 40
	return true

func step(move: Vector2, aim: Vector2, ability_pressed: bool = false, ability_held: bool = false) -> void:
	if run.phase != Run.Phase.PLAY:
		return
	var before: int = kills
	var copy_count: int = settings.copy_count
	if fighter == Fighter.Kind.ECHO:
		settings.copy_count = risk.echo_input(self, ability_pressed, run.rank(&"stability"))
	if not ability_held:
		anchor_needs_release = false
	var can_anchor: bool = not anchor_needs_release and risk.recovery == 0
	super.step(move, aim, ability_pressed, ability_held and can_anchor)
	settings.copy_count = copy_count
	run.register_kills(kills - before)
	run.wave_tick += 1
	if is_dead:
		run.phase = Run.Phase.LOST
	elif run.wave_tick >= Run.WAVE_TICKS:
		health = mini(max_health, health + 2 + run.rank(&"heal"))
		run.finish_scene(experience)

func apply_card(card: Catalog.Card) -> void:
	if card == null:
		return
	match card.id:
		&"health":
			max_health += 1
			health += 1
		&"heal_now": health = mini(max_health, health + 3)
		&"speed": settings.player_speed += 8.0
		&"damage": settings.damage += 1
		&"rate": settings.shots_per_second += 1.0
		&"copies": settings.copy_count += 1
		&"reach": roxy.anchor_limit += 16.0

func _update_wave() -> void:
	if not spawns_enabled or tick < next_spawn_tick:
		return
	var inset: Rect2 = FIELD.grow(-8.0)
	var side: int = rng.randi_range(0, 3)
	var fraction: float = rng.randf()
	var spawn: Vector2
	match side:
		0: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.position.y)
		1: spawn = Vector2(inset.end.x, lerpf(inset.position.y, inset.end.y, fraction))
		2: spawn = Vector2(lerpf(inset.position.x, inset.end.x, fraction), inset.end.y)
		_: spawn = Vector2(inset.position.x, lerpf(inset.position.y, inset.end.y, fraction))
	if spawn.distance_to(player_position) < 70.0:
		spawn = FIELD.get_center() * 2.0 - spawn
	add_enemy(spawn, wave > 1 and rng.randf() < 0.12 + wave * 0.04)
	next_spawn_tick = tick + (25 if wave == 5 else 77 - wave * 10)

func _hurt_player(amount: int) -> void:
	var before: int = health
	super._hurt_player(amount)
	if health < before:
		hit_ticks += run.rank(&"guard") * 7

func _collect_crystals() -> void:
	var radius: float = 46.0 + run.rank(&"magnet") * 12.0
	var survivors: int = 0
	for position: Vector2 in crystals:
		if position.distance_squared_to(player_position) <= radius * radius:
			experience += 1
		else:
			crystals[survivors] = position
			survivors += 1
	crystals.resize(survivors)

func _update_pile(old_position: Vector2, move: Vector2) -> void:
	risk.step_knox(self, old_position, move, run.rank(&"helmet"), run.rank(&"metal"),
		run.rank(&"impact") * 9, run.rank(&"damage"))

func _roxy_attacks(old_position: Vector2, move: Vector2, aim: Vector2, pressed: bool) -> void:
	if risk.snap_direction != Vector2.ZERO:
		risk.step_snap(self)
		_check_player_contacts()
		return
	if roxy.chain_phase == Roxy.ChainPhase.REELING:
		risk.surge = maxf(risk.surge, risk.meter)
		risk.meter = 0.0
	super._roxy_attacks(old_position, move, aim, pressed)
	risk.update_tension(self, old_position, run.rank(&"stability"), run.rank(&"edge"), run.rank(&"damage"))
	risk.apply_surge(self, run.rank(&"edge"), run.rank(&"damage"))
	if risk.snap_direction != Vector2.ZERO:
		anchor_needs_release = true
	elif risk.recovery > 0:
		risk.step_snap(self)

func _ball_damage(ball: Roxy.Ball) -> int:
	return super._ball_damage(ball) + run.rank(&"damage")

func _update_projectiles() -> void:
	if fighter == Fighter.Kind.ECHO:
		risk.step_fracture(self, run.rank(&"paradox") * 3)
	super._update_projectiles()
