extends Node2D

const Director = preload("res://src/director-state.gd")
const View = preload("res://src/director-view.gd")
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
		Fighter.Kind.ECHO: hint = "Space / X halten · Überladen   /   Rote Spur · quer ausweichen"
		Fighter.Kind.KNOX: hint = "Anlauf · frontal sammeln   /   Flanke lenkt · Heck beschleunigt"
		Fighter.Kind.ROXY: hint = "Space / X halten · Ankern   /   Bei Grün loslassen"
	if director.is_slingshot():
		hint = "Laufen lädt · zum Werfen in Laufrichtung Space / X drücken"
	_label(hint, Vector2(16, 330), 11, MUTED)
	if director.sets.active != null:
		var location: Run.LevelSet.Set = director.sets.active
		_label(location.title + "   " + location.description, Vector2(16, 349), 10, location.color)

func _draw_risk_hud() -> void:
	var risk: Director.Risk = director.risk
	if director.is_slingshot():
		var charge: float = director.roxy.charge
		var ready: bool = charge >= Director.Roxy.LAUNCH_CHARGE
		match director.roxy.throw_phase:
			Director.Roxy.ThrowPhase.OUTBOUND:
				_label("Space / X · Zurückholen", Vector2(448, 327), 11, GREEN)
			Director.Roxy.ThrowPhase.RETURNING:
				_label("Kugel kehrt zurück", Vector2(448, 327), 11, INK)
			_:
				_draw_meter("Space / X · Wurf bereit" if ready else "Anlauf · %d%%" % roundi(charge * 100.0),
					charge, GREEN if ready else ORANGE, Director.Roxy.LAUNCH_CHARGE)
		return
	match director.fighter:
		Fighter.Kind.KNOX:
			_draw_knox_hud()
		Fighter.Kind.ROXY:
			_draw_roxy_hud()
		Fighter.Kind.ECHO:
			var label: String = "Instabilität"
			if risk.fracture_warning > 0:
				label = "SPUR VERLASSEN"
			elif risk.recovery > 0:
				label = "Zeitbruch / Erholung"
			var tone: Color = RED if risk.meter >= 0.72 or risk.recovery > 0 else ORANGE
			_draw_meter("%s  %d%%" % [label, roundi(risk.meter * 100.0)], risk.meter, tone)

func _draw_knox_hud() -> void:
	var risk: Director.Risk = director.risk
	if risk.pushing != null:
		_label("%d gefangen · Kurve löst" % risk.pushing.captives.size(), Vector2(448, 327), 11, GREEN)
	else:
		var charge: float = director.knox.charge
		var ready: bool = charge >= Director.Knox.PILE_CHARGE
		_draw_meter("Gegner frontal sammeln" if ready else "Anlauf · %d%%" % roundi(charge * 100.0),
			charge, GREEN if ready else ORANGE, Director.Knox.PILE_CHARGE)
	_label("Rollend · %d" % risk.piles.size(), Vector2(448, 352), 9, MUTED)
	if director.run.rank(&"human_cannonball") > 0:
		var action: String = "Space / X · Katapult" if director.tick >= risk.cannonball_ready_at else "Katapult lädt"
		_right_label(action, 352.0, 9, MUTED)

func _draw_roxy_hud() -> void:
	var risk: Director.Risk = director.risk
	if risk.snap_direction != Vector2.ZERO:
		_label("RÜCKSCHLAG · QUER WEG", Vector2(448, 327), 11, RED)
	elif risk.recovery > 0:
		_draw_meter("Erholung", risk.meter, RED)
	else:
		match director.roxy.chain_phase:
			Director.Roxy.ChainPhase.ANCHORED:
				var edge_rank: int = director.run.rank(&"edge")
				var tension: Director.Risk.ChainTension = risk.chain_tension(edge_rank)
				var action: String
				match tension:
					Director.Risk.ChainTension.CRITICAL: action = "JETZT LOSLASSEN"
					Director.Risk.ChainTension.READY: action = "LOSLASSEN"
					_: action = "Leine spannen"
				_draw_meter("%s · %d%%" % [action, roundi(risk.meter * 100.0)], risk.meter,
					View.chain_tension_color(tension), Director.Loadout.surge_threshold(edge_rank))
			Director.Roxy.ChainPhase.REELING:
				_label("Kugel zieht ein", Vector2(448, 327), 11, INK)
			_:
				_label("Space / X halten · Ankern", Vector2(448, 327), 11, INK)

func _draw_meter(label: String, fraction: float, tone: Color, threshold: float = 0.0) -> void:
	_label(label, Vector2(448, 327), 11, tone)
	draw_rect(Rect2(448, 334, 172, 5), DIM)
	draw_rect(Rect2(448, 334, 172 * fraction, 5), tone)
	if threshold > 0.0:
		var marker_x: float = 448.0 + 172.0 * threshold
		draw_line(Vector2(marker_x, 332), Vector2(marker_x, 341), INK, 1.0)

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
