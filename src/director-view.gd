extends "res://src/arena-view.gd"

const Director = preload("res://src/director-state.gd")
const Run = Director.Run
var director: Director

func _draw_hud() -> void:
	var run: Run = director.run
	var accent: Color = Fighter.COLORS[state.fighter]
	_label(Fighter.NAMES[state.fighter].to_upper(), Vector2(16, 20), 17, accent)
	_label("LP %d/%d   ·   Lv %d" % [state.health, state.max_health, run.level], Vector2(16, 39), 11, INK)
	_label("WELLE %d / %d" % [run.wave, Run.WAVE_COUNT], Vector2(151, 20), 13, INK)
	_label("%02d s   ·   %d Cr   ·   %d EP" % [ceili((Run.WAVE_TICKS - run.wave_tick) / 60.0),
		run.credits, state.experience], Vector2(151, 39), 11, BLUE)
	if run.film != null:
		_label(run.film.title, Vector2(346, 21), 15, accent)
		var active: PackedStringArray = []
		for card: Run.Catalog.Card in run.stunts:
			active.append(card.title.split(" ")[0])
		_label("Stunts  " + " / ".join(active), Vector2(346, 40), 9, INK)
	var hint: String
	match director.fighter:
		Fighter.Kind.ECHO: hint = "Space / X halten · Überladen      Rote Spur · seitlich ausweichen"
		Fighter.Kind.KNOX: hint = "Anlaufen und abbiegen · Flanke lenkt · Heck beschleunigt"
		Fighter.Kind.ROXY: hint = "Space / X halten · Ankern      Vor 100 % lösen · quer ausweichen"
	_label(hint, Vector2(16, 330), 11, MUTED)
	if director.sets.active != null:
		var location: Run.LevelSet.Set = director.sets.active
		_label(location.title + "   " + location.description, Vector2(16, 349), 10, location.color)

func _draw() -> void:
	super._draw()
	if director == null or director.run.phase == Run.Phase.START:
		return
	_draw_film_effects()
	_draw_elite()
	var risk: Director.Risk = director.risk
	if risk.pushing != null:
		_draw_roll(risk.pushing, false)
	for pile: Director.Risk.Pile in risk.piles:
		_draw_roll(pile, true)
	if not risk.fracture.is_empty():
		draw_polyline(risk.fracture, Color(RED, 0.45), 2.0, true)
		draw_circle(risk.fracture_position, 11.0, RED, risk.fracture_warning == 0, 2.0)
	if risk.snap_direction != Vector2.ZERO:
		var end: Vector2 = risk.snap_position + risk.snap_direction * risk.snap_travel
		draw_dashed_line(risk.snap_position, end, RED, 2.0, 6.0)
		draw_circle(risk.snap_position, 10.0, RED)
	var risk_label: String
	match director.fighter:
		Fighter.Kind.ECHO: risk_label = "Instabilität"
		Fighter.Kind.KNOX: risk_label = "Lawinen  %d" % risk.piles.size()
		Fighter.Kind.ROXY: risk_label = "Seilspannung"
	if risk.fracture_warning > 0:
		risk_label = "SPUR VERLASSEN"
	elif risk.recovery > 0:
		risk_label = "Zeitbruch / Erholung" if director.fighter == Fighter.Kind.ECHO else "Rückschlag / Erholung"
	elif risk.meter >= 0.72:
		risk_label += "  !"
	var color: Color = RED if risk.meter >= 0.72 or risk.recovery > 0 else ORANGE
	if director.fighter != Fighter.Kind.KNOX:
		risk_label += "  %d%%" % roundi(risk.meter * 100.0)
	_label(risk_label, Vector2(448, 327), 11, color)
	draw_rect(Rect2(448, 334, 172, 5), DIM)
	draw_rect(Rect2(448, 334, 172 * risk.meter, 5), color)

func _draw_roll(pile: Director.Risk.Pile, rolling: bool) -> void:
	var radius: float = director.knox.pile_radius(pile.captives.size())
	var color: Color = Fighter.COLORS[Fighter.Kind.KNOX]
	draw_circle(pile.position, radius, Color(color, 0.18))
	draw_arc(pile.position, radius, 0.0, TAU, 22, color, 1.5, true)
	if not rolling:
		draw_line(state.player_position, pile.position, color, 2.0)
		return
	var angle: float = pile.direction.angle()
	var half_angle: float = acos(Director.Risk.PILE_FRONT_DOT)
	draw_arc(pile.position, radius + 5.0, angle - half_angle, angle + half_angle, 12, RED, 3.0, true)
	draw_line(pile.position, pile.position + pile.direction * (radius + 11.0), RED, 2.0)
	_label("%d · ↔%d" % [pile.captives.size(), pile.bounces_left], pile.position + Vector2(-14, -radius - 7), 10, INK)

