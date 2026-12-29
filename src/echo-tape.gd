extends RefCounted

enum Mode { SOLO, ORIGINAL, RETARGET, TRIGGER, MANUAL }

const TICKS_PER_SECOND: int = 60
const HISTORY_TICKS: int = 16 * TICKS_PER_SECOND
const BONUS_SPACING: int = 12
const CLIP_TICKS: int = 4 * TICKS_PER_SECOND

class Clip:
	var positions: PackedVector2Array
	var shots: PackedVector2Array
	var start_tick: int

var mode: Mode = Mode.ORIGINAL
var copies: PackedVector2Array
var shot_positions: PackedVector2Array
var shot_directions: PackedVector2Array
var shot_slots: PackedInt32Array
var clips: Array[Clip] = []
var recording: bool = false
var manual_start_tick: int
var history_size: int = 0
var positions: PackedVector2Array
var shots: PackedVector2Array

func _init() -> void:
	positions.resize(HISTORY_TICKS)
	shots.resize(HISTORY_TICKS)

func reset(next_mode: Mode) -> void:
	mode = next_mode
	history_size = 0
	recording = false
	clips.clear()
	_clear_output()

func action(tick: int, count: int, delay_ticks: int) -> void:
	_expire_clips(tick)
	match mode:
		Mode.TRIGGER:
			if not clips.is_empty() or history_size == 0:
				return
			var length: int = mini(history_size, delay_ticks)
			_schedule(tick - length, length, tick, count, delay_ticks)
		Mode.MANUAL:
			if not clips.is_empty():
				return
			if recording:
				_finish_recording(tick, count, delay_ticks)
			else:
				recording = true
				manual_start_tick = tick

func _finish_recording(tick: int, count: int, delay_ticks: int) -> void:
	recording = false
	_schedule(manual_start_tick, tick - manual_start_tick, tick, count, delay_ticks)

func _schedule(first: int, length: int, tick: int, count: int, delay_ticks: int) -> void:
	if length <= 0:
		return
	var clip_positions: PackedVector2Array = []
	var clip_shots: PackedVector2Array = []
	clip_positions.resize(length)
	clip_shots.resize(length)
	for index: int in range(length):
		var slot: int = (first + index) % HISTORY_TICKS
		clip_positions[index] = positions[slot]
		clip_shots[index] = shots[slot]
	for index: int in range(count):
		var clip := Clip.new()
		clip.positions = clip_positions
		clip.shots = clip_shots
		clip.start_tick = tick + index * delay_ticks
		clips.append(clip)

func step(tick: int, player_position: Vector2, shot: Vector2, count: int, delay_ticks: int, bonus_count: int = 0) -> void:
	_clear_output()
	_expire_clips(tick)
	if mode == Mode.SOLO:
		return
	if recording and tick - manual_start_tick >= CLIP_TICKS:
		_finish_recording(tick, count, delay_ticks)
	if mode == Mode.ORIGINAL or mode == Mode.RETARGET:
		for index: int in range(count):
			var offset: int = (index + 1) * delay_ticks
			if offset <= history_size:
				var slot: int = (tick - offset) % HISTORY_TICKS
				_emit(positions[slot], shots[slot], index)
		for index: int in range(bonus_count):
			var offset: int = (index + 1) * BONUS_SPACING
			if offset <= history_size:
				var slot: int = (tick - offset) % HISTORY_TICKS
				_emit(positions[slot], shots[slot], count + index)
	else:
		for index: int in range(clips.size()):
			var clip: Clip = clips[index]
			var frame: int = tick - clip.start_tick
			if frame >= 0 and frame < clip.positions.size():
				_emit(clip.positions[frame], clip.shots[frame], index)
	if mode != Mode.MANUAL or recording:
		var slot: int = tick % HISTORY_TICKS
		positions[slot] = player_position
		shots[slot] = shot
		history_size = mini(history_size + 1, HISTORY_TICKS)

func _expire_clips(tick: int) -> void:
	if not clips.is_empty():
		var last: Clip = clips.back()
		if tick >= last.start_tick + last.positions.size():
			clips.clear()

func _clear_output() -> void:
	copies.clear()
	shot_positions.clear()
	shot_directions.clear()
	shot_slots.clear()

func _emit(position: Vector2, direction: Vector2, slot: int) -> void:
	copies.append(position)
	if direction != Vector2.ZERO:
		shot_positions.append(position)
		shot_directions.append(direction)
		shot_slots.append(slot)
