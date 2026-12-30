extends RefCounted

const State = preload("res://src/director-state.gd")
const HORIZON: float = 0.9
const MAX_MARKERS: int = 2
const WARNING_MARGIN: float = 26.0

class Marker:
	var direction: Vector2
	var position: Vector2
	var seconds: float
	var is_active: bool

var _visible: Rect2
var _player: Vector2
var _by_edge: Array[Marker] = [null, null, null, null]

func collect(state: State, visible: Rect2) -> Array[Marker]:
	_visible = visible
	_player = state.player_position
	_by_edge.fill(null)
	for shot: State.Projectile in state.projectiles:
		if shot.faction == State.Faction.HOSTILE:
			_trajectory(shot.position, shot.velocity)
	for ball: State.Films.Ball in state.films.balls:
		if not ball.friendly:
			_trajectory(ball.position, ball.velocity)
	for cue: State.Films.Cue in state.films.cues:
		var wait: float = maxf(0, cue.due - state.run.wave_tick) * State.STEP_SECONDS
		match cue.kind:
			State.Films.CueKind.BARREL, State.Films.CueKind.BLACKOUT:
				var reach: float = cue.radius + WARNING_MARGIN
				if not _visible.has_point(cue.position) and _player.distance_squared_to(cue.position) <= reach * reach:
					_record(cue.position, wait, false)
			State.Films.CueKind.SALVO, State.Films.CueKind.STAMPEDE:
				var speed: float = State.Films.lane_speed(cue.kind)
				_trajectory(cue.position, cue.direction * speed, wait)
	_collect_elite(state)
	for pile: State.Risk.Pile in state.risk.piles:
		var speed: Vector2 = (pile.position - pile.previous_position) / State.STEP_SECONDS
		var radius: float = state.knox.pile_radius(pile.captives.size())
		_trajectory(pile.position, speed, 0.0, HORIZON, radius + WARNING_MARGIN)
	var markers: Array[Marker] = []
	for marker: Marker in _by_edge:
		if marker != null:
			markers.append(marker)
	markers.sort_custom(func(left: Marker, right: Marker) -> bool: return left.seconds < right.seconds)
	if markers.size() > MAX_MARKERS:
		markers.resize(MAX_MARKERS)
	return markers

func _collect_elite(state: State) -> void:
	var elite: State.Elite = state.elite
	var enemy: State.Enemy = elite.enemy
	if not elite.winding_up or enemy == null or enemy.health <= 0 or enemy.is_captured or _visible.has_point(enemy.position):
		return
	var windup: int = elite.strike_tick - state.tick
	var wait: float = maxi(0, windup) * State.STEP_SECONDS
	if elite.current.style == State.Elite.Style.BULL:
		var speed: float = State.Elite.bull_speed(state.wave)
		var time_left: float = maxi(0, State.Elite.BULL_TRAVEL_TICKS + mini(0, windup)) * State.STEP_SECONDS
		_trajectory(enemy.position, elite.strike_direction * speed, wait, time_left)
	else:
		for lane: int in State.Elite.SWEEP_LANES:
			_trajectory(enemy.position, State.Elite.sweep_velocity(elite.strike_direction, lane, state.wave), wait)

func _trajectory(source: Vector2, velocity: Vector2, wait: float = 0.0,
		active_time: float = HORIZON, margin: float = WARNING_MARGIN) -> void:
	if _visible.has_point(source) or velocity == Vector2.ZERO or wait >= HORIZON:
		return
	var offset: Vector2 = _player - source
	var seconds: float = offset.dot(velocity) / velocity.length_squared()
	if seconds < 0.0 or seconds > minf(HORIZON - wait, active_time):
		return
	if (offset - velocity * seconds).length_squared() <= margin * margin:
		_record(source, seconds + wait, wait == 0.0)

func _record(source: Vector2, seconds: float, is_active: bool) -> void:
	var offset: Vector2 = source - _visible.get_center()
	var half_size: Vector2 = _visible.size * 0.5
	var normalized: Vector2 = offset / half_size
	var edge: int
	var direction: Vector2
	if absf(normalized.x) > absf(normalized.y):
		edge = 0 if offset.x < 0.0 else 1
		direction = Vector2(signf(offset.x), 0.0)
	else:
		edge = 2 if offset.y < 0.0 else 3
		direction = Vector2(0.0, signf(offset.y))
	var previous: Marker = _by_edge[edge]
	if previous != null and previous.seconds <= seconds:
		return
	var marker := Marker.new()
	marker.direction = direction
	marker.seconds = seconds
	marker.is_active = is_active
	var inset: Rect2 = _visible.grow(-13.0)
	var projection: float = maxf(absf(offset.x) / (inset.size.x * 0.5), absf(offset.y) / (inset.size.y * 0.5))
	marker.position = _visible.get_center() + offset / projection
	_by_edge[edge] = marker
