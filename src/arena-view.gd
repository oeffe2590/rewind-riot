extends Node2D

const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const INK := Color("#e6f0f3")
const MUTED := Color("#9cb3bf")
const DIM := Color("#65808d")
const GREEN := Color("#9cec83")
const TEAL := Color("#66e5d6")
const RED := Color("#f07079")
const ORANGE := Color("#ffad6e")
const BLUE := Color("#70baff")
const PANEL := Color("#101e29")
const MODE_LABELS: Array[String] = ["A · Solo", "B · Originalspur", "C · Neue Ziele", "D · Rückblick", "E · Handaufnahme"]
const MODE_HINTS: Array[String] = [
	"Nur Echo ist aktiv. Referenz für den Vergleich.",
	"Kopien wiederholen Route und Schüsse in Originalrichtung.",
	"Kopien zielen bei jedem aufgezeichneten Schuss neu.",
	"Leertaste / X spielt die letzten Sekunden der Route ab.",
	"Leertaste / X startet die Aufnahme und spielt sie beim zweiten Druck ab."
]

var state: State
var font: Font = ThemeDB.fallback_font
var uses_mouse: bool
var menu_visible: bool

func _draw() -> void:
	if state == null:
		return
	var field: Rect2 = State.FIELD
	draw_rect(field, Color("#0d1923"))
	for x: int in range(32, 624, 24):
		draw_line(Vector2(x, 53), Vector2(x, 309), Color("#152632"))
	for y: int in range(68, 308, 24):
		draw_line(Vector2(17, y), Vector2(623, y), Color("#152632"))
	draw_rect(field, Color("#36515f"), false)
	for corner: Vector2 in [field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y)]:
		var inward: Vector2 = (field.get_center() - corner).sign()
		draw_line(corner, corner + Vector2(inward.x * 12, 0), DIM)
		draw_line(corner, corner + Vector2(0, inward.y * 12), DIM)

	for crystal: Vector2 in state.crystals:
		_diamond(crystal, 4.0, BLUE)
	for enemy: State.Enemy in state.enemies:
		var color: Color = ORANGE if enemy.is_ranged else RED
		if enemy.hit_ticks > 0:
			color = INK
		if enemy.is_ranged:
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
	var player_color: Color = INK if state.hit_ticks > 24 else GREEN
	draw_circle(state.player_position, 8, player_color)
	draw_line(state.player_position, state.player_position + state.player_facing * 12, player_color, 2)
	_draw_hud()
	if state.is_dead and not menu_visible:
		draw_rect(Rect2(16, 52, 608, 258), Color(0.02, 0.04, 0.06, 0.72))
		draw_rect(Rect2(168, 128, 304, 106), PANEL)
		draw_rect(Rect2(168, 128, 304, 106), RED, false)
		_center("RUN BEENDET", 159, 21, RED)
		_center("Welle %d  ·  %d Gegner erledigt  ·  %d EP" % [state.wave, state.kills, state.experience], 184, 12, INK)
		_center("R / Start  ·  Sofort neu beginnen", 211, 13, GREEN)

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

func _draw_hud() -> void:
	_label("REWIND RIOT", Vector2(16, 23), 19, INK)
	_label("ECHO  /  ARENATEST", Vector2(17, 40), 10, MUTED)
	_label("LP  %d/%d" % [state.health, state.settings.max_health], Vector2(183, 20), 11, GREEN)
	draw_rect(Rect2(183, 28, 83, 5), Color("#264032"))
	draw_rect(Rect2(183, 28, 83.0 * state.health / state.settings.max_health, 5), GREEN)
	_label("WELLE  %02d" % state.wave, Vector2(289, 22), 12, INK)
	_label("%d EP" % state.experience, Vector2(289, 39), 11, BLUE)
	_label(MODE_LABELS[state.tape.mode], Vector2(398, 22), 13, TEAL)
	_label("Seed %d" % state.settings.seed_value, Vector2(398, 39), 10, MUTED)
	_label("F1  Labor", Vector2(558, 27), 12, INK)
	var hint: String = MODE_HINTS[state.tape.mode]
	var hint_color: Color = TEAL
	if state.tape.recording:
		var elapsed: float = (state.tick - state.tape.manual_start_tick) * State.STEP_SECONDS
		hint = "● Aufnahme  %.1f / 4 s   ·   Leertaste / X spielt ab" % elapsed
		hint_color = RED
	elif not state.tape.clips.is_empty():
		hint = "Wiedergabe läuft  ·  Warte bis zur letzten Kopie"
	elif state.next_wave_tick > state.tick:
		hint = "Nächste Welle in %.1f s" % ((state.next_wave_tick - state.tick) * State.STEP_SECONDS)
	_label(hint, Vector2(16, 329), 12, hint_color)
	var aim_label: String = "Mausziel" if uses_mouse else "Autoziel"
	_label("WASD / LS  Bewegen   ·   LMT halten / RS  Zielen   ·   %s   ·   R / Start  Neustart" % aim_label,
		Vector2(16, 348), 11, MUTED)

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
