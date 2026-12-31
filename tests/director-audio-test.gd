extends SceneTree

const Director = preload("res://src/director-cut.gd")
const Mixer = preload("res://src/game-audio.gd")
const SCENE = preload("res://director-cut.tscn")

var failures: int
var checks: int
var game: Director
var mixer: Mixer
var music_capture: AudioEffectCapture
var effect_capture: AudioEffectCapture
var recording: AudioEffectRecord
var output_path: String

func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.size() != 1 or DisplayServer.get_name() == "headless":
		printerr("Usage: graphical Godot --script res://tests/director-audio-test.gd -- OUTPUT_DIR|reload")
		quit(2)
		return
	output_path = arguments[0]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	call_deferred("_run")

func _run() -> void:
	mixer = root.get_node("GameAudio")
	if output_path == "reload":
		_check(mixer.is_muted(Mixer.EFFECTS_BUS), "Effects mute restored after restart")
		_check(mixer.volume_percent(Mixer.EFFECTS_BUS) == 65, "Effects volume restored after restart")
		_check(mixer.volume_percent(Mixer.MUSIC_BUS) == 63, "Music volume restored after restart")
		_check(not mixer.is_muted(Mixer.MUSIC_BUS), "Music unmute restored after restart")
		mixer.stop_playback()
		await create_timer(0.20).timeout
		_finish()
		return
	music_capture = _capture(Mixer.MUSIC_BUS)
	effect_capture = _capture(Mixer.EFFECTS_BUS)
	recording = AudioEffectRecord.new()
	recording.format = AudioStreamWAV.FORMAT_16_BITS
	var master_index: int = AudioServer.get_bus_index(&"Master")
	AudioServer.add_bus_effect(master_index, recording)
	recording.set_recording_active(true)
	game = SCENE.instantiate()
	game.progression_path = ""
	root.add_child(game)
	root.grab_focus()
	await create_timer(0.65).timeout
	_check(_peak(music_capture) > 0.008, "Non-silent main menu soundtrack")
	for cue: AudioStreamPlayer in mixer._music_players:
		var stream: AudioStreamOggVorbis = cue.stream
		_check(stream != null and stream.loop and stream.get_length() > 28, "Imported music loops for roughly one wave")

	await _click(_button("Ton"))
	_check(game.menu.is_audio_open, "Sound settings opened by mouse")
	var music_volume: HSlider = game.menu.surface.get_node("MusicVolume")
	var music_mute: CheckButton = game.menu.surface.get_node("MusicMute")
	var effect_volume: HSlider = game.menu.surface.get_node("EffectsVolume")
	var effect_mute: CheckButton = game.menu.surface.get_node("EffectsMute")
	_check(root.gui_get_focus_owner() == music_volume, "Music slider starts with keyboard focus")
	_key(KEY_RIGHT)
	_check(music_volume.value == 81, "Keyboard changes the slider")
	music_volume.value = 63
	effect_volume.value = 65
	await _click(music_mute)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Mixer.MUSIC_BUS)), "Music switches to mute")
	await _click(music_mute)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(Mixer.MUSIC_BUS)), "Music switches back on")
	await _screenshot("audio-home.png")
	await _click(_button("Zurück"))

	effect_capture.clear_buffer()
	music_capture.clear_buffer()
	game._prepare_run(Director.Fighter.Kind.ECHO, 2590)
	game._show_menu()
	game._select(0)
	game.state.spawns_enabled = false
	game.state.add_enemy(game.state.player_position + Vector2(90, 0), false)
	Input.action_press(&"ability")
	game.ability_pending = true
	await create_timer(0.65).timeout
	Input.action_release(&"ability")
	_check(_peak(music_capture) > 0.008, "Non-silent combat music")
	_check(_peak(effect_capture) > 0.008, "Tape and Echo cues reach the effects bus")

	var combat: AudioStreamPlayer = mixer._music_players[Mixer.Cue.COMBAT]
	_key(KEY_ESCAPE)
	var paused_position: float = combat.get_playback_position()
	await create_timer(0.23).timeout
	_check(game.paused and combat.stream_paused, "Pause freezes the combat player")
	_check(absf(combat.get_playback_position() - paused_position) < 0.07, "Pause preserves position")
	await _click(_button("Ton"))
	_check(game.paused and game.menu.is_audio_open, "In-run sound settings keep simulation paused")
	await _screenshot("audio-pause.png")
	_key(KEY_ESCAPE)
	_check(game.paused and not game.menu.is_audio_open, "Escape returns to the pause menu")
	_key(KEY_ESCAPE)
	await create_timer(0.25).timeout
	print("Pause %.3fs → resume %.3fs" % [paused_position, combat.get_playback_position()])
	_check(not game.paused and combat.get_playback_position() > paused_position + 0.12, "Resume continues the same cue")

	game.state.run.wave_tick = Director.Run.WAVE_TICKS - 1
	await create_timer(0.62).timeout
	_check(game.state.run.phase != Director.Run.Phase.PLAY and combat.stream_paused, "CUT crossfades to store music")
	var cut_position: float = combat.get_playback_position()
	_start_next_wave()
	await create_timer(0.27).timeout
	print("CUT %.3fs → next wave %.3fs" % [cut_position, combat.get_playback_position()])
	_check(combat.get_playback_position() > cut_position + 0.12, "Next wave retains the combat loop position")
	combat.seek(combat.stream.get_length() - 0.15)
	await create_timer(0.35).timeout
	_check(combat.playing and combat.get_playback_position() < 0.45, "Combat wraps at the imported audio loop boundary")

	game.state.run.wave = 7
	game.state.run.wave_tick = Director.Run.WAVE_TICKS - 1
	await process_frame
	await create_timer(0.10).timeout
	_start_next_wave()
	await create_timer(0.55).timeout
	_check(game.state.wave == 8 and mixer._music_players[Mixer.Cue.FINALE].get_playback_position() > 0.25,
		"Wave eight switches to the finale cue")

	_test_voice_budget()
	await create_timer(1.7).timeout
	game.state.kills = 25
	_check(game._record_progress(Director.Progress.Outcome.ABORTED) == OK
		and game.progress.is_character_unlocked(Director.State.Content.GUEST_ID)
		and mixer._next_play_ms[Mixer.Effect.UNLOCK] > 0, "First Blood unlock plays a fanfare")
	mixer._next_play_ms[Mixer.Effect.UNLOCK] = 0
	_check(game._record_progress(Director.Progress.Outcome.ABORTED) == OK
		and mixer._next_play_ms[Mixer.Effect.UNLOCK] == 0, "Recording the same result does not replay the fanfare")
	_key(KEY_ESCAPE)
	await _click(_button("Ton"))
	effect_mute = game.menu.surface.get_node("EffectsMute")
	await _click(effect_mute)
	await create_timer(0.4).timeout
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Mixer.EFFECTS_BUS)), "Effects switch to mute")
	var saved := ConfigFile.new()
	_check(saved.load(Mixer.SETTINGS_PATH) == OK and saved.get_value("Effects", "mute", false),
		"Settings persisted separately in the isolated user profile")

	recording.set_recording_active(false)
	var mix: AudioStreamWAV = recording.get_recording()
	_check(mix != null and mix.get_length() > 3.0, "Master capture contains the play session")
	if mix != null:
		_check(mix.save_to_wav(output_path.path_join("director-mix.wav")) == OK, "Master capture exported")
	mixer.stop_playback()
	await create_timer(0.20).timeout
	_finish()

