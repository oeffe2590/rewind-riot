extends SceneTree

const State = preload("res://src/arena-state.gd")
const Tape = preload("res://src/echo-tape.gd")
const View = preload("res://src/arena-view.gd")
const SEED: int = 2590
const WARMUP: int = 180
const SAMPLES: int = 360
const LOADS: Array[Vector2i] = [Vector2i(50, 100), Vector2i(150, 500), Vector2i(500, 2000), Vector2i(1000, 5000)]
const ROUTE: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var rendered: bool
var missing_ability_hits: bool
var state := State.new()
var rng := RandomNumberGenerator.new()
var view: View

func _initialize() -> void:
	rendered = DisplayServer.get_name() != "headless"
	Engine.max_fps = 0
	call_deferred("_run")

func _run() -> void:
	if rendered:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		view = View.new()
		view.state = state
		root.add_child(view)
	print("engine=%s display=%s renderer=%s gpu=%s viewport=%s window=%s seed=%d warmup=%d samples=%d" % [
		Engine.get_version_info().string, DisplayServer.get_name(),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
		root.get_visible_rect().size, DisplayServer.window_get_size(), SEED, WARMUP, SAMPLES])
	print("mode;variant;target_enemy;target_proj;min_enemy;max_enemy;avg_enemy;min_proj;max_proj;avg_proj;min_copies;max_copies;echo_shots;elapsed_s;mean_ms;p95_ms;engine_static_MiB;rss_MiB;fighter;ability_uses;ability_hits;wall_or_reel_hits")
	var representative: bool = "--representative" in OS.get_cmdline_user_args()
	var loads: Array[Vector2i] = LOADS.slice(0, 2) if representative else LOADS
	for load_amount: Vector2i in loads:
		await _measure(load_amount, Tape.Mode.SOLO)
		await _measure(load_amount, Tape.Mode.ORIGINAL)
		await _measure(load_amount, 3, State.Fighter.Kind.KNOX)
		await _measure(load_amount, 3, State.Fighter.Kind.ROXY)
		await _measure(load_amount, State.Knox.PILE_UP, State.Fighter.Kind.KNOX)
		await _measure(load_amount, State.Roxy.Mode.CLOTHESLINE, State.Fighter.Kind.ROXY)
	quit(1 if missing_ability_hits else 0)

