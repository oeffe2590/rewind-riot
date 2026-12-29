extends Node2D

const State = preload("res://src/arena-state.gd")
const Fighter = State.Fighter
const INK := Color("#e6f0f3")
const MUTED := Color("#9cb3bf")
const DIM := Color("#65808d")
const GREEN := Color("#9cec83")
const TEAL := Color("#66e5d6")
const RED := Color("#f07079")
const ORANGE := Color("#ffad6e")
const BLUE := Color("#70baff")
const PANEL := Color("#101e29")


var state: State
var font: Font = ThemeDB.fallback_font
var uses_mouse: bool
var menu_visible: bool

func _draw() -> void:
	if state == null:
		return
	var camera: Transform2D = world_transform()
	draw_set_transform_matrix(camera)
	_draw_field()

	for crystal: Vector2 in state.crystals:
		_diamond(crystal, 4.0, BLUE)
	if state.knox.pile_phase != State.Knox.PilePhase.FREE:
		_draw_pile()
	for enemy: State.Enemy in state.enemies:
		var color: Color = ORANGE if enemy.is_ranged else RED
		if enemy.is_captured:
			color = Fighter.COLORS[state.fighter]
			draw_arc(enemy.position, 8.0, 0, TAU, 12, Color(color, 0.56), 1.0, true)
		elif enemy.flight_ticks > 0:
			draw_line(enemy.position, enemy.position - enemy.knockback * 0.07, Fighter.COLORS[Fighter.Kind.KNOX], 2)
			color = Fighter.COLORS[Fighter.Kind.KNOX]
		elif enemy.hit_ticks > 0:
			color = INK
		if enemy.pattern != State.EnemyPattern.STANDARD:
			_draw_enemy_pattern(enemy, color)
		elif enemy.is_ranged:
			var direction: Vector2 = (state.player_position - enemy.position).normalized()
			if direction == Vector2.ZERO:
				direction = Vector2.RIGHT
			var flank: Vector2 = direction.orthogonal()
			draw_colored_polygon(PackedVector2Array([
				enemy.position + direction * 8,
				enemy.position - direction * 5 + flank * 6,
				enemy.position - direction * 5 - flank * 6
			]), color)
		else:
			draw_rect(Rect2(enemy.position - Vector2(5, 5), Vector2(10, 10)), color)
	_draw_projectiles()
	for copy: Vector2 in state.tape.copies:
		draw_circle(copy, 8, Color(TEAL, 0.27))
		draw_arc(copy, 8, 0, TAU, 20, Color(TEAL, 0.75), 1.0, true)
	var accent: Color = Fighter.COLORS[state.fighter]
	if state.effect_ticks > 0:
		var progress: float = 1.0 - state.effect_ticks / 16.0
		draw_arc(state.effect_origin, lerpf(8.0, state.effect_radius, progress), 0.0, TAU, 28,
			Color(accent, 1.0 - progress), 2.0, true)
	if state.shield_ticks > 0:
		draw_arc(state.player_position, 12, 0.0, TAU, 20, accent, 1.0, true)
	var player_color: Color = INK if state.hit_ticks > 24 else (GREEN if state.fighter == Fighter.Kind.ECHO else accent)
	if state.fighter == Fighter.Kind.KNOX:
		if state.knox.dash_ticks > 0:
			draw_line(state.player_position, state.player_position - state.knox.dash_direction * 24,
				Color(accent, 0.6), 4.0)
		draw_rect(Rect2(state.player_position - Vector2.ONE * 8, Vector2.ONE * 16), player_color)
	elif state.fighter == Fighter.Kind.ROXY:
		for ball: State.Roxy.Ball in state.roxy.balls:
			_draw_wrecking_ball(ball, accent)
		_diamond(state.player_position, 10.0, player_color)
	else:
		draw_circle(state.player_position, 8, player_color)
		draw_line(state.player_position, state.player_position + state.player_facing * 12, player_color, 2)
	_draw_combat_overlays()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_hud()
	if state.is_dead and not menu_visible:
		draw_rect(Rect2(16, 52, 608, 258), Color(0.02, 0.04, 0.06, 0.72))
		draw_rect(Rect2(168, 128, 304, 106), PANEL)
		draw_rect(Rect2(168, 128, 304, 106), RED, false)
		_center("RUN BEENDET", 159, 21, RED)
		_center("Welle %d  ·  %d Gegner erledigt  ·  %d EP" % [state.wave, state.kills, state.experience], 184, 12, INK)
		_center("R / Start  ·  Sofort neu beginnen", 211, 13, GREEN)

