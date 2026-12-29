extends SceneTree

const State = preload("res://src/arena-state.gd")
const Roxy = State.Roxy
const KIND: State.Fighter.Kind = State.Fighter.Kind.ROXY

var failures: int
var checks: int

func _initialize() -> void:
	_test_pendulum()
	_test_contact()
	_test_spinning()
	_test_throw()
	_test_combo()
	_test_start_waves()
	print("Roxy: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _fresh(variant: int) -> State:
	var state := State.new()
	state.reset(State.Settings.new(), variant, KIND)
	state.spawns_enabled = false
	return state

func _add_target(state: State, position: Vector2, health: int = 2) -> State.Enemy:
	state.add_enemy(position, false)
	var enemy: State.Enemy = state.enemies.back()
	enemy.health = health
	return enemy

func _test_pendulum() -> void:
	var state: State = _fresh(Roxy.Mode.PENDULUM)
	var ball: Roxy.Ball = state.roxy.balls[0]
	ball.angle = 0.0
	ball.position = state.player_position + Vector2.RIGHT * Roxy.BASE_LENGTH
	state.step(Vector2.DOWN, Vector2.ZERO)
	_check(ball.angle < 0.0, "A right-hand ball trails the anchor on a downward start")
	state.step(Vector2.UP, Vector2.ZERO)
	_check(ball.angular_speed > 0.0, "Reversing the start tugs the ball back in the opposite direction")
	for index: int in range(24):
		state.step(Vector2.DOWN, Vector2.ZERO)
	var before: Vector2 = ball.position
	var target: State.Enemy = _add_target(state, before + Vector2(0, -21))
	for index: int in range(13):
		state.step(Vector2.UP, Vector2.ZERO)
	_check(target.health <= 0, "The pendulum defeats a target after the player reverses")
	print("Roxy A reversal: %d kill(s), ball from %s to %s" % [state.kills, before, ball.position])

func _test_contact() -> void:
	var state: State = _fresh(Roxy.Mode.PENDULUM)
	var ball: Roxy.Ball = state.roxy.balls[0]
	var enemy: State.Enemy = _add_target(state, ball.position + Vector2.RIGHT * 18, 30)
	for index: int in range(6):
		state.step(Vector2.ZERO, Vector2.UP)
	_check(state.ability_hits == 0 and ball.contacts.is_empty(), "An enemy entering a resting ball takes no damage")
	state.step(Vector2.RIGHT, Vector2.UP)
	_check(state.ability_hits == 1, "An active swing can hit a target already overlapping the former resting ball")
	for index: int in range(54):
		enemy.position = ball.position
		enemy.knockback = Vector2.ZERO
		state.step(Vector2.ZERO, Vector2.UP)
	_check(state.ability_hits == 1, "Persistent overlap cannot repeat a hit, even after the cooldown")

func _test_spinning() -> void:
	for variant: int in [Roxy.Mode.TORNADO, Roxy.Mode.TWIN_TROUBLE]:
		var state: State = _fresh(variant)
		for index: int in range(36):
			state.step(Vector2.RIGHT, Vector2.LEFT)
		_check(state.roxy.spin > 0.9 and state.roxy.balls[0].angular_speed > 5.0,
			"Movement spins up variant %d" % variant)
		if variant == Roxy.Mode.TWIN_TROUBLE:
			_check(state.roxy.balls.size() == 2 and state.roxy.balls[1].angular_speed < -5.0,
				"Twin Trouble drives a second ball in the opposite direction")
		state.player_position = State.FIELD.end - Vector2.ONE * 9.0
		for index: int in range(78):
			state.step(Vector2.ONE.normalized(), Vector2.LEFT)
		_check(state.roxy.spin < 0.02 and state.roxy.balls[0].position.distance_to(state.player_position) <= 39.0,
			"Pushing the corner cannot maintain rotation or stretch the chain")
		for ball: Roxy.Ball in state.roxy.balls:
			_check(State.FIELD.grow(-Roxy.BALL_RADIUS + 0.01).has_point(ball.position), "Ball stays inside at the corner")

func _test_throw() -> void:
	var state: State = _fresh(Roxy.Mode.SLINGSHOT)
	state.step(Vector2.ZERO, Vector2.UP, true)
	_check(state.ability_count == 0, "Slingshot requires movement to charge")
	for index: int in range(43):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	var ball: Roxy.Ball = state.roxy.balls[0]
	var first: State.Enemy = _add_target(state, ball.position + Vector2(8, -14), 2)
	var second: State.Enemy = _add_target(state, ball.position + Vector2(-9, -15), 2)
	state.step(Vector2.UP, Vector2.ZERO, true)
	_check(state.roxy.throw_phase == Roxy.ThrowPhase.OUTBOUND and state.roxy.charge == 0.0,
		"Slingshot spends movement charge and launches in the input direction")
	_check(first.health <= 0 and second.health <= 0, "A fast sweep hits two enemies on its path")
	for index: int in range(3):
		state.step(Vector2.ZERO, Vector2.ZERO)
	state.step(Vector2.ZERO, Vector2.ZERO, true)
	_check(state.roxy.throw_phase == Roxy.ThrowPhase.RETURNING, "The ability recalls the outbound ball")
	for index: int in range(30):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.roxy.throw_phase == Roxy.ThrowPhase.SWING, "Recall completes without further input")
	state.player_position = State.FIELD.position + Vector2(90, 12)
	state.change_mode(Roxy.Mode.SLINGSHOT)
	for index: int in range(29):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	state.step(Vector2.UP, Vector2.ZERO, true)
	_check(state.roxy.throw_phase == Roxy.ThrowPhase.RETURNING, "A throw contacting the top wall returns")
	state.change_mode(Roxy.Mode.TWIN_TROUBLE)
	_check(state.roxy.throw_phase == Roxy.ThrowPhase.SWING and state.roxy.balls.size() == 2
		and state.roxy.charge == 0.0, "Variant switch clears throw state and rebuilds balls at the current position")

