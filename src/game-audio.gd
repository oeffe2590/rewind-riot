extends Node

enum Cue { MENU, COMBAT, FINALE }
enum Effect {
	UI, TAPE, CUT, PURCHASE, UNLOCK, EXPERIENCE, SHOT, ECHO, TIME,
	AVALANCHE, CHAIN, SLINGSHOT, HIT, DAMAGE, WARNING, WIN, LOSS, ELITE
}

const MUSIC: Array[String] = ["after-hours", "tracking-error", "final-rewind"]
const EFFECTS: Array[String] = [
	"ui", "tape", "cut", "purchase", "unlock", "experience", "shot", "echo", "time",
	"avalanche", "chain", "slingshot", "hit", "damage", "warning", "win", "loss", "elite"
]
const EFFECT_DB: Array[float] = [
	-12, -9, -9, -9, -7, -16, -14, -19, -10,
	-9, -11, -11, -16, -8, -9, -7, -7, -8
]
const COOLDOWN_MS: Array[int] = [
	75, 220, 220, 120, 450, 180, 90, 150, 300,
	220, 220, 220, 120, 220, 800, 700, 700, 900
]
const PRIORITY: Array[int] = [1, 2, 2, 2, 3, 0, 0, 0, 2, 2, 2, 2, 0, 3, 3, 4, 4, 3]
const VOICE_COUNT: int = 8
const MUSIC_DB: float = -9.0
const FADE_SECONDS: float = 0.4
const SETTINGS_PATH: String = "user://audio.cfg"
const MUSIC_BUS: StringName = &"Music"
const EFFECTS_BUS: StringName = &"Effects"

signal settings_saved(error: Error)

var _music_players: Array[AudioStreamPlayer] = []
var _music_gains: Array[float] = [0.0, 0.0, 0.0]
var _voices: Array[AudioStreamPlayer] = []
var _voice_priorities: PackedInt32Array
var _next_play_ms: PackedInt64Array
var _effects: Array[AudioStream] = []
var _cue: Cue = Cue.MENU
var _is_suspended: bool
var _has_audio_output: bool
var _settings := ConfigFile.new()
var _save_timer := Timer.new()
var settings_error: Error = OK

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var result: Error = _settings.load(SETTINGS_PATH)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		settings_error = result
	for bus: StringName in [MUSIC_BUS, EFFECTS_BUS]:
		_apply_bus(bus)
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.25
	_save_timer.timeout.connect(save_settings)
	add_child(_save_timer)
	_has_audio_output = AudioServer.get_driver_name() != "Dummy"
	if not _has_audio_output:
		set_process(false)
		return
	for track: String in MUSIC:
		var player := AudioStreamPlayer.new()
		player.bus = MUSIC_BUS
		player.stream = load("res://audio/music/%s.ogg" % track) as AudioStream
		player.volume_db = -80.0
		add_child(player)
		_music_players.append(player)
	_next_play_ms.resize(EFFECTS.size())
	for effect: String in EFFECTS:
		_effects.append(load("res://audio/effects/%s.ogg" % effect) as AudioStream)
	_voice_priorities.resize(VOICE_COUNT)
	for i: int in range(VOICE_COUNT):
		var player := AudioStreamPlayer.new()
		player.bus = EFFECTS_BUS
		add_child(player)
		_voices.append(player)

func _process(delta: float) -> void:
	if _is_suspended:
		return
	for i: int in range(_music_players.size()):
		var player: AudioStreamPlayer = _music_players[i]
		var target: float = 1.0 if i == _cue else 0.0
		var gain: float = move_toward(_music_gains[i], target, delta / FADE_SECONDS)
		if gain > 0.0:
			if player.stream_paused:
				player.stream_paused = false
			elif not player.playing:
				player.play()
		elif player.playing and not player.stream_paused:
			player.stream_paused = true
		_music_gains[i] = gain
		player.volume_db = MUSIC_DB + linear_to_db(maxf(gain, 0.0001))

func select_music(cue: Cue) -> void:
	_cue = cue

func reset_combat_music() -> void:
	if not _has_audio_output:
		return
	for cue: Cue in [Cue.COMBAT, Cue.FINALE]:
		_music_players[cue].stop()
		_music_gains[cue] = 0.0

func suspend_music(value: bool) -> void:
	_is_suspended = value
	if value:
		for player: AudioStreamPlayer in _music_players:
			if player.playing:
				player.stream_paused = true

func play_combat_effect(effect: StringName) -> void:
	var index: int = EFFECTS.find(String(effect))
	if index >= 0:
		play_effect(index as Effect)

func play_effect(effect: Effect) -> void:
	if not _has_audio_output:
		return
	var now: int = Time.get_ticks_msec()
	if now < _next_play_ms[effect] or is_muted(EFFECTS_BUS) or volume_percent(EFFECTS_BUS) == 0:
		return
	var priority: int = PRIORITY[effect]
	var slot: int = -1
	for i: int in range(_voices.size()):
		if not _voices[i].playing:
			slot = i
			break
		if _voice_priorities[i] < priority:
			priority = _voice_priorities[i]
			slot = i
	if slot < 0:
		return
	_next_play_ms[effect] = now + COOLDOWN_MS[effect]
	var voice: AudioStreamPlayer = _voices[slot]
	voice.stop()
	voice.stream = _effects[effect]
	voice.volume_db = EFFECT_DB[effect]
	_voice_priorities[slot] = PRIORITY[effect]
	voice.play()

func volume_percent(bus: StringName) -> int:
	var value: Variant = _settings.get_value(String(bus), "volume", 80 if bus == MUSIC_BUS else 85)
	return clampi(value, 0, 100) if typeof(value) == TYPE_INT else 80

func is_muted(bus: StringName) -> bool:
	var value: Variant = _settings.get_value(String(bus), "mute", false)
	return value if typeof(value) == TYPE_BOOL else false

func set_volume_percent(value: float, bus: StringName) -> void:
	_settings.set_value(String(bus), "volume", clampi(roundi(value), 0, 100))
	_apply_bus(bus)
	_save_timer.start()

func set_muted(value: bool, bus: StringName) -> void:
	_settings.set_value(String(bus), "mute", value)
	_apply_bus(bus)
	_save_timer.start()

func save_settings() -> void:
	_save_timer.stop()
	settings_error = _settings.save(SETTINGS_PATH)
	settings_saved.emit(settings_error)

func _apply_bus(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, volume_percent(bus) / 100.0)))
	AudioServer.set_bus_mute(index, is_muted(bus) or volume_percent(bus) == 0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _save_timer.is_stopped():
		save_settings()

func stop_playback() -> void:
	set_process(false)
	for player: AudioStreamPlayer in _music_players + _voices:
		player.stream_paused = false
		player.stop()
		player.stream = null

func _exit_tree() -> void:
	stop_playback()