func world_transform() -> Transform2D:
	return Transform2D.IDENTITY

func _draw_field() -> void:
	var field: Rect2 = state.field
	draw_rect(field, Color("#0d1923"))
	for x: int in range(int(field.position.x) + 16, int(field.end.x), 24):
		draw_line(Vector2(x, field.position.y + 1), Vector2(x, field.end.y - 1), Color("#152632"))
	for y: int in range(int(field.position.y) + 16, int(field.end.y), 24):
		draw_line(Vector2(field.position.x + 1, y), Vector2(field.end.x - 1, y), Color("#152632"))
	draw_rect(field, Color("#36515f"), false)
	for corner: Vector2 in [field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)]:
		var inward: Vector2 = (field.get_center() - corner).sign()
		draw_line(corner, corner + Vector2(inward.x * 12, 0), DIM)
		draw_line(corner, corner + Vector2(0, inward.y * 12), DIM)


func _draw_enemy_pattern(enemy: State.Enemy, color: Color) -> void:
	match enemy.pattern:
		State.EnemyPattern.CHARGER:
			_diamond(enemy.position, 8.0, color)
			if enemy.maneuver_tick > state.tick and not enemy.is_captured:
				draw_line(enemy.position, enemy.position + enemy.charge_direction * 64.0, Color(RED, 0.75), 1.5)
		State.EnemyPattern.STRAFER:
			draw_arc(enemy.position, 7.0, 0.2, TAU - 0.2, 12, ORANGE, 2.0)
			draw_circle(enemy.position, 2.5, color)
		State.EnemyPattern.REVENANT:
			draw_line(enemy.position - Vector2(6, 6), enemy.position + Vector2(6, 6), BLUE, 2.5)
			draw_line(enemy.position - Vector2(6, -6), enemy.position + Vector2(6, -6), BLUE, 2.5)

func _draw_pile() -> void:
	var center: Vector2 = state.knox.pile_position
	var direction: Vector2 = state.knox.pile_direction
	var radius: float = state.knox.pile_radius(state.pile_enemies.size())
	var accent: Color = Fighter.COLORS[Fighter.Kind.KNOX]
	draw_circle(center, radius, Color(accent, 0.16), true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 28, Color(accent, 0.7), 1.5, true)
	if state.knox.pile_phase == State.Knox.PilePhase.ROLLING:
		for lane: int in [-1, 0, 1]:
			var edge: Vector2 = center + direction.orthogonal() * radius * lane * 0.58
			draw_line(edge - direction * radius * 2.0, edge, Color(accent, 0.45), 2.0, true)
		var tip: Vector2 = center + direction * (radius + 14.0)
		var wing: Vector2 = direction.orthogonal() * 5.0
		draw_line(tip - direction * 8.0 + wing, tip, accent, 2.0, true)
		draw_line(tip - direction * 8.0 - wing, tip, accent, 2.0, true)
	else:
		draw_line(state.player_position, center, Color(accent, 0.7), 3.0, true)

func _draw_wrecking_ball(ball: State.Roxy.Ball, accent: Color) -> void:
	var position: Vector2 = ball.position
	var anchor: Vector2 = state.player_position
	if ball.swing_speed > 90.0:
		draw_line(position, position.lerp(ball.previous_position, 2.5), Color(accent, 0.44), 5.0, true)
	draw_line(anchor, position, Color("#371e46"), 5.0, true)
	match state.roxy.chain_phase:
		State.Roxy.ChainPhase.ANCHORED:
			var taut: bool = anchor.distance_to(position) >= State.Roxy.MAX_CHAIN_LENGTH - 12.0
			draw_line(anchor, position, INK if taut else accent, 3.0, true)
			draw_arc(position, 14.0, 0.0, TAU, 24, accent, 2.0, true)
			draw_line(position - Vector2(0, 11), position + Vector2(0, 13), accent, 2.0, true)
		State.Roxy.ChainPhase.REELING:
			draw_line(anchor, position, INK, 3.0, true)
		_:
			draw_dashed_line(anchor, position, accent, 2.0, 3.0, false, true)
	draw_circle(position, State.Roxy.BALL_RADIUS, Color("#36194b"), true, -1.0, true)
	draw_arc(position, State.Roxy.BALL_RADIUS - 1.0, 0.0, TAU, 20, accent, 2.0, true)
	_diamond(position, 3.5, accent)