func _test_combo() -> void:
	var state: State = _fresh(Roxy.Mode.CHAIN_REACTION)
	var ball: Roxy.Ball = state.roxy.balls[0]
	_add_target(state, ball.position + Vector2.RIGHT * 12)
	state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.roxy.combo == 1 and state.ability_hits == 1, "An actual hit increases the combo")
	for index: int in range(12):
		state.roxy.register_hit(Roxy.Mode.CHAIN_REACTION, state.tick)
	for index: int in range(50):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.roxy.combo == Roxy.MAX_COMBO and ball.chain_length > Roxy.BASE_LENGTH + 25.0,
		"Success increases chain length up to a fixed limit")

	state.change_mode(Roxy.Mode.CHAIN_REACTION)
	ball = state.roxy.balls[0]
	ball.chain_length = Roxy.BASE_LENGTH + 6.0
	ball.angle = 0.0
	ball.position = state.player_position + Vector2.RIGHT * ball.chain_length
	state.roxy.combo = 1
	state.roxy.combo_until = state.tick
	_add_target(state, state.player_position + Vector2(25, 0), 30)
	var hits: int = state.ability_hits
	for index: int in range(12):
		state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.roxy.combo == 0 and state.ability_hits == hits and ball.chain_length == Roxy.BASE_LENGTH,
		"Passive chain contraction cannot hit or refresh an expiring combo")
	state.reset(state.settings, Roxy.Mode.CHAIN_REACTION, KIND)
	_check(state.roxy.combo == 0 and state.ability_hits == 0 and state.roxy.balls[0].contacts.is_empty(),
		"Restart clears combo, hit counters and contacts")

func _test_start_waves() -> void:
	for variant: int in range(5):
		var state := State.new()
		state.reset(State.Settings.new(), variant, KIND)
		var is_shot_free: bool = true
		for index: int in range(900):
			if state.kills >= 3 or state.is_dead:
				break
			var offset: Vector2 = Vector2.ZERO
			var distance: float = INF
			for enemy: State.Enemy in state.enemies:
				var travel: Vector2 = enemy.position - state.player_position
				if travel.length_squared() < distance:
					distance = travel.length_squared()
					offset = travel
			var approach: Vector2 = offset.normalized()
			if distance < 29.0 * 29.0:
				approach = approach.rotated(PI * 0.74)
			elif distance < 57.0 * 57.0:
				approach = approach.rotated(PI * 0.44)
			var action: bool = (
				variant == Roxy.Mode.SLINGSHOT
				and distance < 83.0 * 83.0
				and state.roxy.charge >= Roxy.LAUNCH_CHARGE
			)
			state.step(approach.sign().normalized(), Vector2.ZERO, action)
			for projectile: State.Projectile in state.projectiles:
				is_shot_free = is_shot_free and projectile.faction == State.Faction.HOSTILE
		print("Roxy %s: %d actions, %d hits, wave %d, step %d, %d kills" %
			["ABCDE"[variant], state.ability_count, state.ability_hits, state.wave, state.tick, state.kills])
		_check(state.kills >= 3 and not state.is_dead, "Default waves allow three kills with variant %d" % variant)
		_check(is_shot_free and state.next_shot_tick == 0, "Variant %d never fires" % variant)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", description)