func _start_next_wave() -> void:
	var run: Director.Run = game.state.run
	for step: int in range(run.levels_due):
		if run.phase != Director.Run.Phase.LEVEL:
			break
		for index: int in range(run.offers.size()):
			if run.level_offer(index) != null:
				game._select(index)
				break
	if run.phase == Director.Run.Phase.SHOP:
		game._select(4)
	if run.phase == Director.Run.Phase.FILM:
		game._select(0)

func _test_voice_budget() -> void:
	mixer._next_play_ms.fill(0)
	for player: AudioStreamPlayer in mixer._voices:
		player.stop()
	for i: int in range(250):
		mixer.play_effect(Mixer.Effect.SHOT)
	var active := 0
	for player: AudioStreamPlayer in mixer._voices:
		active += int(player.playing)
	_check(active == 1, "Identical bursts coalesce")
	var first_shutter: AudioStream = mixer._voices[0].stream
	mixer._voices[0].stop()
	mixer._next_play_ms[Mixer.Effect.SHOT] = 0
	mixer.play_effect(Mixer.Effect.SHOT)
	_check(mixer._voices[0].stream != first_shutter, "Repeated shots alternate between two recorded shutters")
	for effect: Mixer.Effect in [Mixer.Effect.ECHO, Mixer.Effect.EXPERIENCE, Mixer.Effect.HIT,
			Mixer.Effect.CHAIN, Mixer.Effect.TIME, Mixer.Effect.AVALANCHE, Mixer.Effect.SLINGSHOT]:
		mixer.play_effect(effect)
	mixer.play_effect(Mixer.Effect.WIN)
	active = 0
	for player: AudioStreamPlayer in mixer._voices:
		active += int(player.playing)
	_check(active == Mixer.VOICE_COUNT and 4 in mixer._voice_priorities,
		"Higher-priority result cue preempts a voice at capacity")
	print("Voice stress: 250 identical triggers, 1 voice used; cap %d including result cue." % active)

func _capture(bus: StringName) -> AudioEffectCapture:
	var effect := AudioEffectCapture.new()
	effect.buffer_length = 1.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), effect)
	return effect

func _peak(effect: AudioEffectCapture) -> float:
	var peak := 0.0
	for frame: Vector2 in effect.get_buffer(effect.get_frames_available()):
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	print("Bus capture peak %.4f" % peak)
	return peak

func _button(caption: String) -> BaseButton:
	for child: Node in game.menu.surface.get_children():
		if child is Button and child.text == caption:
			return child
	return null

func _click(button: BaseButton) -> void:
	if button == null:
		_check(false, "Expected visible button")
		return
	var position: Vector2 = button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
		event.pressed = down
		root.push_input(event, true)
		await process_frame

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)

func _screenshot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output_path.path_join(filename)) == OK, "Save " + filename)

func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + description)

func _finish() -> void:
	print("Director audio: %d checks, %d failures." % [checks, failures])
	quit(0 if failures == 0 else 1)