func _measure(load_amount: Vector2i, mode: int, fighter: State.Fighter.Kind = State.Fighter.Kind.ECHO) -> void:
	var settings := State.Settings.new()
	settings.seed_value = SEED
	settings.max_health = 30
	settings.delay_seconds = 0.75
	state.reset(settings, mode, fighter)
	state.spawns_enabled = false
	rng.seed = SEED
	var timings: Array[float] = []
	var minimum: Vector2i = load_amount
	var maximum := Vector2i.ZERO
	var counts := Vector2i.ZERO
	var min_copies: int = settings.copy_count
	var max_copies: int = 0
	var echo_shots: int = 0
	var sample_start: int = 0
	var first_uses: int = 0
	var first_hits: int = 0
	var mechanic_hits: int = 0
	var is_pile_up: bool = fighter == State.Fighter.Kind.KNOX and mode == State.Knox.PILE_UP
	var is_clothesline: bool = fighter == State.Fighter.Kind.ROXY and mode == State.Roxy.Mode.CLOTHESLINE
	for frame: int in range(WARMUP + SAMPLES):
		# Measure the real update at maintained load; fixture replenishment is outside step timing.
		_replenish(load_amount)
		var start: int = Time.get_ticks_usec()
		if frame == WARMUP:
			sample_start = start
			first_uses = state.ability_count
			first_hits = state.ability_hits
		var active_before := Vector2i(state.enemies.size(), state.projectiles.size())
		var leg_ticks: float = 68.0 if is_pile_up else 30.0
		var direction: Vector2 = ROUTE[int(frame / leg_ticks) % ROUTE.size()]
		var action: bool = fighter != State.Fighter.Kind.ECHO and frame % 56 == 55
		var held: bool = is_clothesline and frame % 72 < 50
		var previous_hits: int = state.ability_hits
		state.step(direction, direction.orthogonal(), action, held)
		if frame >= WARMUP and (is_pile_up or (is_clothesline and state.roxy.chain_caught_up)):
			mechanic_hits += state.ability_hits - previous_hits
		if rendered:
			view.queue_redraw()
			await RenderingServer.frame_post_draw
		var end: int = Time.get_ticks_usec()
		if frame >= WARMUP:
			timings.append((end - start) / 1000.0)
			var active_after := Vector2i(state.enemies.size(), state.projectiles.size())
			minimum = minimum.min(active_after).min(active_before)
			maximum = maximum.max(active_after).max(active_before)
			counts += active_after
			min_copies = mini(min_copies, state.tape.copies.size())
			max_copies = maxi(max_copies, state.tape.copies.size())
			echo_shots += state.tape.shot_directions.size()
	var elapsed: float = (Time.get_ticks_usec() - sample_start) / 1000000.0
	var total: float = 0.0
	for milliseconds: float in timings:
		total += milliseconds
	timings.sort()
	var uses: int = state.ability_count - first_uses
	var hits: int = state.ability_hits - first_hits
	if fighter != State.Fighter.Kind.ECHO and hits == 0:
		missing_ability_hits = true
		printerr("No ability hit for %s at %s" % [State.Fighter.NAMES[fighter], load_amount])
	if (is_pile_up or is_clothesline) and mechanic_hits == 0:
		missing_ability_hits = true
		printerr("No wall or reel hit for %s at %s" % [State.Fighter.NAMES[fighter], load_amount])
	print("%s;%s;%d;%d;%d;%d;%.1f;%d;%d;%.1f;%d;%d;%d;%.3f;%.3f;%.3f;%.1f;%.1f;%s;%d;%d;%d" % [
		"rendered" if rendered else "headless", "ABCDEF"[mode],
		load_amount.x, load_amount.y, minimum.x, maximum.x, float(counts.x) / SAMPLES,
		minimum.y, maximum.y, float(counts.y) / SAMPLES, min_copies, max_copies, echo_shots, elapsed,
		total / SAMPLES, timings[ceili(SAMPLES * 0.95) - 1],
		OS.get_static_memory_usage() / 1048576.0, _rss_mib(), State.Fighter.NAMES[fighter], uses, hits, mechanic_hits])
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if rendered and fighter == State.Fighter.Kind.ECHO and mode == Tape.Mode.ORIGINAL and load_amount.x >= 500 and not arguments.is_empty():
		var filename: String = "last-%d-%d.png" % [load_amount.x, load_amount.y]
		var result: Error = root.get_texture().get_image().save_png(arguments[0].path_join(filename))
		if result != OK:
			printerr("Capture failed: ", filename, " (", result, ")")


func _replenish(load_amount: Vector2i) -> void:
	state.health = state.max_health
	state.crystals.clear()
	while state.enemies.size() < load_amount.x:
		var position: Vector2 = _random_position()
		var ranged: bool = rng.randf() < 0.25
		state.add_enemy(position, ranged)
	while state.projectiles.size() < load_amount.y:
		var position: Vector2 = _random_position()
		var hostile: bool = rng.randf() < 0.3
		var speed: float = 121.0 if hostile else state.settings.projectile_speed
		var velocity: Vector2 = Vector2.from_angle(rng.randf_range(0, TAU)) * speed
		var faction: State.Faction = State.Faction.HOSTILE if hostile else State.Faction.PLAYER
		state.add_projectile(position, velocity, faction, 1)

func _random_position() -> Vector2:
	var field: Rect2 = State.FIELD.grow(-8.0)
	return Vector2(rng.randf_range(field.position.x, field.end.x), rng.randf_range(field.position.y, field.end.y))

func _rss_mib() -> float:
	var output: Array = []
	if OS.execute("cat", ["/proc/%d/status" % OS.get_process_id()], output) != 0:
		return -1.0
	for line: String in String(output[0]).split("\n"):
		if line.begins_with("VmRSS:"):
			return line.trim_prefix("VmRSS:").strip_edges().get_slice(" ", 0).to_float() / 1024.0
	return -1.0
