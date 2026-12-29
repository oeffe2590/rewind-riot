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
		_label("Stunts aktiv  %d" % run.stunts.size(), Vector2(346, 40), 11, INK)
	_label("WASD / Stick · Bewegen     Space / X · Fähigkeit", Vector2(16, 336), 11, MUTED)
