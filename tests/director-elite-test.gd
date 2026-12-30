extends SceneTree

const State = preload("res://src/director-state.gd")
const Run = State.Run
const Elite = State.Elite
var checks: int
var failures: int

func _initialize() -> void:
	_test_schedules()
	for style: Elite.Style in [Elite.Style.BULL, Elite.Style.SWEEPER]:
		for kind: int in range(3):
			_test_matchup(kind as State.Fighter.Kind, style)
		_test_dodge(style)
	_test_timeout()
	for kind: int in range(3):
		_test_natural(kind as State.Fighter.Kind)
	print("Director elites: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_schedules() -> void:
	var signatures: Dictionary[String, bool] = {}
	for run_seed: int in [0, 1, 2, 17, 350, 2590, 7205, 99101, 999999999]:
		var encounter := Elite.new()
		encounter.prepare(run_seed)
		_check(encounter.schedule.size() == 3, "Three scheduled elites")
		var first: Elite.Arrival = encounter.schedule[0]
		var second: Elite.Arrival = encounter.schedule[1]
		_check(first.wave in [2, 3] and second.wave in [5, 6] and encounter.schedule[2].wave in [8, 9, 10], "One arrival per eligible wave")
		_check(first.style != second.style and first.tick in range(430, 976) and second.tick in range(430, 976),
			"Both styles and bounded arrival times before CUT")
		var signature: String = _signature(encounter)
		encounter.prepare(run_seed)
		_check(signature == _signature(encounter), "Seed reproduces the schedule")
		signatures[signature] = true
	_check(signatures.size() >= 7, "Different seeds vary wave, style, entrance and timing")

func _signature(encounter: Elite) -> String:
	var encoded: PackedStringArray = []
	for arrival: Elite.Arrival in encounter.schedule:
		encoded.append("%d/%d/%d/%d" % [arrival.wave, arrival.tick, arrival.style, arrival.gate])
	return " ".join(encoded)

func _fixture(kind: State.Fighter.Kind, style: Elite.Style) -> State:
	var state := State.new()
	state.prepare(kind, 2590)
	state.run.wave = 1
	state.run.offers = [State.Catalog.films()[1]]
	state.begin_scene(0)
	state.next_spawn_tick = 100000
	var arrival := Elite.Arrival.new()
	arrival.wave = 2
	arrival.style = style
	arrival.tick = 430
	state.elite.schedule = [arrival]
	state.run.wave_tick = arrival.tick - Elite.ANNOUNCEMENT_TICKS
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.elite.current != null and state.elite.enemy == null, "Entrance warning precedes spawn")
	for frame: int in range(Elite.ANNOUNCEMENT_TICKS):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.elite.enemy != null and state.enemies.size() == 1, "Exactly one elite enters")
	return state

func _test_matchup(kind: State.Fighter.Kind, style: Elite.Style) -> void:
	var state: State = _fixture(kind, style)
	var enemy: State.Enemy = state.elite.enemy
	if enemy == null:
		return
	match kind:
		State.Fighter.Kind.ECHO:
			enemy.position = state.player_position + Vector2(151.0, 0)
			for frame: int in range(180):
				state.step(Vector2.UP if frame % 95 < 50 else Vector2.DOWN, Vector2.ZERO)
				if enemy.health <= 0:
					break
		State.Fighter.Kind.KNOX:
			var saw_release: bool
			for pass_index: int in range(3):
				if enemy.health <= 0:
					break
				var previous_hp: int = enemy.health
				state.player_position = Vector2(398, 190)
				state.knox.velocity = Vector2.ZERO
				enemy.position = Vector2(500, 190)
				for frame: int in range(140):
					state.step(Vector2.RIGHT, Vector2.ZERO)
					if not enemy.is_captured and enemy.health < previous_hp:
						break
				if not saw_release and enemy.health < previous_hp and enemy.health > 0:
					saw_release = true
					_check(enemy.health in [previous_hp - 3, previous_hp - 2, previous_hp - 1] and not enemy.is_captured
						and enemy.capture_protected_until > state.tick and enemy.knockback != Vector2.ZERO,
						"Wall impact releases a surviving elite with a capture grace period and recoil")
				if enemy.health > 0:
					_wait_release(state, enemy)
			_check(saw_release, "Controlled wall impact releases an actual surviving elite")
		State.Fighter.Kind.ROXY:
			for pass_index: int in range(3):
				if enemy.health <= 0:
					break
				state.player_position = State.FIELD.get_center()
				state.roxy.reset(state.player_position, state.variant, State.FIELD)
				var pivot: Vector2 = state.roxy.balls[0].position
				enemy.position = pivot.lerp(state.player_position, 0.47)
				for frame: int in range(10):
					state.step(Vector2.LEFT, Vector2.ZERO, frame == 0, true)
				_check(enemy.is_captured, "Roxy catches the actual elite on the line")
				for frame: int in range(18):
					state.step(Vector2.ZERO, Vector2.ZERO)
				if pass_index == 0:
					_check(enemy.health > 0 and enemy.health < state.elite.maximum_health
						and enemy.capture_protected_until > state.tick,
						"Reeling damages and releases a surviving elite with a capture grace period")
				if enemy.health > 0:
					_wait_release(state, enemy)
	_check(enemy.health <= 0 and state.kills == 1 and state.health > 0 and state.run.credits == 3 and state.experience >= 2,
		"%s defeats %s with core kit in wave 2 and earns one payout" % [State.Fighter.NAMES[kind], state.elite.title()])

