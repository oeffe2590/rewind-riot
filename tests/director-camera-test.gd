extends SceneTree

const State = preload("res://src/director-state.gd")
const Camera = preload("res://src/director-camera.gd")
const Warnings = preload("res://src/director-warnings.gd")

var state := State.new()
var camera := Camera.new()
var warnings := Warnings.new()
var field: Rect2
var checks: int
var failures: int

func _initialize() -> void:
	state.prepare(State.Fighter.Kind.ECHO, 2590, State.Profile.Kind.GRAND)
	state.begin_scene(0)
	field = state.field
	_test_follow()
	_test_bounds()
	_test_warnings()
	print("Director camera: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _test_follow() -> void:
	var player: Vector2 = field.get_center()
	camera.snap(field, player)
	var start: Vector2 = camera.origin
	_check(camera.visible_world().size == Vector2(608, 258) and camera.visible_world().get_center() == player,
		"The initial view matches the Classic-sized cutout in Grand")
	for step: int in range(26):
		player.x += 2.4
		camera.follow(field, player, Vector2(2.4, 0))
	_check(camera.origin.x > start.x and camera.visible_world().get_center().x > player.x,
		"Rightward travel leads the player by a small amount")
	_check(camera.look_ahead.x > 0.0 and camera.look_ahead.x <= Camera.LOOK_AHEAD.x,
		"Look-ahead stays within its horizontal limit")
	var before_turn: Vector2 = camera.origin
	player.x -= 2.4
	camera.follow(field, player, Vector2(-2.4, 0))
	_check(camera.origin.distance_to(before_turn) <= Camera.MAX_FOLLOW_STEP and camera.look_ahead.x > 0.0,
		"Sharp reversals smooth the change in lead")
	for step: int in range(50):
		player.x -= 2.4
		camera.follow(field, player, Vector2(-2.4, 0))
	_check(camera.look_ahead.x < 0 and camera.origin.x < before_turn.x, "Camera follows the new direction")
	for step: int in range(90):
		camera.follow(field, player, Vector2.ZERO)
	_check(camera.visible_world().get_center().distance_to(player) < 1 and camera.look_ahead.length() < 0.01,
		"After stopping, the lead decays and the camera settles")
	camera.snap(field, field.get_center())
	_check(camera.look_ahead == Vector2.ZERO and camera.origin == start, "A new scene clears stale camera motion")

func _test_bounds() -> void:
	for corner: Vector2 in [field.position, Vector2(field.end.x, field.position.y), field.end,
			Vector2(field.position.x, field.end.y)]:
		var player: Vector2 = corner.lerp(field.get_center(), 0.05)
		camera.snap(field, field.get_center())
		var direction: Vector2 = (corner - player).sign()
		for step: int in range(135):
			camera.follow(field, player, direction * 2.4)
		var view: Rect2 = camera.visible_world()
		_check(field.encloses(view) and (view.position == corner or view.end == corner
			or Vector2(view.end.x, view.position.y) == corner or Vector2(view.position.x, view.end.y) == corner),
			"Camera flushes with both walls at corner %s" % corner)
		_check(view.has_point(player), "Player remains visible at corner %s" % corner)

func _test_warnings() -> void:
	camera.snap(field, state.player_position)
	var visible: Rect2 = camera.visible_world()
	var player: Vector2 = state.player_position
	var north: Vector2 = Vector2(player.x, visible.position.y - 5)
	var south: Vector2 = Vector2(player.x, visible.end.y + 10)
	var west: Vector2 = Vector2(visible.position.x - 4, player.y)
	state.add_projectile(north, Vector2.DOWN * 460, State.Faction.HOSTILE, 1)
	state.add_projectile(north + Vector2(3, -9), Vector2.DOWN * 410, State.Faction.HOSTILE, 1)
	state.add_projectile(south, Vector2.UP * 400, State.Faction.HOSTILE, 1)
	state.add_projectile(west, Vector2.RIGHT * 450, State.Faction.HOSTILE, 1)
	var markers: Array[Warnings.Marker] = warnings.collect(state, visible)
	_check(markers.size() == 2, "At most two directions are shown")
	_check(markers.size() == 2 and markers[0].direction == Vector2.UP and markers[1].direction == Vector2.DOWN,
		"Warnings keep the most imminent attack per edge and prioritize the two soonest")
	_check(markers.all(func(marker: Warnings.Marker) -> bool: return visible.has_point(marker.position) and marker.is_active),
		"Active warnings are drawn inside the clip")
	state.projectiles.clear()
	state.add_projectile(north, Vector2.UP * 460, State.Faction.HOSTILE, 1)
	state.add_projectile(north, Vector2.DOWN * 460, State.Faction.PLAYER, 1)
	state.add_projectile(north + Vector2(74, 0), Vector2.DOWN * 460, State.Faction.HOSTILE, 1)
	state.add_projectile(player + Vector2(0, -71), Vector2.DOWN * 460, State.Faction.HOSTILE, 1)
	_check(warnings.collect(state, visible).is_empty(), "Friendly, receding, missing and visible shots stay unmarked")
	state.films._cue(State.Films.CueKind.STAMPEDE, north, Vector2.DOWN, state.run.wave_tick + 9, 0.0)
	state.films._cue(State.Films.CueKind.STAMPEDE, north + Vector2(16, 0), Vector2.DOWN, state.run.wave_tick + 11, 0.0)
	state.films._cue(State.Films.CueKind.EXTRA, north, Vector2.ZERO, state.run.wave_tick + 5, 17.0)
	markers = warnings.collect(state, visible)
	_check(markers.size() == 1 and markers[0].direction == Vector2.UP and not markers[0].is_active,
		"Related lanes become one advance warning while a spawn cue stays unmarked")
	state.films.cues.clear()
	_check(warnings.collect(state, visible).is_empty(), "Expired or cleared threats leave no stale warnings")
	state.wave = 10
	state.add_enemy(north, true)
	state.elite.current = State.Elite.Arrival.new()
	state.elite.current.style = State.Elite.Style.SWEEPER
	state.elite.enemy = state.enemies.back()
	state.elite.winding_up = true
	state.elite.strike_direction = Vector2.DOWN
	state.elite.strike_tick = state.tick + 5
	markers = warnings.collect(state, visible)
	_check(markers.size() == 1 and not markers[0].is_active, "Offscreen Sweeper lanes use the same wind-up warning")
	state.elite.enemy.is_captured = true
	_check(warnings.collect(state, visible).is_empty(), "Captured elite poses no warning")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr(message)
