extends Node2D

const Director = preload("res://src/director-state.gd")
const View = preload("res://src/arena-view.gd")
const Camera = preload("res://src/director-camera.gd")
const Warnings = preload("res://src/director-warnings.gd")
const Run = Director.Run
const Fighter = Director.Fighter
const INK: Color = View.INK
const MUTED: Color = View.MUTED
const BLUE: Color = View.BLUE
const DIM: Color = View.DIM
const RED: Color = View.RED
const ORANGE: Color = View.ORANGE
const GREEN := Color("#8de9a6")

var director: Director
var camera: Camera
var warnings := Warnings.new()
var font: Font = ThemeDB.fallback_font

func _draw() -> void:
	draw_rect(Camera.VIEWPORT.grow(1.0), Color("#36515f"), false)
	_draw_risk_hud()
	_draw_elite_hud()
	_draw_warnings()
	var run: Run = director.run
	var accent: Color = director.character.color
	_label(director.character.title.to_upper(), Vector2(16, 20), 17, accent)
	_label("LP %d/%d   ·   Lv %d" % [director.health, director.max_health, run.level], Vector2(16, 39), 11, INK)
	_label("WELLE " + run.wave_label(), Vector2(151, 20), 13, INK)
	_label("%02d s   ·   %d Cr   ·   %d EP" % [ceili((Run.WAVE_TICKS - run.wave_tick) / 60.0),
		run.credits, director.experience], Vector2(151, 39), 11, BLUE)
	_label("Ausw. %d%%" % director.dodge_percent(), Vector2(86, 20), 10, MUTED)
	if run.difficulty == Run.Difficulty.Tier.FINAL_CUT and run.wave == Run.WAVE_COUNT and not run.is_endless:
		var goal: String = "FINALE ERLEDIGT" if director.elite.has_defeated_finale() else "FINALE BESIEGEN"
		_right_label(goal, 20.0, 10, ORANGE)
	else:
		_label("GRAND", Vector2(570, 20), 11, MUTED)
	if run.film != null:
		_label(run.film.display_name(), Vector2(346, 21), 15, accent)
		_label("Filmreihen %d/%d · Pause für Details" % [run.stunts.size(), Run.FILM_SLOTS], Vector2(346, 40), 10, INK)
	var hint: String
	match director.fighter:
		Fighter.Kind.ECHO: hint = "Space / X halten · Überladen      Rote Spur · seitlich ausweichen"
		Fighter.Kind.KNOX: hint = "Anlaufen und abbiegen · Flanke lenkt · Heck beschleunigt"
		Fighter.Kind.ROXY: hint = "Space / X halten · Ankern      Bei Grün lösen · bei Rot quer ausweichen"
	if director.is_slingshot():
		hint = "Laufen lädt · Space / X wirft oder holt die Kugel zurück"
	var items: PackedStringArray = run.active_specials()
	if not items.is_empty():
		hint = "  /  ".join(items)
	_label(hint, Vector2(16, 330), 11, MUTED)
	if director.sets.active != null:
		var location: Run.LevelSet.Set = director.sets.active
		_label(location.title + "   " + location.description, Vector2(16, 349), 10, location.color)

func _draw_risk_hud() -> void:
	if director.is_slingshot():
		var charge: float = director.roxy.charge
		var ready: bool = charge >= Director.Roxy.LAUNCH_CHARGE
		var tone: Color = GREEN if ready else ORANGE
		_label("Schleuder  %d%%" % roundi(charge * 100.0), Vector2(448, 327), 11, tone)
		draw_rect(Rect2(448, 334, 172, 5), DIM)
		draw_rect(Rect2(448, 334, 172 * charge, 5), tone)
		return
	var risk: Director.Risk = director.risk
	var risk_label: String
	match director.fighter:
		Fighter.Kind.ECHO: risk_label = "Instabilität"
		Fighter.Kind.KNOX: risk_label = "Lawinen  %d" % risk.piles.size()
		Fighter.Kind.ROXY: risk_label = "Seilspannung"
	if risk.fracture_warning > 0:
		risk_label = "SPUR VERLASSEN"
	elif risk.recovery > 0:
		risk_label = "Zeitbruch / Erholung" if director.fighter == Fighter.Kind.ECHO else "Rückschlag / Erholung"
	elif director.fighter == Fighter.Kind.ROXY and maxf(risk.meter, risk.surge) >= _roxy_release_threshold():
		risk_label = "ZUG BEREIT" if risk.meter < 0.9 else "JETZT LÖSEN"
	elif risk.meter >= 0.72:
		risk_label += "  !"
	var color: Color = RED if risk.meter >= 0.72 or risk.recovery > 0 else ORANGE
	var meter: float = risk.meter
	if director.fighter == Fighter.Kind.ROXY and risk.recovery == 0:
		meter = maxf(meter, risk.surge)
		color = RED if meter >= 0.9 else GREEN if meter >= _roxy_release_threshold() else ORANGE
	if director.fighter != Fighter.Kind.KNOX:
		risk_label += "  %d%%" % roundi(meter * 100.0)
	_label(risk_label, Vector2(448, 327), 11, color)
	draw_rect(Rect2(448, 334, 172, 5), DIM)
	draw_rect(Rect2(448, 334, 172 * meter, 5), color)
	if director.fighter == Fighter.Kind.ROXY and risk.recovery == 0:
		var marker_x: float = 448.0 + 172.0 * _roxy_release_threshold()
		draw_line(Vector2(marker_x, 332), Vector2(marker_x, 341), INK, 1.0)
	if director.run.rank(&"human_cannonball") > 0:
		var launch: String = "Space / X · Katapult an der Flanke" if director.tick >= risk.cannonball_ready_at else "Katapult lädt"
		_label(launch, Vector2(448, 352), 9, MUTED)

func _roxy_release_threshold() -> float:
	return Director.Loadout.surge_threshold(director.run.rank(&"edge"))

func _draw_elite_hud() -> void:
	var elite: Director.Elite = director.elite
	if elite.current == null:
		return
	var color := Color("#ffc887")
	if elite.enemy == null:
		_right_label("Anmarsch · " + elite.title(), 39.0, 10, color)
		return
	var enemy: Director.Enemy = elite.enemy
	if enemy.health <= 0:
		return
	var status: String = " · Fangsicher" if director.tick < enemy.capture_protected_until else ""
	_right_label(elite.title() + " %d/%d" % [enemy.health, elite.maximum_health] + status, 39.0, 9, color)

func _draw_warnings() -> void:
	var visible: Rect2 = camera.visible_world()
	var translation: Vector2 = Camera.VIEWPORT.position - visible.position
	for marker: Warnings.Marker in warnings.collect(director, visible):
		var point: Vector2 = marker.position + translation
		var front: Vector2 = marker.direction
		var side: Vector2 = front.orthogonal()
		var color: Color = RED if marker.is_active else ORANGE
		draw_circle(point, 11.0, Color("#0a0f14"), true, -1.0, true)
		draw_arc(point, 11.0, 0.0, TAU, 22, color, 1.0, true)
		draw_colored_polygon(PackedVector2Array([point + front * 6.0,
			point - front * 4.0 + side * 4.5, point - front * 4.0 - side * 4.5]), color)

func _label(text: String, point: Vector2, size: int, color: Color) -> void:
	draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)

func _right_label(text: String, y: float, size: int, color: Color) -> void:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	_label(text, Vector2(Camera.VIEWPORT.end.x - width, y), size, color)