func _draw_projectiles() -> void:
	var friendly := PackedVector2Array()
	var echo := PackedVector2Array()
	var hostile := PackedVector2Array()
	for projectile: State.Projectile in state.projectiles:
		var position: Vector2 = projectile.position
		match projectile.faction:
			State.Faction.HOSTILE:
				hostile.append(position - Vector2(2, 0))
				hostile.append(position + Vector2(2, 0))
			State.Faction.PLAYER:
				friendly.append(position - projectile.velocity.normalized() * 5)
				friendly.append(position)
			State.Faction.ECHO:
				echo.append(position - projectile.velocity.normalized() * 5)
				echo.append(position)
	if not friendly.is_empty():
		draw_multiline(friendly, GREEN, 2.0)
	if not echo.is_empty():
		draw_multiline(echo, TEAL, 2.0)
	if not hostile.is_empty():
		draw_multiline(hostile, ORANGE, 4.0)

func _draw_combat_overlays() -> void:
	pass

func _draw_hud() -> void:
	_label("REWIND RIOT", Vector2(16, 23), 19, INK)
	var subtitle: String = "ARENATEST"
	match state.fighter:
		Fighter.Kind.KNOX: subtitle = "SCHUSSFREI"
		Fighter.Kind.ROXY: subtitle = "THE WRECKING QUEEN"
	_label(Fighter.NAMES[state.fighter].to_upper() + "  /  " + subtitle, Vector2(17, 40), 10, MUTED)
	_label("LP  %d/%d" % [state.health, state.max_health], Vector2(183, 20), 11, GREEN)
	draw_rect(Rect2(183, 28, 83, 5), Color("#264032"))
	draw_rect(Rect2(183, 28, 83.0 * state.health / state.max_health, 5), GREEN)
	_label("WELLE  %02d" % state.wave, Vector2(289, 22), 12, INK)
	_label("%d EP" % state.experience, Vector2(289, 39), 11, BLUE)
	var accent: Color = Fighter.COLORS[state.fighter]
	_label(Fighter.label(state.fighter, state.variant), Vector2(398, 22), 13, accent)
	var status: String = "Seed %d" % state.settings.seed_value
	if state.fighter == Fighter.Kind.KNOX:
		var charge: int = roundi(state.knox.charge * 100.0)
		match state.variant:
			State.Knox.PILE_UP:
				match state.knox.pile_phase:
					State.Knox.PilePhase.PUSHING:
						status = "Schiebt  ·  %d Gegner" % state.pile_enemies.size()
					State.Knox.PilePhase.ROLLING:
						status = "Rollt  ·  %d Gegner" % state.pile_enemies.size()
					_:
						status = "%d %%  ·  %s" % [charge, "Fangbereit" if state.knox.charge >= State.Knox.PILE_CHARGE else "Anlauf"]
						if state.effect_ticks > 0:
							status = "Wandtreffer"
			0, 2:
				var threshold: float = State.Knox.RAM_CHARGE if state.variant == 0 else State.Knox.DOMINO_CHARGE
				status = "%d %%  ·  %s" % [charge, "Rammen bereit" if state.knox.charge >= threshold else "Anlauf"]
			4:
				status = "%d %%  ·  Konter %d/3" % [charge, state.knox.counter_hits]
				if state.knox.recovery_ticks > 0:
					status += "  ·  Pause"
			_:
				status = "%d %%  ·  %s" % [charge, "Bereit" if state.knox.recovery_ticks == 0 else "Pause"]
	elif state.fighter == Fighter.Kind.ROXY:
		match state.variant:
			State.Roxy.Mode.TORNADO, State.Roxy.Mode.TWIN_TROUBLE:
				status = "Drehzahl  %d %%" % roundi(state.roxy.spin * 100.0)
			State.Roxy.Mode.SLINGSHOT:
				match state.roxy.throw_phase:
					State.Roxy.ThrowPhase.OUTBOUND: status = "Kugel unterwegs"
					State.Roxy.ThrowPhase.RETURNING: status = "Kugel kehrt zurück"
					_:
						var readiness: String = "Bereit" if state.roxy.charge >= State.Roxy.LAUNCH_CHARGE else "Lädt"
						status = "%s  ·  %d %%" % [readiness, roundi(state.roxy.charge * 100.0)]
			State.Roxy.Mode.CLOTHESLINE:
				match state.roxy.chain_phase:
					State.Roxy.ChainPhase.ANCHORED:
						var length: float = state.roxy.balls[0].position.distance_to(state.player_position)
						var tension: int = roundi(100.0 * length / State.Roxy.MAX_CHAIN_LENGTH)
						status = "Gefangen %d  ·  Leine %d %%" % [state.chain_enemies.size(), tension]
					State.Roxy.ChainPhase.REELING:
						status = "Zieht ein  ·  %d Gegner" % state.chain_enemies.size()
					_:
						status = "Freies Pendel"
			State.Roxy.Mode.CHAIN_REACTION:
				status = "Trefferserie  %d / %d" % [state.roxy.combo, State.Roxy.MAX_COMBO]
			_:
				status = "Schwung  %d" % roundi(state.roxy.balls[0].swing_speed)
	_label(status, Vector2(398, 39), 10, MUTED)
	_label("F1  Labor", Vector2(558, 27), 12, INK)
	var hint: String = Fighter.hint(state.fighter, state.variant)
	var hint_color: Color = accent
	if state.tape.recording:
		var elapsed: float = (state.tick - state.tape.manual_start_tick) * State.STEP_SECONDS
		hint = "● Aufnahme  %.1f / 4 s   ·   Leertaste / X spielt ab" % elapsed
		hint_color = RED
	elif not state.tape.clips.is_empty():
		hint = "Wiedergabe läuft  ·  Warte bis zur letzten Kopie"
	elif state.fighter == Fighter.Kind.KNOX and state.variant == State.Knox.PILE_UP:
		match state.knox.pile_phase:
			State.Knox.PilePhase.PUSHING:
				hint = "Du biegst ab, die Horde nicht. Mach einen scharfen Haken."
			State.Knox.PilePhase.ROLLING:
				hint = "Seitlich in die Lawine laufen, um sie umzulenken. An der Wand räumt sie ab."
	elif state.fighter == Fighter.Kind.ROXY and state.variant == State.Roxy.Mode.CLOTHESLINE:
		match state.roxy.chain_phase:
			State.Roxy.ChainPhase.ANCHORED:
				hint = "Kugel verankert. Gegner mit der Leine fangen. Leertaste / X loslassen zum Einziehen."
			State.Roxy.ChainPhase.REELING:
				hint = "Kugel zieht die Gefangenen ein. Danach schwingt sie wieder frei."
	elif state.next_wave_tick > state.tick:
		hint = "Nächste Welle in %.1f s" % ((state.next_wave_tick - state.tick) * State.STEP_SECONDS)
	_label(hint, Vector2(16, 329), 12, hint_color)
	var controls: String = "WASD / LS  Laufen  ·  1–6  Variante  ·  F2–F4  Figur  ·  R  Neu"
	if state.fighter == Fighter.Kind.ECHO:
		var aim_label: String = "Mausziel" if uses_mouse else "Autoziel"
		controls = "WASD / LS  Laufen  ·  LMT / RS  Zielen  ·  %s  ·  1–5  Variante  ·  F2–F4  Figur  ·  R  Neu" % aim_label
	_label(controls, Vector2(16, 348), 11, MUTED)

func _diamond(center: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)
	]), color)

func _label(value: String, position: Vector2, size: int, color: Color) -> void:
	draw_string(font, position, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(value: String, y: float, size: int, color: Color) -> void:
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_label(value, Vector2((640.0 - width) / 2.0, y), size, color)