func _draw_film_effects() -> void:
	var films: Director.Films = director.films
	if films.field_id != &"":
		var color: Color = Color("#c685f4") if films.field_id == &"gravity" else BLUE
		draw_circle(films.field_center, films.field_radius, Color(color, 0.14))
		draw_arc(films.field_center, films.field_radius, 0.0, TAU, 28, Color(color, 0.72), 2.0)
	for patch: Vector2 in films.wake:
		draw_circle(patch, 23.0, Color(BLUE, 0.10))
	if director.run.has_stunt(&"gravity"):
		draw_arc(state.player_position, 89.0, 0.0, TAU, 42, Color("#c685f446"), 1.0)
	for cue: Director.Films.Cue in films.cues:
		if cue.radius > 0.0:
			var color: Color = ORANGE if cue.kind == Director.Films.CueKind.BARREL else RED
			draw_arc(cue.position, cue.radius, 0.0, TAU, 28, color, 2.0)
			draw_rect(Rect2(cue.position - Vector2.ONE * 5.0, Vector2.ONE * 10.0), color)
		else:
			var length: float = State.FIELD.size.x if cue.direction.x != 0.0 else State.FIELD.size.y
			draw_dashed_line(cue.position, cue.position + cue.direction * (length - 4.0), RED, 1.5, 6.0)
	for ball: Director.Films.Ball in films.balls:
		var color: Color = TEAL if ball.friendly else RED
		draw_circle(ball.position, 7.0, color)
		draw_arc(ball.position, 10.0, 0, TAU, 16, color, 1.2)
	for ally: Director.Films.Ally in films.allies:
		_diamond(ally.position, 8.0, TEAL)

func _draw_field() -> void:
	super._draw_field()
	if director == null or director.sets.active == null:
		return
	var location: Run.LevelSet.Set = director.sets.active
	var color: Color = location.color
	var p: Vector2 = location.position
	draw_rect(State.FIELD.grow(-1.0), Color(color, 0.065))
	draw_circle(p, location.radius, Color(color, 0.137))
	draw_arc(p, location.radius, 0, TAU, 28, Color(color, 0.56), 1.5)
	match location.kind:
		Run.LevelSet.Kind.MEDIC:
			if director.sets.spent:
				color.a = 0.3
			draw_rect(Rect2(p - Vector2(11, 3), Vector2(22, 6)), color)
			draw_rect(Rect2(p - Vector2(3, 11), Vector2(6, 22)), color)
		Run.LevelSet.Kind.TURBINE:
			for lane: int in [-1, 0, 1]:
				var tip: Vector2 = p + Vector2(lane * 18.0, 0)
				draw_polyline(PackedVector2Array([tip + Vector2(-7, -9), tip, tip + Vector2(-7, 9)]), color, 3.0)
		Run.LevelSet.Kind.POWER:
			draw_arc(p, 14.0, 0, TAU, 16, color, 4)
		Run.LevelSet.Kind.DROP:
			draw_rect(Rect2(p - Vector2(15, 11), Vector2(30, 22)), color, false, 3)
			draw_line(p - Vector2(14, 10), p + Vector2(14, 10), color, 2)
		Run.LevelSet.Kind.TRUSS:
			for lane: int in [-1, 0, 1]:
				draw_line(p + Vector2(-18, lane * 8), p + Vector2(18, lane * 8), color, 2)
		Run.LevelSet.Kind.SENTRY:
			_diamond(p, 12.0, color)
			draw_circle(p, 4.0, PANEL)

func _draw_elite() -> void:
	var elite: Director.Elite = director.elite
	if elite.current == null:
		return
	var color := Color("#ffc887")
	if elite.enemy == null:
		var position: Vector2 = elite.gate_position
		draw_arc(position, 16.0, 0, TAU, 22, color, 3.0)
		_center("ELITE IM ANMARSCH  ·  " + elite.title(), 72.0, 12, color)
		return
	var enemy: State.Enemy = elite.enemy
	if enemy.health <= 0:
		return
	var position: Vector2 = enemy.position
	var until: int = elite.strike_tick - state.tick + 1
	if elite.winding_up and until > 0 and not enemy.is_captured:
		if elite.current.style == Director.Elite.Style.BULL:
			draw_line(position, position + elite.strike_direction * 96.0, Color(RED, 0.83), 4.0)
		else:
			for lane: int in [-2, -1, 0, 1, 2]:
				draw_dashed_line(position, position + elite.strike_direction.rotated(lane * 0.24) * 114.0, RED, 1.5, 6)
	var body: Color = INK if enemy.hit_ticks > 0 else color
	if enemy.is_captured:
		body = Fighter.COLORS[director.fighter]
	if elite.current.style == Director.Elite.Style.BULL:
		draw_rect(Rect2(position - Vector2(12, 9), Vector2(24, 18)), body, false, 3.0)
		_diamond(position, 6.0, body)
	else:
		draw_arc(position, 12.0, 0, TAU, 20, body, 3.0)
		draw_arc(position, 7.0, 0, TAU, 18, body, 1.5)
	var bar: Vector2 = position - Vector2(17, 18)
	draw_rect(Rect2(bar, Vector2(34, 3)), PANEL)
	draw_rect(Rect2(bar, Vector2(34.0 * enemy.health / elite.maximum_health, 3)), body)
	var status: String = "  ·  Fangsicher" if state.tick < enemy.capture_protected_until else ""
	_center(elite.title() + "   %d/%d LP" % [enemy.health, elite.maximum_health] + status, 71.0, 11, color)