func _wait_release(state: State, enemy: State.Enemy) -> void:
	while state.tick < enemy.capture_protected_until and not state.is_dead:
		state.step(Vector2.ZERO, Vector2.ZERO)

func _test_natural(kind: State.Fighter.Kind) -> void:
	var state: State = _fixture(kind, Elite.Style.BULL)
	var enemy: State.Enemy = state.elite.enemy
	if enemy == null:
		return
	var hold_ticks: int
	var time_from_entry: int
	for frame: int in range(1130):
		var offset: Vector2 = enemy.position - state.player_position
		var distance: float = offset.length()
		var travel: Vector2 = offset.normalized()
		var hold: bool = false
		match kind:
			State.Fighter.Kind.ECHO:
				travel = travel.orthogonal() if distance > 64.0 else -travel
			State.Fighter.Kind.KNOX:
				if state.risk.pushing != null:
					travel = state.risk.pushing.direction
				elif state.tick < enemy.capture_protected_until or distance < 18.0:
					travel = travel.orthogonal().rotated(-0.49)
			State.Fighter.Kind.ROXY:
				var ball: State.Roxy.Ball = state.roxy.balls[0]
				var near_line: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.position, state.player_position, ball.position)
				if state.roxy.chain_phase == State.Roxy.ChainPhase.ANCHORED:
					hold = not enemy.is_captured and hold_ticks < 29
					travel = (enemy.position - ball.position).normalized()
				elif state.roxy.chain_phase == State.Roxy.ChainPhase.FREE:
					hold = state.tick >= enemy.capture_protected_until and near_line.distance_to(enemy.position) < 19.0
				if not hold and distance < 36.0:
					travel = travel.orthogonal().rotated(-0.48)
		hold_ticks = hold_ticks + 1 if hold else 0
		state.step(travel, Vector2.ZERO, false, hold)
		time_from_entry = frame + 1
		if enemy.health <= 0 or state.is_dead:
			break
	print("%s natural elite: %d steps, %d player HP, %d elite HP" %
		[State.Fighter.NAMES[kind], time_from_entry, state.health, enemy.health])
	_check(enemy.health <= 0 and state.health > 0 and state.kills == 1,
		"%s defeats an elite from its actual entrance using movement and the regular ability" % State.Fighter.NAMES[kind])

func _test_dodge(style: Elite.Style) -> void:
	var state: State = _fixture(State.Fighter.Kind.KNOX, style)
	var enemy: State.Enemy = state.elite.enemy
	enemy.position = state.player_position - Vector2(95, 0)
	state.elite.strike_tick = state.tick + 30
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.elite.winding_up, "Elite shows its direction before the attack")
	var health: int = state.health
	var shot_seen: bool
	for frame: int in range(95):
		state.step(Vector2.DOWN if frame < 50 else Vector2.RIGHT, Vector2.ZERO)
		shot_seen = shot_seen or not state.projectiles.is_empty()
	_check(state.health == health, "Telegraphed attack can be evaded")
	if style == Elite.Style.SWEEPER:
		_check(shot_seen, "Sweeper fires a real spread")
	else:
		_check(enemy.position.x > 292.0, "Bulldozer rushes along the warned lane")

func _test_timeout() -> void:
	var state: State = _fixture(State.Fighter.Kind.ECHO, Elite.Style.BULL)
	state.run.wave_tick = Run.WAVE_TICKS - 1
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.run.phase == Run.Phase.SHOP and state.elite.enemy.health > 0, "Living elite never blocks CUT")

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
