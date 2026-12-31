extends SceneTree

const State = preload("res://src/director-state.gd")
const Risk = State.Risk
const Fighter = State.Fighter

var failures: int
var checks: int

func _initialize() -> void:
	_test_echo(false)
	_test_echo(true)
	_test_echo_hold()
	_test_roxy(false)
	_test_roxy(true)
	_test_knox()
	_test_roxy_release_threshold()
	print("Director risk: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _scene(kind: Fighter.Kind) -> State:
	var state := State.new()
	state.prepare(kind, 2590)
	state.run.offers = [State.Catalog.films()[4 if kind == Fighter.Kind.KNOX else 1]]
	state.begin_scene(0)
	state.spawns_enabled = false
	return state

func _test_echo(evade: bool) -> void:
	var state: State = _scene(Fighter.Kind.ECHO)
	for frame: int in range(220):
		state.step(Vector2.RIGHT if frame >= 155 else Vector2.ZERO, Vector2.LEFT if frame >= 155 else Vector2.DOWN)
	state.add_enemy(state.player_position - Vector2(85, 0), true)
	var enemy: State.Enemy = state.enemies.back()
	enemy.health = 60
	enemy.shot_tick = 9999
	var hp: int = state.health
	for frame: int in range(49):
		state.step(Vector2.ZERO, Vector2.DOWN, frame % 16 == 0)
		if frame == 32:
			_check(state.risk.meter >= 0.72 and state.tape.copies.size() == 3, "Echo overload provides an extra copy and warning")
	_check(state.risk.recovery > 0 and state.tape.copies.is_empty(), "Fracture consumes the copies")
	for frame: int in range(72):
		state.step(Vector2.DOWN if evade else Vector2.ZERO, Vector2.DOWN)
	_check(enemy.health < 60, "Fracture hits an enemy along the recorded path")
	_check(state.health == hp - (0 if evade else 2), "Echo fracture (evade %s): LP %d → %d, hit %s" % [evade, hp, state.health, state.risk.fracture_hit_player])
	for frame: int in range(130):
		state.step(Vector2.ZERO, Vector2.DOWN)
	_check(state.risk.recovery == 0 and not state.tape.copies.is_empty(), "Original trail returns after recovery")

func _test_echo_hold() -> void:
	var state: State = _scene(Fighter.Kind.ECHO)
	for frame: int in range(12):
		state.step(Vector2.ZERO, Vector2.ZERO)
	var hp: int = state.health
	for frame: int in range(100):
		state.step(Vector2.ZERO, Vector2.ZERO, frame == 0, true)
		if frame == 28:
			_check(state.tape.copies.size() == 1, "Overload adds one early copy before original delay and first fracture")
	_check(state.risk.fracture_warning > 0 and state.health == hp, "A long hold fractures with visible reaction time at a standstill")
	while state.risk.fracture_warning > 0:
		state.step(Vector2.UP, Vector2.ZERO)
	for frame: int in range(15):
		state.step(Vector2.UP, Vector2.ZERO)
	_check(state.health == hp, "Reaction time is sufficient to move off a stationary fracture")

func _test_roxy_release_threshold() -> void:
	for edge: int in [0, 1]:
		var threshold: float = State.Loadout.surge_threshold(edge)
		for offset: float in [-0.01, 0.0]:
			var state: State = _scene(Fighter.Kind.ROXY)
			state.add_enemy(state.player_position + Vector2(30, 0), false)
			var enemy: State.Enemy = state.enemies.back()
			enemy.health = 10
			state.roxy.chain_caught_up = true
			state.risk.surge = threshold + offset
			state.risk.meter = threshold + offset
			var readiness: State.Risk.ChainTension = State.Risk.ChainTension.READY if offset == 0.0 else State.Risk.ChainTension.BUILDING
			_check(state.risk.chain_tension(edge) == readiness, "Chain cue reads the same threshold as surge damage")
			state.risk.apply_surge(state, edge, 0)
			_check((enemy.health < 10) == (offset == 0.0) and state.risk.surge == 0.0,
				"Release applies area damage only at the equipped threshold and consumes the surge")
	var risk := State.Risk.new()
	risk.meter = 0.9
	_check(risk.chain_tension(0) == State.Risk.ChainTension.CRITICAL
		and risk.chain_tension(1) == State.Risk.ChainTension.CRITICAL, "Critical tension takes priority over readiness")


func _test_roxy(evade: bool) -> void:
	var state: State = _scene(Fighter.Kind.ROXY)
	state.step(Vector2.ZERO, Vector2.ZERO, true, true)
	var ball: State.Roxy.Ball = state.roxy.balls[0]
	var target: Vector2 = state.player_position.lerp(ball.position, 0.45)
	state.add_enemy(target, false)
	var captive: State.Enemy = state.enemies.back()
	captive.health = 20
	for frame: int in range(6):
		state.step(Vector2.LEFT, Vector2.ZERO, false, true)
	_check(captive.is_captured, "Roxy actually caught the target on the anchored line")
	state.risk.meter = 0.997
	var hp: int = state.health
	state.step(Vector2.LEFT, Vector2.ZERO, false, true)
	_check(state.risk.snap_direction != Vector2.ZERO and not captive.is_captured, "Snap releases actual captives")
	for frame: int in range(38):
		state.shield_ticks = 25
		state.step(Vector2.DOWN if evade else Vector2.ZERO, Vector2.ZERO)
	_check(captive.health == 15,
		"Captive takes exactly one snap hit")
	_check(state.health == hp - (0 if evade else 2), "Snap hits once through attack protection and can be dodged")
	var safe: State = _scene(Fighter.Kind.ROXY)
	safe.step(Vector2.ZERO, Vector2.ZERO, true, true)
	safe.risk.meter = 0.99
	safe.add_enemy(safe.player_position + Vector2(-32, 0), false)
	hp = safe.health
	for frame: int in range(15):
		safe.step(Vector2.ZERO, Vector2.ZERO)
	_check(safe.risk.recovery == 0 and safe.health == hp and safe.kills == 1, "Early release yields controlled bonus without self damage")

func _test_knox() -> void:
	var state: State = _scene(Fighter.Kind.KNOX)
	var before: Vector2 = state.player_position
	for frame: int in range(25):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	state.add_enemy(state.player_position + Vector2(22, 0), false)
	for frame: int in range(8):
		state.step(Vector2.RIGHT, Vector2.ZERO)
	_check(state.risk.pushing != null and state.risk.pushing.captives.size() == 1
		and state.player_position.x > before.x, "Normal movement catches a real enemy")
	for frame: int in range(21):
		state.step(Vector2.UP, Vector2.ZERO)
	_check(state.risk.piles.size() == 1, "Sharp turn detaches a real pile")
	for frame: int in range(23):
		state.step(Vector2.LEFT, Vector2.ZERO)
	state.add_enemy(state.player_position + Vector2(-23, 0), false)
	for frame: int in range(8):
		state.step(Vector2.LEFT, Vector2.ZERO)
	_check(state.risk.pushing != null, "A new grab works while a pile rolls")
	state.step(Vector2.DOWN, Vector2.ZERO)
	_check(state.risk.piles.size() == 2, "Two independently rolling piles")
	if state.risk.piles.size() != 2:
		return
	var left: Risk.Pile = state.risk.piles[0]
	var right: Risk.Pile = state.risk.piles[1]
	var hp: int = state.health
	left.protected_until = 0
	state.player_position = left.position + left.direction * 16.0
	state.shield_ticks = 30
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp - 1, "Front contact harms Knox once despite attack protection")
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.health == hp - 1, "Persistent overlap does not repeat front damage")
	state.tick += 30
	left.position = Vector2(310, 180)
	right.position = Vector2(339, 180)
	left.direction = Vector2.DOWN
	right.direction = Vector2.DOWN
	state.player_position = Vector2(324, 196)
	state.shield_ticks = 30
	state.step(Vector2.ZERO, Vector2.ZERO)
	_check(state.risk.piles.is_empty() and state.kills >= 2, "Two piles with real captives collide and explode")
	_check(state.health == hp - 3, "Pile collision: LP %d → %d" % [hp, state.health])

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
